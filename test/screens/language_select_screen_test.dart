import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stray_pets_mu/providers/language_provider.dart';
import 'package:stray_pets_mu/screens/language_select_screen.dart';

void main() {
  // Small phones (320 dp wide, e.g. older Android): the Kreol Morisien card
  // used to overflow beside its arrow. An overflow fails a widget test.
  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets('language cards fit at $width dp wide', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ChangeNotifierProvider<LanguageProvider>(
          create: (_) => LanguageProvider(),
          child: const MaterialApp(home: LanguageSelectScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kreol Morisien'), findsOneWidget);
      expect(find.text('Kontinie an Kreol Morisien'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
