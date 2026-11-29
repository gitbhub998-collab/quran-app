import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reciters/reciters_ui.dart';

void main() {
  testWidgets('reciter search really filters the list', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Directionality(
        textDirection: TextDirection.rtl,
        child: RecitersHome(),
      )),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أحمد نعينع'), findsWidgets);
    expect(find.text('الحصري'), findsWidgets);
    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'نعينع');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أحمد نعينع'), findsWidgets);
    expect(find.text('الحصري'), findsNothing);
    await tester.enterText(find.byType(TextField), 'قارئ غير موجود');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أحمد نعينع'), findsNothing);
  });
}
