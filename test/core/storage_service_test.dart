import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/core/storage/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('delivery pin persists and can be cleared', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.getInstance();

    expect(
      await storage.saveDeliveryLocation(
        latitude: 11.5621,
        longitude: 104.916,
      ),
      isTrue,
    );
    expect(storage.getDeliveryLatitude(), 11.5621);
    expect(storage.getDeliveryLongitude(), 104.916);

    expect(
      await storage.saveDeliveryLocation(latitude: null, longitude: null),
      isTrue,
    );
    expect(storage.getDeliveryLatitude(), isNull);
    expect(storage.getDeliveryLongitude(), isNull);
  });

  test('delivery pin rejects incomplete coordinate pairs', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.getInstance();

    await expectLater(
      storage.saveDeliveryLocation(latitude: 11.5621, longitude: null),
      throwsArgumentError,
    );
  });
}
