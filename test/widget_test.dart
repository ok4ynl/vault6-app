import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:butce_app/main.dart';
import 'package:butce_app/state.dart';

void main() {
  testWidgets('Bütçe, cüzdan ve saat sekmeleri çalışır', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final state = AppState(preferences: preferences);

    await tester.pumpWidget(BudgetApp(state: state));
    expect(find.text('Bütçe Planı'), findsOneWidget);

    await tester.tap(find.text('Cüzdan'));
    await tester.pumpAndSettle();
    expect(find.text('Cüzdan & Harcamalar'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Açıklama'), 'Market alışverişi');
    await tester.enterText(find.widgetWithText(TextField, 'Tutar (₺)'), '125,50');
    await tester.tap(find.text('Harcama ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Market alışverişi'), findsOneWidget);

    await tester.tap(find.text('Saat'));
    await tester.pumpAndSettle();
    expect(find.text('Hızlı harcama'), findsOneWidget);
  });
}
