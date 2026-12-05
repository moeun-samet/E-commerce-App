import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/constants/app_colors.dart';
import '../../models/order_model.dart';
import '../../services/delivery_alert_service.dart';
import '../../services/order_service.dart';
import '../../state/app_settings_controller.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/status_badge.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class DeliveryTrackingScreen extends StatefulWidget {
  final int orderId;

  const DeliveryTrackingScreen({super.key, required this.orderId});

  @override
  State<DeliveryTrackingScreen> createState() => _DeliveryTrackingScreenState();
}

class _DeliveryTrackingScreenState extends State<DeliveryTrackingScreen> {
  static const LatLng _phnomPenhCenter = LatLng(11.5564, 104.9282);

  final OrderService _orderService = OrderService();
  final MapController _mapController = MapController();

  DeliveryTracking? _tracking;
  Timer? _timer;
  WebSocketChannel? _eventsChannel;
  StreamSubscription<dynamic>? _eventsSubscription;
  String? _errorMessage;
  bool _isLoading = true;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _fetchStatus();
    _connectToEvents();
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _fetchStatus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _eventsSubscription?.cancel();
    unawaited(_eventsChannel?.sink.close());
    super.dispose();
  }

  Future<void> _fetchStatus() async {
    try {
      final data = await _orderService.getDeliveryTracking(widget.orderId);
      if (mounted) {
        final nextStatus = data?.status.toUpperCase() ?? '';
        final shouldAlertDelivered = nextStatus == 'DELIVERED' &&
            DeliveryAlertService.markNotifiedIfNew(widget.orderId);

        setState(() {
          _tracking = data;
          _errorMessage = null;
          _isLoading = false;
        });
        if (shouldAlertDelivered) {
          unawaited(DeliveryAlertService.playDeliveredAlert());
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppSettingsController.instance.tr(
                  'ការដឹកជញ្ជូនបានដល់គោលដៅហើយ!',
                  'Your order has been delivered!',
                ),
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _fitMapToLocations();
        });
      }
    } catch (error) {
      debugPrint('Failed to load order tracking: $error');
      if (mounted) {
        setState(() {
          _errorMessage = error.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _connectToEvents() async {
    try {
      final channel = await _orderService.connectToOrderEvents(widget.orderId);
      if (!mounted) {
        await channel.sink.close();
        return;
      }
      _eventsChannel = channel;
      _eventsSubscription = channel.stream.listen(
        (message) {
          if (message is! String) return;
          try {
            final event = jsonDecode(message);
            if (event is! Map) return;
            final type = event['type']?.toString();
            if (type == 'driver.location') {
              _applyDriverLocation(event['data']);
              if (_tracking == null) _fetchStatus();
            } else if (type?.startsWith('order.') == true) {
              _fetchStatus();
            }
          } on FormatException catch (error) {
            debugPrint('Ignoring malformed order event: $error');
          }
        },
        onError: (Object error) {
          debugPrint('Order event connection lost: $error');
        },
      );
    } catch (error) {
      debugPrint(
          'Unable to connect to order events; polling remains enabled: $error');
    }
  }

  void _applyDriverLocation(dynamic rawData) {
    if (rawData is! Map) return;
    final orderId = int.tryParse(rawData['order_id']?.toString() ?? '');
    final latitude = (rawData['latitude'] as num?)?.toDouble();
    final longitude = (rawData['longitude'] as num?)?.toDouble();
    if (orderId != widget.orderId ||
        latitude == null ||
        longitude == null ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return;
    }

    final updatedAt = rawData['updated_at'] == null
        ? null
        : DateTime.tryParse(rawData['updated_at'].toString());
    if (mounted && _tracking != null) {
      setState(() {
        _tracking = _tracking!.copyWith(
          driverLatitude: latitude,
          driverLongitude: longitude,
          driverLocationUpdatedAt: updatedAt,
        );
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fitMapToLocations();
      });
    }
  }

  void _fitMapToLocations() {
    if (!_mapReady || !mounted || _tracking == null) return;

    final points = <LatLng>[];
    final driverLatitude = _tracking!.driverLatitude;
    final driverLongitude = _tracking!.driverLongitude;
    if (driverLatitude != null &&
        driverLongitude != null &&
        driverLatitude >= -90 &&
        driverLatitude <= 90 &&
        driverLongitude >= -180 &&
        driverLongitude <= 180) {
      points.add(LatLng(driverLatitude, driverLongitude));
    }

    final deliveryLatitude = _tracking!.deliveryLatitude;
    final deliveryLongitude = _tracking!.deliveryLongitude;
    if (deliveryLatitude != null &&
        deliveryLongitude != null &&
        deliveryLatitude >= -90 &&
        deliveryLatitude <= 90 &&
        deliveryLongitude >= -180 &&
        deliveryLongitude <= 180) {
      points.add(LatLng(deliveryLatitude, deliveryLongitude));
    }

    if (points.length > 1) {
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(44),
        ),
      );
    } else if (points.isNotEmpty) {
      _mapController.move(points.first, 15);
    }
  }

  Widget _buildDriverMap() {
    final latitude = _tracking!.driverLatitude;
    final longitude = _tracking!.driverLongitude;
    final hasDriverLocation = latitude != null &&
        longitude != null &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
    final driverPosition =
        hasDriverLocation ? LatLng(latitude, longitude) : null;
    final deliveryLatitude = _tracking!.deliveryLatitude;
    final deliveryLongitude = _tracking!.deliveryLongitude;
    final hasDeliveryLocation = deliveryLatitude != null &&
        deliveryLongitude != null &&
        deliveryLatitude >= -90 &&
        deliveryLatitude <= 90 &&
        deliveryLongitude >= -180 &&
        deliveryLongitude <= 180;
    final deliveryPosition = hasDeliveryLocation
        ? LatLng(deliveryLatitude, deliveryLongitude)
        : null;
    final markers = <Marker>[
      if (deliveryPosition != null)
        Marker(
          point: deliveryPosition,
          width: 42,
          height: 48,
          child: const Icon(
            Icons.location_pin,
            color: AppColors.danger,
            size: 42,
          ),
        ),
      if (driverPosition != null)
        Marker(
          point: driverPosition,
          width: 44,
          height: 44,
          child: const Icon(
            Icons.delivery_dining,
            color: AppColors.primary,
            size: 38,
          ),
        ),
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 250,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter:
                    driverPosition ?? deliveryPosition ?? _phnomPenhCenter,
                initialZoom: driverPosition == null && deliveryPosition == null
                    ? 12
                    : 15,
                onMapReady: () {
                  _mapReady = true;
                  _fitMapToLocations();
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.omnipos.omni_delivery_mobile',
                ),
                if (driverPosition != null && deliveryPosition != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [driverPosition, deliveryPosition],
                        color: AppColors.accent,
                        strokeWidth: 3,
                      ),
                    ],
                  ),
                if (markers.isNotEmpty)
                  MarkerLayer(
                    markers: markers,
                  ),
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
            if (markers.isNotEmpty)
              Positioned(
                left: 10,
                top: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasDeliveryLocation) ...[
                        const Icon(Icons.location_pin,
                            color: AppColors.danger, size: 17),
                        const SizedBox(width: 4),
                        const Text('អ្នកទទួល', style: TextStyle(fontSize: 11)),
                      ],
                      if (hasDeliveryLocation && hasDriverLocation)
                        const SizedBox(width: 10),
                      if (hasDriverLocation) ...[
                        const Icon(Icons.delivery_dining,
                            color: AppColors.primary, size: 17),
                        const SizedBox(width: 4),
                        const Text('អ្នកដឹក', style: TextStyle(fontSize: 11)),
                      ],
                    ],
                  ),
                ),
              ),
            if (driverPosition == null)
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: IgnorePointer(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_searching,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            hasDeliveryLocation
                                ? 'ទីតាំងទទួលបានសម្គាល់លើផែនទី។ កំពុងរង់ចាំ GPS របស់អ្នកដឹកជញ្ជូន។'
                                : 'កំពុងរង់ចាំ GPS របស់អ្នកដឹកជញ្ជូន។ ការកុម្ម៉ង់ចាស់មិនមានទីតាំងម្ជុលទេ។',
                            style: const TextStyle(
                                color: AppColors.textPrimary, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepItem({
    required int stepNumber,
    required String titleKhmer,
    required String subtitle,
    required bool isCompleted,
    required bool isCurrent,
    required bool isLast,
  }) {
    Color iconBg = isCompleted
        ? AppColors.success
        : isCurrent
            ? AppColors.primary
            : Colors.white;

    Color iconBorder = isCompleted
        ? AppColors.success
        : isCurrent
            ? AppColors.primary
            : const Color(0xFFCBD5E1);

    Color textColor = isCurrent
        ? AppColors.primary
        : isCompleted
            ? AppColors.textPrimary
            : AppColors.textMuted;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
                border: Border.all(color: iconBorder, width: 2),
                boxShadow: isCurrent
                    ? const [
                        BoxShadow(
                          color: Color(0x3302569B),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: isCompleted
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : isCurrent
                        ? const Icon(Icons.pedal_bike,
                            size: 18, color: Colors.white)
                        : Text(
                            '$stepNumber',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
              ),
            ),
            if (!isLast)
              Container(
                width: 3,
                height: 44,
                color:
                    isCompleted ? AppColors.success : const Color(0xFFE2E8F0),
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titleKhmer,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
      appBar: LiquidGlassAppBar(
        title: Text('តាមដានការដឹក #${widget.orderId}'),
        actions: [
          if (_tracking?.status.toUpperCase() == 'DELIVERED')
            IconButton(
              icon: const Icon(Icons.notifications_active_outlined),
              tooltip: AppSettingsController.instance.tr(
                'សាកសំឡេងជូនដំណឹង',
                'Play delivered alert',
              ),
              onPressed: DeliveryAlertService.playDeliveredAlert,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchStatus,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_errorMessage!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _fetchStatus,
                        child: const Text('ព្យាយាមម្តងទៀត'),
                      ),
                    ],
                  ),
                )
              : _tracking == null
                  ? const Center(
                      child: Text('រកមិនឃើញព័ត៌មាននៃការកុម្ម៉ង់នេះឡើយ'))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          // ETA & Status Banner Card (Liquid Glass Editorial)
                          LiquidGlassEntrance(
                            index: 0,
                            child: LiquidGlassContainer(
                              borderRadius: 24,
                              blurSigma: 22,
                              tintColor: const Color(0xFFF2F7FF),
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.10),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: AppColors.primary
                                                  .withValues(alpha: 0.22),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (_tracking!.currentStep < 4 &&
                                                  _tracking!.currentStep > 0) ...[
                                                const LiquidGlassPulseDot(
                                                  color: AppColors.primary,
                                                  size: 8,
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              Flexible(
                                                child: Text(
                                                  _tracking!.statusLabelKhmer,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppColors.primary,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        const Text(
                                          'ពេលវេលាដឹកជញ្ជូនប៉ាន់ស្មាន',
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${_tracking!.estimatedDeliveryMinutes} នាទី',
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.6,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Container(
                                    width: 76,
                                    height: 84,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.primary
                                              .withValues(alpha: 0.12),
                                          blurRadius: 14,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '${_tracking!.currentStep}/4',
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.5,
                                            height: 1.0,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          'STEP',
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Delivery Timeline Card
                          LiquidGlassEntrance(
                            index: 1,
                            child: LiquidGlassContainer(
                              borderRadius: 24,
                              blurSigma: 20,
                              padding: const EdgeInsets.all(20.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          'ដំណើរការដឹកជញ្ជូន (Tracking Steps)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusBadge(status: _tracking!.status),
                                    ],
                                  ),
                                  const Divider(height: 24),
                                  _buildStepItem(
                                    stepNumber: 1,
                                    titleKhmer:
                                        'បានទទួលការកុម្ម៉ង់ (Order Placed)',
                                    subtitle:
                                        'ប្រព័ន្ធបានបញ្ជូន Order ទៅកាន់សាខាហាងរួចរាល់',
                                    isCompleted: _tracking!.currentStep > 1,
                                    isCurrent: _tracking!.currentStep == 1,
                                    isLast: false,
                                  ),
                                  _buildStepItem(
                                    stepNumber: 2,
                                    titleKhmer:
                                        'កំពុងរៀបចំម្ហូប (Preparing Food)',
                                    subtitle:
                                        'ផ្ទះបាយកំពុងចម្អិន និងវេចខ្ចប់យ៉ាងប្រុងប្រយ័ត្ន',
                                    isCompleted: _tracking!.currentStep > 2,
                                    isCurrent: _tracking!.currentStep == 2,
                                    isLast: false,
                                  ),
                                  _buildStepItem(
                                    stepNumber: 3,
                                    titleKhmer:
                                        'កំពុងដឹកជញ្ជូន (Out For Delivery)',
                                    subtitle:
                                        'អ្នកដឹកជញ្ជូនកំពុងធ្វើដំណើរទៅកាន់ទីតាំងរបស់អ្នក',
                                    isCompleted: _tracking!.currentStep > 3,
                                    isCurrent: _tracking!.currentStep == 3,
                                    isLast: false,
                                  ),
                                  _buildStepItem(
                                    stepNumber: 4,
                                    titleKhmer:
                                        'ដឹកជញ្ជូនដល់ជោគជ័យ (Delivered)',
                                    subtitle:
                                        'ទំនិញត្រូវបានប្រគល់ជូនអតិថិជនរួចរាល់',
                                    isCompleted: _tracking!.currentStep >= 4,
                                    isCurrent: _tracking!.currentStep == 4,
                                    isLast: true,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          LiquidGlassEntrance(
                            index: 2,
                            child: _buildDriverMap(),
                          ),
                          const SizedBox(height: 16),

                          if (_tracking!.driverName.isNotEmpty) ...[
                            // Driver Card (Clean Customer View)
                            LiquidGlassEntrance(
                              index: 3,
                              child: LiquidGlassContainer(
                                borderRadius: 22,
                                blurSigma: 20,
                                padding: const EdgeInsets.all(16.0),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 26,
                                      backgroundColor: const Color(0xFFE0F2FE),
                                      backgroundImage:
                                          _tracking!.driverAvatar.isNotEmpty
                                              ? NetworkImage(
                                                  _tracking!.driverAvatar)
                                              : null,
                                      child: _tracking!.driverAvatar.isEmpty
                                          ? const Icon(Icons.delivery_dining,
                                              color: AppColors.primary)
                                          : null,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'អ្នកដឹកជញ្ជូន',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _tracking!.driverName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: AppColors.textPrimary),
                                          ),
                                          if (_tracking!.driverPlateNumber
                                              .trim()
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.08),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                _tracking!.driverPlateNumber,
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.primary),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7)
                                            .withValues(alpha: 0.8),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.star_rounded,
                                              size: 15,
                                              color: Color(0xFFF59E0B)),
                                          SizedBox(width: 3),
                                          Text('4.9',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.textPrimary)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Delivery Destination Card
                          LiquidGlassEntrance(
                            index: 4,
                            child: LiquidGlassContainer(
                              borderRadius: 22,
                              blurSigma: 20,
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.location_on,
                                          color: AppColors.danger, size: 20),
                                      SizedBox(width: 8),
                                      Text(
                                        'ទីតាំងទទួលទំនិញ (Destination)',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _tracking!.deliveryAddress,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textPrimary,
                                        height: 1.4),
                                  ),
                                  if (_tracking!.deliveryNote != null &&
                                      _tracking!.deliveryNote!.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.info_outline,
                                              size: 16,
                                              color: Color(0xFFD97706)),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'ចំណាំ: ${_tracking!.deliveryNote}',
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF92400E)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const Divider(height: 20),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text('ទូរស័ព្ទអ្នកទទួល:',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary)),
                                      Text(_tracking!.contactPhone,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
      ),
    );
  }
}
