import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/widgets/empty_state.dart';

void main() {
  testWidgets('empty state remains usable in a short viewport', (tester) async {
    tester.view.physicalSize = const Size(296, 165);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EmptyState(
            icon: Icons.shopping_cart_outlined,
            title: 'កន្ត្រកទំនិញរបស់អ្នកនៅទទេ',
            message:
                'មិនទាន់មានទំនិញក្នុងកន្ត្រកនៅឡើយទេ។ សូមជ្រើសរើសមុខម្ហូបដែលអ្នកពេញចិត្ត!',
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('កន្ត្រកទំនិញរបស់អ្នកនៅទទេ'), findsOneWidget);
  });
}
