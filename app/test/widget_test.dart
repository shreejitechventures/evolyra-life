import 'package:evolyra_life/core/controller.dart';
import 'package:evolyra_life/core/database.dart';
import 'package:evolyra_life/core/models.dart';
import 'package:evolyra_life/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  testWidgets('dashboard and workspace, language, theme and task navigation render', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = PlannerController(PlannerStore(await newDatabaseFactoryMemory().openDatabase('widget')));
    await controller.load();
    await controller.saveTask(PlannerTask(id: newId(), workspace: Workspace.personal, title: 'Test task', day: dayKey(DateTime.now())));
    await tester.pumpWidget(EvolyraApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Evolyra Life'), findsOneWidget);
    expect(find.text('Test task'), findsOneWidget);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(controller.tasks.single.done, isTrue);
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Privacy & data'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await controller.store.close();
    controller.dispose();
  });
}
