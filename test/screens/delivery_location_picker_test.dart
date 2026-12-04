import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/screens/cart/delivery_location_picker.dart';

class _TransparentTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(TileProvider.transparentImage);
  }
}

void main() {
  testWidgets('customer can place a pin by tapping the map', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: DeliveryLocationPicker(
          tileProvider: _TransparentTileProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final confirmButton = find.widgetWithText(FilledButton, 'ប្រើទីតាំងនេះ');
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    await tester.drag(
      find.byKey(const ValueKey('delivery-location-map')),
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNotNull);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
