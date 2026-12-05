import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../state/auth_controller.dart';
import '../../utils/external_actions.dart';
import '../../widgets/liquid_glass.dart';
import '../auth/login_screen.dart';

class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen>
    with WidgetsBindingObserver {
  final OrderService _orderService = OrderService();
  List<Order> _orders = [];
  StreamSubscription<Position>? _locationSubscription;
  int? _activeOrderId;
  int? _respondingOrderId;
  int? _deliveringOrderId;
  bool _isLoading = true;
  bool _isStartingLocation = false;
  bool _isForeground = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isForeground =
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused;
    _loadAssignedOrders();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stopLocationUpdates());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused &&
        state != AppLifecycleState.detached;
    if (!_isForeground) {
      unawaited(_stopLocationUpdates());
    }
  }

  Future<void> _loadAssignedOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final orders = await _orderService.getAssignedDriverOrders();
      if (mounted) {
        setState(() {
          _orders = orders;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _startLocationUpdates(Order order) async {
    if (_activeOrderId != null || _isStartingLocation || !_isForeground) {
      return;
    }
    setState(() => _isStartingLocation = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('សូមបើកសេវាកម្មទីតាំងលើទូរស័ព្ទជាមុនសិន។');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw Exception('កម្មវិធីមិនទាន់ទទួលបានសិទ្ធិប្រើទីតាំងទេ។');
      }
      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        throw Exception('សូមបើកសិទ្ធិទីតាំងក្នុងការកំណត់ទូរស័ព្ទ។');
      }

      final currentPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!_isForeground) return;
      await _orderService.updateDriverLocation(
        orderId: order.id,
        latitude: currentPosition.latitude,
        longitude: currentPosition.longitude,
      );
      if (!mounted || !_isForeground) return;
      setState(() => _activeOrderId = order.id);
      _locationSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen(
        (position) {
          if (_activeOrderId != order.id) return;
          _sendPosition(order.id, position);
        },
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _errorMessage = 'ការចែករំលែកទីតាំងត្រូវបានបញ្ឈប់៖ $error';
            });
          }
          unawaited(_stopLocationUpdates());
        },
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isStartingLocation = false);
    }
  }

  Future<void> _sendPosition(int orderId, Position position) async {
    try {
      await _orderService.updateDriverLocation(
        orderId: orderId,
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (error) {
      if (mounted && _activeOrderId == orderId) {
        setState(() => _errorMessage = 'ផ្ញើទីតាំងមិនបាន៖ $error');
      }
    }
  }

  Future<void> _stopLocationUpdates() async {
    final subscription = _locationSubscription;
    _locationSubscription = null;
    _activeOrderId = null;
    await subscription?.cancel();
    if (mounted) setState(() {});
  }

  Future<void> _respondAssignment(Order order, String action) async {
    if (_respondingOrderId != null) return;
    setState(() => _respondingOrderId = order.id);
    try {
      await _orderService.respondDriverAssignment(order.id, action);
      await _loadAssignedOrders();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _respondingOrderId = null);
    }
  }

  Future<void> _markDelivered(Order order) async {
    if (_deliveringOrderId != null) return;
    setState(() => _deliveringOrderId = order.id);
    try {
      await _orderService.markDriverOrderDelivered(order.id);
      if (_activeOrderId == order.id) {
        await _stopLocationUpdates();
      }
      await _loadAssignedOrders();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deliveringOrderId = null);
    }
  }

  Future<void> _logout() async {
    await AuthController.instance.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthController.instance.currentUser;
    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
      appBar: LiquidGlassAppBar(
        title: const Text('ការងារដឹកជញ្ជូន'),
        actions: [
          IconButton(
            tooltip: 'ធ្វើបច្ចុប្បន្នភាពការដឹក',
            onPressed: _activeOrderId == null && !_isStartingLocation
                ? _loadAssignedOrders
                : null,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'ចាកចេញ',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAssignedOrders,
        child: _isLoading
            ? ListView(
                children: const [
                  SizedBox(height: 220),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _errorMessage != null && _orders.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 120),
                      Text(_errorMessage!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      Center(
                        child: FilledButton(
                          onPressed: _loadAssignedOrders,
                          child: const Text('Retry'),
                        ),
                      ),
                    ],
                  )
                : _orders.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          const SizedBox(height: 120),
                          const Icon(
                            Icons.delivery_dining,
                            size: 56,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'មិនទាន់មានការដឹកដែលបានចាត់តាំងទេ',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'បានចូលជា ${user?.displayName ?? 'អ្នកដឹកជញ្ជូន'}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          for (final order in _orders) _buildOrderCard(order),
                        ],
                      ),
      ),
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    final isActive = _activeOrderId == order.id;
    final anotherIsActive = _activeOrderId != null && !isActive;
    return LiquidGlassEntrance(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LiquidGlassContainer(
          borderRadius: 24,
          blurSigma: 20,
          padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.orderNumber,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(order.statusKhmer),
              ],
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: order.deliveryLatitude != null &&
                      order.deliveryLongitude != null
                  ? () => openDeliveryMap(
                        context,
                        latitude: order.deliveryLatitude!,
                        longitude: order.deliveryLongitude!,
                      )
                  : order.deliveryAddress.trim().isNotEmpty
                      ? () => openDeliveryAddressMap(
                            context,
                            order.deliveryAddress,
                          )
                      : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.deliveryAddress.isEmpty
                            ? 'មិនមានអាសយដ្ឋានដឹកជញ្ជូន'
                            : order.deliveryAddress,
                        style: TextStyle(
                          decoration: order.deliveryAddress.trim().isNotEmpty ||
                                  (order.deliveryLatitude != null &&
                                      order.deliveryLongitude != null)
                              ? TextDecoration.underline
                              : null,
                          color: order.deliveryAddress.trim().isNotEmpty ||
                                  (order.deliveryLatitude != null &&
                                      order.deliveryLongitude != null)
                              ? AppColors.primary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (order.deliveryLatitude != null &&
                order.deliveryLongitude != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => openDeliveryMap(
                  context,
                  latitude: order.deliveryLatitude!,
                  longitude: order.deliveryLongitude!,
                ),
                icon: const Icon(Icons.map_outlined),
                label: const Text('បើកផ្លូវទៅកាន់ទីតាំងអតិថិជន'),
              ),
            ] else if (order.deliveryAddress.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => openDeliveryAddressMap(
                  context,
                  order.deliveryAddress,
                ),
                icon: const Icon(Icons.map_outlined),
                label: const Text('បើកផែនទីតាមអាសយដ្ឋាន'),
              ),
            ] else ...[
              const SizedBox(height: 6),
              const Text(
                'អតិថិជនមិនទាន់ដាក់ម្ជុលទីតាំងលើផែនទីទេ។',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            if (order.contactPhone.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.phone_outlined,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.contactPhone,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () =>
                          callPhoneNumber(context, order.contactPhone),
                      icon: const Icon(Icons.call_rounded, size: 17),
                      label: const Text(
                        'ហៅអតិថិជន',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (order.driverAcceptStatus == 'PENDING') ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'មានការចាត់តាំងថ្មី! សូមចុចទទួល ឬបដិសេធប្រសិនបើកំពុងរវល់។',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                      ),
                      onPressed: _respondingOrderId == order.id
                          ? null
                          : () => _respondAssignment(order, 'accept'),
                      child: Text(
                        _respondingOrderId == order.id ? '...' : 'ទទួលការដឹក',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.danger,
                      ),
                      onPressed: _respondingOrderId == order.id
                          ? null
                          : () => _respondAssignment(order, 'decline'),
                      child: Text(
                        _respondingOrderId == order.id
                            ? '...'
                            : 'កំពុងរវល់ / មិនទទួល',
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: isActive
                    ? OutlinedButton.icon(
                        onPressed: _stopLocationUpdates,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('បញ្ឈប់ការចែករំលែកទីតាំង'),
                      )
                    : FilledButton.icon(
                        onPressed: anotherIsActive || _isStartingLocation
                            ? null
                            : () => _startLocationUpdates(order),
                        icon: const Icon(Icons.my_location),
                        label: Text(
                          anotherIsActive
                              ? 'កំពុងចែករំលែកទីតាំងលើការដឹកផ្សេង'
                              : _isStartingLocation
                                  ? 'កំពុងចាប់ផ្ដើមចែករំលែកទីតាំង…'
                                  : 'ចាប់ផ្ដើមដឹក និងចែករំលែកទីតាំង',
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  onPressed: _deliveringOrderId == order.id
                      ? null
                      : () => _markDelivered(order),
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(
                    _deliveringOrderId == order.id
                        ? 'កំពុងរក្សាទុក…'
                        : 'Mark Delivered (ដឹកជញ្ជូនរួចរាល់)',
                  ),
                ),
              ),
            ],
            if (isActive)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'ទីតាំងត្រូវបានចែករំលែកនៅពេលកម្មវិធីនេះបើក។',
                  style: TextStyle(color: AppColors.success, fontSize: 12),
                ),
              ),
          ],
        ),
        ),
      ),
    );
  }
}
