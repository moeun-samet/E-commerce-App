import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/constants/app_colors.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../state/app_settings_controller.dart';
import '../../state/auth_controller.dart';
import '../../utils/external_actions.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/status_badge.dart';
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
      if (!mounted) return;
      if (_activeOrderId != null &&
          !orders.any((o) => o.id == _activeOrderId)) {
        await _stopLocationUpdates();
      }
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
    await _stopLocationUpdates();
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
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        children: [
                          _buildDriverHeader(user?.displayName),
                          const SizedBox(height: 14),
                          if (_errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: LiquidGlassContainer(
                                borderRadius: 16,
                                blurSigma: 14,
                                padding: const EdgeInsets.all(12),
                                tintColor: const Color(0xFFFEF2F2),
                                child: Row(
                                  children: [
                                    const Icon(Icons.error_outline_rounded,
                                        color: AppColors.danger, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          color: AppColors.danger,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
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

  Widget _buildDriverHeader(String? driverName) {
    final tr = AppSettingsController.instance.tr;
    final isSharingGps = _activeOrderId != null;
    final pendingCount =
        _orders.where((o) => o.driverAcceptStatus == 'PENDING').length;

    return LiquidGlassContainer(
      borderRadius: 24,
      blurSigma: 20,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0A84FF), Color(0xFF1E3A8A)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0A84FF).withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.delivery_dining_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  driverName ?? tr('អ្នកដឹកជញ្ជូន', 'Delivery Driver'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    LiquidGlassPulseDot(
                      color: isSharingGps
                          ? AppColors.success
                          : const Color(0xFF0A84FF),
                      size: 8,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        isSharingGps
                            ? tr('កំពុងចែករំលែកទីតាំង GPS', 'Sharing live GPS')
                            : tr('រួចរាល់សម្រាប់ការដឹក', 'Ready for delivery'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSharingGps
                              ? AppColors.success
                              : AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: (pendingCount > 0
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF0A84FF))
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  '${_orders.length}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: pendingCount > 0
                        ? const Color(0xFFD97706)
                        : const Color(0xFF0A84FF),
                  ),
                ),
                Text(
                  tr('ការងារ', 'Jobs'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Order order) {
    final tr = AppSettingsController.instance.tr;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = _activeOrderId == order.id;
    final anotherIsActive = _activeOrderId != null && !isActive;
    final hasCoords =
        order.deliveryLatitude != null && order.deliveryLongitude != null;
    final hasAddress = order.deliveryAddress.trim().isNotEmpty;

    return LiquidGlassEntrance(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: LiquidGlassContainer(
          borderRadius: 24,
          blurSigma: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Order ID & Status Badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A84FF).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      order.orderNumber,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0A84FF),
                      ),
                    ),
                  ),
                  const Spacer(),
                  StatusBadge(status: order.status),
                ],
              ),
              const SizedBox(height: 14),

              // Destination & Map Sub-Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.white.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.white.withValues(alpha: 0.90),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A84FF)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            size: 18,
                            color: Color(0xFF0A84FF),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('ទីតាំងដឹកជញ្ជូន', 'Delivery Destination'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondaryOf(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                order.deliveryAddress.isEmpty
                                    ? tr('មិនមានអាសយដ្ឋានដឹកជញ្ជូន',
                                        'No delivery address')
                                    : order.deliveryAddress,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (hasCoords || hasAddress) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0A84FF)
                                .withValues(alpha: isDark ? 0.22 : 0.12),
                            foregroundColor: const Color(0xFF0A84FF),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: hasCoords
                              ? () => openDeliveryMap(
                                    context,
                                    latitude: order.deliveryLatitude!,
                                    longitude: order.deliveryLongitude!,
                                  )
                              : () => openDeliveryAddressMap(
                                    context,
                                    order.deliveryAddress,
                                  ),
                          icon: const Icon(Icons.near_me_rounded, size: 17),
                          label: Text(
                            hasCoords
                                ? tr('បើកផែនទី & នាំផ្លូវ', 'Open Map & Navigate')
                                : tr('បើកផែនទីតាមអាសយដ្ឋាន', 'Open Address Map'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      Text(
                        tr('អតិថិជនមិនទាន់ដាក់ម្ជុលទីតាំងលើផែនទីទេ។',
                            'Customer has not pinned a map location yet.'),
                        style: TextStyle(
                          color: AppColors.textSecondaryOf(context),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (order.contactPhone.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.white.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.white.withValues(alpha: 0.90),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.phone_rounded,
                            size: 16, color: AppColors.success),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          order.contactPhone,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.textPrimaryOf(context),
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
                        icon: const Icon(Icons.call_rounded, size: 16),
                        label: Text(
                          tr('ហៅអតិថិជន', 'Call'),
                          style: const TextStyle(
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B)
                        .withValues(alpha: isDark ? 0.18 : 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notifications_active_rounded,
                        size: 18,
                        color: Color(0xFFD97706),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(
                            'មានការចាត់តាំងថ្មី! សូមចុចទទួល ឬបដិសេធប្រសិនបើកំពុងរវល់។',
                            'New assignment! Accept or decline if you are busy.',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFFCD34D)
                                : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.success,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _respondingOrderId == order.id
                              ? null
                              : () => _respondAssignment(order, 'accept'),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(
                            _respondingOrderId == order.id
                                ? '...'
                                : tr('ទទួលការដឹក', 'Accept'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: BorderSide(
                              color: AppColors.danger.withValues(alpha: 0.45),
                              width: 1.3,
                            ),
                            backgroundColor:
                                AppColors.danger.withValues(alpha: 0.08),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _respondingOrderId == order.id
                              ? null
                              : () => _respondAssignment(order, 'decline'),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: Text(
                            _respondingOrderId == order.id
                                ? '...'
                                : tr('បដិសេធ / រវល់', 'Decline'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: isActive
                      ? OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: BorderSide(
                              color: AppColors.danger.withValues(alpha: 0.45),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _stopLocationUpdates,
                          icon: const Icon(Icons.stop_circle_outlined),
                          label: Text(tr('បញ្ឈប់ការចែករំលែកទីតាំង',
                              'Stop GPS Sharing')),
                        )
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0A84FF),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: anotherIsActive || _isStartingLocation
                              ? null
                              : () => _startLocationUpdates(order),
                          icon: const Icon(Icons.my_location, size: 18),
                          label: Text(
                            anotherIsActive
                                ? tr('កំពុងចែករំលែកទីតាំងលើការដឹកផ្សេង',
                                    'Sharing GPS on another order')
                                : _isStartingLocation
                                    ? tr('កំពុងចាប់ផ្ដើមចែករំលែកទីតាំង…',
                                        'Starting GPS…')
                                    : tr('ចាប់ផ្ដើមដឹក & ចែករំលែក GPS',
                                        'Start Delivery & Share GPS'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _deliveringOrderId == order.id
                        ? null
                        : () => _markDelivered(order),
                    icon: const Icon(Icons.check_circle_outline, size: 19),
                    label: Text(
                      _deliveringOrderId == order.id
                          ? tr('កំពុងរក្សាទុក…', 'Saving…')
                          : tr('ដឹកជញ្ជូនរួចរាល់ (Delivered)',
                              'Mark Delivered'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
              if (isActive)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      const LiquidGlassPulseDot(
                        color: AppColors.success,
                        size: 7,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          tr(
                            'ទីតាំង GPS កំពុងត្រូវបានផ្ញើទៅអតិថិជន។',
                            'Live GPS location is being shared with the customer.',
                          ),
                          style: const TextStyle(
                            color: AppColors.success,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
