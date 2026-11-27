import 'package:material_ui/material_ui.dart';

import '../app/operator_app.dart';
import '../settings/app_settings.dart';
import '../storage/app_storage.dart';
import '../storage/layout_repository.dart';
import 'web_display_stub.dart'
    if (dart.library.js_interop) 'web_display.dart'
    as display;

Future<void> start(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (display.startDisplayIfRequested()) return;
  final storage = MemoryStorage();
  runApp(
    OperatorApp(
      settings: await AppSettings.load(storage),
      layouts: LayoutRepository(storage),
      output: display.createDisplayOutput(),
    ),
  );
}
