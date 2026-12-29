import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_control/core/theme.dart';
import 'package:home_control/ha/ha_client.dart';
import 'package:home_control/settings/popup_text_field.dart';
import 'package:home_control/settings/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bedienung nur mit dem Steuerkreuz.
void main() {
  Future<void> press(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pump(const Duration(milliseconds: 400));
  }

  bool focusIn(Finder f) {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    final targets = f.evaluate().toSet();
    var hit = targets.contains(ctx);
    ctx.visitAncestorElements((e) => !(hit = hit || targets.contains(e)));
    return hit;
  }

  testWidgets('Textfeld: OK oeffnet Dialog, Runter fuehrt zu den Schaltflaechen', (t) async {
    final ctrl = TextEditingController(text: 'alt');
    String? saved;
    await t.pumpWidget(MaterialApp(
      theme: buildTvTheme(),
      home: Scaffold(
        body: Column(children: [
          PopupTextField(controller: ctrl, label: 'Name', autofocus: true, onSubmitted: (v) => saved = v),
          FilledButton(onPressed: () {}, child: const Text('Danach')),
        ]),
      ),
    ));
    await t.pump();
    // Steuerkreuz bleibt nicht haengen, keine Tastatur beim Ueberfahren.
    await press(t, LogicalKeyboardKey.arrowDown);
    expect(focusIn(find.widgetWithText(FilledButton, 'Danach')), isTrue);
    await press(t, LogicalKeyboardKey.arrowUp);
    expect(focusIn(find.byType(PopupTextField)), isTrue);
    expect(t.testTextInput.isVisible, isFalse);

    await press(t, LogicalKeyboardKey.select);
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.enterText(find.byType(TextField), 'neu');
    await press(t, LogicalKeyboardKey.arrowDown);
    expect(focusIn(find.byType(TextField)), isFalse);
    if (!focusIn(find.widgetWithText(FilledButton, 'Übernehmen'))) {
      await press(t, LogicalKeyboardKey.arrowRight);
    }
    await press(t, LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect((saved, ctrl.text), ('neu', 'neu'));
    expect(focusIn(find.byType(PopupTextField)), isTrue);
  });

  for (final (tab, targets) in [
    ('Türglocke', ['Bei Home Assistant anmelden', 'Wiedergabe pausieren', 'Test (lokal)', 'Kopieren']),
    ('Verbindung', ['Speichern & verbinden', 'Einrichtung per Browser (Handy/PC)']),
  ]) {
    testWidgets('Reiter $tab: mit Hoch/Runter durchgehend bedienbar', (t) async {
      t.view.physicalSize = const Size(1920, 1080);
      t.view.devicePixelRatio = 2; // TV: 960 x 540 dp
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      for (final ch in ['home_control/native', 'home_control/update', 'home_control/backup']) {
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(ch), (_) async => null);
      }
      await t.pumpWidget(MaterialApp(theme: buildTvTheme(), home: SettingsPage(ha: HaClient())));
      await t.pump(const Duration(seconds: 3));
      await t.tap(find.widgetWithText(Tab, tab));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));

      final reached = <String>{};
      void note() {
        final focus = FocusManager.instance.primaryFocus!;
        // Der Fokus umschliesst die Beschriftung; Seiten-/Listenfokus zaehlt nicht.
        if (focus is FocusScopeNode || focus.rect.height > 200) return;
        for (final x in targets) {
          final label = find.text(x);
          if (label.evaluate().isNotEmpty && focus.rect.contains(t.getCenter(label.first))) reached.add(x);
        }
      }

      for (var i = 0; i < 30; i++) {
        await press(t, LogicalKeyboardKey.arrowDown);
        note();
      }
      expect(reached, targets.toSet());
      // Und wieder ganz hinauf bis zu den Reitern.
      var top = false;
      for (var i = 0; i < 30 && !top; i++) {
        await press(t, LogicalKeyboardKey.arrowUp);
        top = focusIn(find.byType(TabBar));
      }
      expect(top, isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
