import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/controller.dart';
import 'core/database.dart';
import 'ui/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap());
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  late Future<PlannerController> future = open();

  Future<PlannerController> open() async {
    final controller = PlannerController(PlannerStore(await openLocalDatabase()));
    try {
      await controller.load();
      return controller;
    } catch (_) {
      await controller.store.close();
      controller.dispose();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PlannerController>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasData) return EvolyraApp(controller: snapshot.data!);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xff123d32), useMaterial3: true),
        home: Scaffold(body: Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/brand/app-icon.png', width: 88, height: 88),
            const SizedBox(height: 20),
            const Text('Evolyra Life', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            if (snapshot.hasError) ...[
              const Text('Could not open your local planner. Your data was not reset.'),
              FilledButton(onPressed: () => setState(() => future = open()), child: const Text('Retry')),
            ] else const CircularProgressIndicator(),
          ],
        ))),
      );
    },
  );
}

class EvolyraApp extends StatelessWidget {
  const EvolyraApp({super.key, required this.controller});
  final PlannerController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final mode = controller.preferences.theme;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Evolyra Life',
        locale: Locale(controller.preferences.language),
        supportedLocales: const [Locale('en'), Locale('gu'), Locale('hi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        themeMode: mode == 'dark' ? ThemeMode.dark : mode == 'light' ? ThemeMode.light : ThemeMode.system,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff123d32)),
          scaffoldBackgroundColor: const Color(0xfff7f7ef),
          useMaterial3: true,
          visualDensity: VisualDensity.standard,
        ),
        darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff81d5ae), brightness: Brightness.dark), useMaterial3: true),
        home: Home(controller: controller),
      );
    },
  );
}
