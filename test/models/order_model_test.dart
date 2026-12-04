import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/models/order_model.dart';

void main() {
  group('DeliveryTracking driver location', () {
    test('parses location fields returned by tracking REST', () {
      final tracking = DeliveryTracking.fromJson({
        'order_id': 12,
        'driver_latitude': 11.5621,
        'driver_longitude': 104.8885,
        'delivery_latitude': 11.5512,
        'delivery_longitude': 104.9278,
        'driver_location_updated_at': '2026-11-30T07:00:00Z',
      });

      expect(tracking.driverLatitude, 11.5621);
      expect(tracking.driverLongitude, 104.8885);
      expect(tracking.deliveryLatitude, 11.5512);
      expect(tracking.deliveryLongitude, 104.9278);
      expect(
        tracking.driverLocationUpdatedAt,
        DateTime.parse('2026-11-30T07:00:00Z'),
      );
      expect(
        tracking.copyWith(driverLatitude: 11.563).deliveryLatitude,
        11.5512,
      );
    });

    test('leaves coordinates absent when server has no driver location', () {
      final tracking = DeliveryTracking.fromJson({'order_id': 12});

      expect(tracking.driverLatitude, isNull);
      expect(tracking.driverLongitude, isNull);
      expect(tracking.deliveryLatitude, isNull);
      expect(tracking.deliveryLongitude, isNull);
      expect(tracking.driverLocationUpdatedAt, isNull);
    });
  });

  test('assigned order parses customer destination coordinates', () {
    final order = Order.fromJson({
      'id': 42,
      'delivery_latitude': 11.5621,
      'delivery_longitude': 104.916,
    });

    expect(order.deliveryLatitude, 11.5621);
    expect(order.deliveryLongitude, 104.916);
  });
}
