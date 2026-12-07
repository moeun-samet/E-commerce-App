import 'dart:convert';

import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/order_model.dart';
import '../core/storage/storage_service.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class OrderService {
  final ApiClient _api = ApiClient();

  Future<List<Order>> getAssignedDriverOrders() async {
    final response = await _api.get(
      '${ApiConstants.orders}/driver/assigned',
      requiresAuth: true,
    );
    if (response is! List) {
      throw ApiException('Unexpected assigned orders response.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(Order.fromJson)
        .toList();
  }

  Future<void> updateDriverLocation({
    required int orderId,
    required double latitude,
    required double longitude,
  }) async {
    await _api.post(
      '${ApiConstants.orders}/$orderId/location',
      body: {'latitude': latitude, 'longitude': longitude},
      requiresAuth: true,
    );
  }

  // Place a new delivery order
  Future<int?> placeOrder({
    required String address,
    required String phone,
    String? note,
    double? deliveryLatitude,
    double? deliveryLongitude,
    String paymentMethod = 'Cash on Delivery',
    String? promoCode,
    required List<Map<String, dynamic>> items,
  }) async {
    if ((deliveryLatitude == null) != (deliveryLongitude == null)) {
      throw ApiException(
          'Both delivery coordinates must be provided together.');
    }
    if (deliveryLatitude != null &&
        (!deliveryLatitude.isFinite ||
            !deliveryLongitude!.isFinite ||
            deliveryLatitude < -90 ||
            deliveryLatitude > 90 ||
            deliveryLongitude < -180 ||
            deliveryLongitude > 180)) {
      throw ApiException('Delivery coordinates are outside valid ranges.');
    }

    try {
      final response = await _api.post(
        ApiConstants.orders,
        body: {
          'order_type': 'DELIVERY',
          'delivery_address': address.trim(),
          'contact_phone': phone.trim(),
          'delivery_note': note?.trim(),
          'delivery_latitude': deliveryLatitude,
          'delivery_longitude': deliveryLongitude,
          'payment_method': paymentMethod,
          if (promoCode != null && promoCode.trim().isNotEmpty)
            'promo_code': promoCode.trim().toUpperCase(),
          'items': items,
        },
        requiresAuth: true,
      );

      if (response is Map && response.containsKey('id')) {
        return response['id'] is int
            ? response['id']
            : int.tryParse(response['id'].toString());
      }
      return null;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Failed to place order: $e');
    }
  }

  Future<List<Order>> getCachedMyOrders() async {
    final storage = await StorageService.getInstance();
    final cached = storage.getMyOrdersCache();
    if (cached == null) return [];
    return cached
        .whereType<Map<String, dynamic>>()
        .map(Order.fromJson)
        .toList();
  }

  // Get Order History for the authenticated user (throws on network/auth error)
  Future<List<Order>> fetchMyOrdersOrThrow() async {
    final response =
        await _api.get(ApiConstants.myOrders, requiresAuth: true);
    if (response is List) {
      final storage = await StorageService.getInstance();
      await storage.saveMyOrdersCache(response);
      return response
          .map((json) => Order.fromJson(json as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  // Get Order History for the authenticated user
  Future<List<Order>> getMyOrders() async {
    try {
      return await fetchMyOrdersOrThrow();
    } catch (_) {
      return [];
    }
  }

  // Get Live Delivery Tracking status
  Future<DeliveryTracking?> getDeliveryTracking(int orderId) async {
    final response =
        await _api.get(ApiConstants.tracking(orderId), requiresAuth: true);
    if (response is Map<String, dynamic>) {
      return DeliveryTracking.fromJson(response);
    }
    return null;
  }

  Future<void> respondDriverAssignment(int orderId, String action) async {
    await _api.post(
      '${ApiConstants.orders}/$orderId/driver/$action',
      requiresAuth: true,
    );
  }

  Future<void> markDriverOrderDelivered(int orderId) async {
    await _api.post(
      '${ApiConstants.orders}/$orderId/driver/deliver',
      requiresAuth: true,
    );
  }

  Future<WebSocketChannel> connectToOrderEvents(int orderId) async {
    return _connectWebSocket('/orders/ws/$orderId');
  }

  Future<WebSocketChannel> connectToUserOrderEvents() async {
    return _connectWebSocket('/orders/ws/my');
  }

  Future<WebSocketChannel> _connectWebSocket(String relativePath) async {
    final storage = await StorageService.getInstance();
    final token = storage.getToken();
    if (token == null || token.isEmpty) {
      throw ApiException('Please sign in to receive order updates.');
    }

    final apiUri = Uri.parse(ApiConstants.baseUrl);
    final socketUri = apiUri.replace(
      scheme: apiUri.scheme == 'https' ? 'wss' : 'ws',
      path: '${apiUri.path}$relativePath',
    );
    final channel = WebSocketChannel.connect(socketUri);
    try {
      await channel.ready.timeout(const Duration(seconds: 10));
      channel.sink.add(jsonEncode({'type': 'auth', 'token': token}));
      return channel;
    } catch (_) {
      await channel.sink.close();
      rethrow;
    }
  }
}
