import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  testWidgets('mobile dashboard and privacy settings render', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = (await tester.runAsync(() async {
      final c = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('widget')));
      await c.load();
      await c.saveTask(PlannerTask(
        id: newId(), workspace: Workspace.personal, title: 'Test task',
        day: dayKey(DateTime.now()),
      ));
      return c;
    }))!;
    try {
      await tester.pumpWidget(EvolyraApp(controller: controller));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Evolyra Life'), findsOneWidget);
      expect(find.text('Test task'), findsOneWidget);
      await tester.tap(find.byTooltip('Tools'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Goals'), findsWidgets);
      await tester.ensureVisible(find.text('Settings').first);
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Privacy & data'),250,scrollable:find.byType(Scrollable).first);
      expect(find.text('Privacy & data'), findsOneWidget);
      for(final name in ['Year','Mood','Wellness','Meals','Grocery','Lists','Memories','Notes']){
        final tab=find.text(name).first;
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        expect(tester.takeException(),isNull,reason:name);
      }
      tester.view.physicalSize = const Size(320, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async => controller.store.close());
      controller.dispose();
    }
  });
}
