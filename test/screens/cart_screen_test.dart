import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/core/storage/storage_service.dart';
import 'package:omni_delivery_mobile/models/product_model.dart';
import 'package:omni_delivery_mobile/screens/cart/cart_screen.dart';
import 'package:omni_delivery_mobile/state/cart_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'legacy demo details are cleared and entered delivery details persist',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      StorageService.keyDeliveryAddress:
          'ផ្ទះលេខ ១២A ផ្លូវ ២០០ សង្កាត់ទួលគោក, ភ្នំពេញ',
      StorageService.keyContactPhone: '+855 12 888 999',
    });
    CartController.instance.clearCart();
    expect(CartController.instance.isEmpty, isTrue);
    CartController.instance.addItem(
      Product(
        id: 1,
        name: 'Test item',
        description: '',
        price: 1,
        imageUrl: 'https://example.com/item.png',
        category: 'Test',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CartScreen()));
    await tester.pumpAndSettle();

    List<TextFormField> deliveryFields() =>
        tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

    expect(
        deliveryFields().map((field) => field.controller!.text), ['', '', '']);

    await tester.enterText(find.byType(TextFormField).at(0), 'Sample address');
    await tester.enterText(find.byType(TextFormField).at(1), '+85512345678');
    await tester.enterText(find.byType(TextFormField).at(2), 'Call on arrival');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MaterialApp(home: CartScreen()));
    await tester.pumpAndSettle();

    expect(deliveryFields().map((field) => field.controller!.text),
        ['Sample address', '+85512345678', 'Call on arrival']);

    CartController.instance.clearCart();
  });
}
