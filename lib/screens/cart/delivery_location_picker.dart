import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/constants/app_colors.dart';
import '../../widgets/liquid_glass.dart';

class DeliveryLocationPicker extends StatefulWidget {
  final LatLng? initialLocation;
  final TileProvider? tileProvider;

  const DeliveryLocationPicker({
    super.key,
    this.initialLocation,
    this.tileProvider,
  });

  @override
  State<DeliveryLocationPicker> createState() => _DeliveryLocationPickerState();
}

class _DeliveryLocationPickerState extends State<DeliveryLocationPicker> {
  static const LatLng _phnomPenh = LatLng(11.5564, 104.9282);

  final MapController _mapController = MapController();
  late final ValueNotifier<LatLng?> _selectedLocation;
  bool _mapReady = false;
  bool _isLocating = false;

  @override
  void initState() {
    super.initState();
    _selectedLocation = ValueNotifier(widget.initialLocation);
  }

  @override
  void dispose() {
    _selectedLocation.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);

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

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;

      final location = LatLng(position.latitude, position.longitude);
      _selectedLocation.value = location;
      if (_mapReady) _mapController.move(location, 16);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _confirmLocation() {
    final location = _selectedLocation.value;
    if (location != null) {
      Navigator.pop(context, location);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialCenter = widget.initialLocation ?? _phnomPenh;

    return LiquidGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
      appBar: const LiquidGlassAppBar(
        title: Text('ជ្រើសទីតាំងទទួលទំនិញ'),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  key: const ValueKey('delivery-location-map'),
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: initialCenter,
                    initialZoom: widget.initialLocation == null ? 13 : 16,
                    onMapReady: () => _mapReady = true,
                    onPositionChanged: (camera, hasGesture) {
                      if (hasGesture) {
                        _selectedLocation.value = camera.center;
                      }
                    },
                    onTap: (_, point) {
                      _selectedLocation.value = point;
                      if (_mapReady) {
                        _mapController.move(point, _mapController.camera.zoom);
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.omnipos.omni_delivery_mobile',
                      tileProvider: widget.tileProvider,
                    ),
                    const RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('© OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
                IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -22),
                      child: const Icon(
                        Icons.location_pin,
                        color: AppColors.danger,
                        size: 44,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 16,
                  child: LiquidGlassContainer(
                    borderRadius: 20,
                    blurSigma: 20,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                        children: [
                          const Icon(Icons.touch_app_outlined,
                              color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder<LatLng?>(
                              valueListenable: _selectedLocation,
                              builder: (context, location, _) {
                                return Text(
                                  location == null
                                      ? 'រំកិលផែនទីឱ្យម្ជុលត្រឹមត្រូវ ឬប៉ះទីតាំងដែលចង់ទទួល'
                                      : 'ទីតាំង ${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: LiquidGlassContainer(
                borderRadius: 24,
                blurSigma: 20,
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLocating ? null : _useCurrentLocation,
                        icon: _isLocating
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location),
                        label: const Text('ទីតាំងបច្ចុប្បន្ន'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ValueListenableBuilder<LatLng?>(
                        valueListenable: _selectedLocation,
                        builder: (context, location, _) {
                          return FilledButton.icon(
                            onPressed: location == null ? null : _confirmLocation,
                            icon: const Icon(Icons.check),
                            label: const Text('ប្រើទីតាំងនេះ'),
                          );
                        },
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
}
