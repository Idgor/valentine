import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'app/launch.dart';
import 'app/shell.dart';
import 'settings/product.dart';
import 'core/storage.dart';
import 'core/theme.dart';
import 'core/ui.dart';
import 'devices/devices.dart';
import 'lights/effects.dart';
import 'lights/gateway.dart';
import 'lights/lights.dart';
import 'modes/modes.dart';
import 'music/music.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const _Bootstrap());
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap();
  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  late Future<Storage> ready;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.deferFirstFrame();
    ready = _load().whenComplete(binding.allowFirstFrame);
  }

  Future<Storage> _load() async {
    final storage = await Storage.open();
    if (mounted) await LedLaunch.prepare(context, storage);
    return storage;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Storage>(
    future: ready,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return MyApp(storage: snapshot.requireData, home: const LedLaunch());
      }
      return MaterialApp(
        title: Product.appName,
        debugShowCheckedModeBanner: false,
        theme: controllerTheme,
        home: Scaffold(
          body: snapshot.connectionState == ConnectionState.done
              ? Center(
                  child: InfoPanel(
                    'Could not open your library',
                    'Please check your device storage.',
                    Icons.warning_amber_rounded,
                    action: FilledButton(
                      onPressed: () => setState(() => ready = _load()),
                      child: const Text('Try again'),
                    ),
                  ),
                )
              : const Center(child: CircularProgressIndicator()),
        ),
      );
    },
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.storage, this.home = const Shell()});
  final Widget home;
  final Storage storage;
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider.value(value: storage),
      ChangeNotifierProvider(create: (_) => Lights(storage, LightGateway())),
      ChangeNotifierProvider(create: (_) => Modes(storage)),
      ChangeNotifierProvider(
        create: (context) =>
            Effects(context.read<Lights>(), context.read<Modes>()),
      ),
      ChangeNotifierProvider(
        create: (context) =>
            Music(storage, context.read<Lights>(), context.read<Modes>()),
      ),
    ],
    child: MaterialApp(
      title: Product.appName,
      debugShowCheckedModeBanner: false,
      theme: controllerTheme,
      routes: {'/devices': (_) => const DevicesScreen()},
      home: home,
    ),
  );
}
