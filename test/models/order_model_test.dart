import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/models/order_model.dart';

void main() {
  group('DeliveryTracking driver location', () {
    test('parses location fields returned by tracking REST', () {
      final tracking = DeliveryTracking.fromJson({
        'order_id': 12,
        'driver_latitude': 11.5621,
        'driver_longitude': 104.8885,
        'driver_location_updated_at': '2026-11-30T07:00:00Z',
      });

      expect(tracking.driverLatitude, 11.5621);
      expect(tracking.driverLongitude, 104.8885);
      expect(
        tracking.driverLocationUpdatedAt,
        DateTime.parse('2026-11-30T07:00:00Z'),
      );
    });

    test('leaves coordinates absent when server has no driver location', () {
      final tracking = DeliveryTracking.fromJson({'order_id': 12});

      expect(tracking.driverLatitude, isNull);
      expect(tracking.driverLongitude, isNull);
      expect(tracking.driverLocationUpdatedAt, isNull);
    });
  });
}
