import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/models/product_model.dart';
import 'package:omni_delivery_mobile/widgets/product_card.dart';

void main() {
  testWidgets('discounted product card fits a narrow grid cell',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 158,
              height: 240,
              child: ProductCard(
                product: Product(
                  id: 1,
                  name: 'Classic Cheeseburger',
                  description: '',
                  price: 4.5,
                  originalPrice: 5,
                  imageUrl: 'https://example.test/item.png',
                  category: 'Burgers & Fast Food',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
