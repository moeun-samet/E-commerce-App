import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../state/auth_controller.dart';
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
        throw Exception('Turn on device location services to start delivery.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw Exception('Location permission was denied.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission is disabled. Enable it in system settings.',
        );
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
              _errorMessage = 'Location updates stopped: $error';
            });
          }
          unawaited(_stopLocationUpdates());
        },
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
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
        setState(() => _errorMessage = 'Could not send location: $error');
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Driver deliveries'),
        actions: [
          IconButton(
            tooltip: 'Refresh assigned deliveries',
            onPressed: _activeOrderId == null && !_isStartingLocation
                ? _loadAssignedOrders
                : null,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Sign out',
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
                            'No assigned deliveries',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Signed in as ${user?.displayName ?? 'Driver'}',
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
    );
  }

  Widget _buildOrderCard(Order order) {
    final isActive = _activeOrderId == order.id;
    final anotherIsActive = _activeOrderId != null && !isActive;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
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
                Text(order.status),
              ],
            ),
            const SizedBox(height: 12),
            Text(order.deliveryAddress.isEmpty
                ? 'Delivery address unavailable'
                : order.deliveryAddress),
            if (order.contactPhone.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(order.contactPhone),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: isActive
                  ? OutlinedButton.icon(
                      onPressed: _stopLocationUpdates,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('Stop sharing location'),
                    )
                  : FilledButton.icon(
                      onPressed: anotherIsActive || _isStartingLocation
                          ? null
                          : () => _startLocationUpdates(order),
                      icon: const Icon(Icons.my_location),
                      label: Text(
                        anotherIsActive
                            ? 'Another delivery is active'
                            : _isStartingLocation
                                ? 'Starting location sharing…'
                                : 'Start delivery and share location',
                      ),
                    ),
            ),
            if (isActive)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Location is being shared while this app is open.',
                  style: TextStyle(color: AppColors.success, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
