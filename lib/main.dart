import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'app.dart';
import 'bootstrap.dart';
import 'core/di/injector.dart';
import 'features/shell/start_failed.dart';

Future<void> main() => _start();

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await bootstrap();
  } catch (e) {
    return runApp(
      StartFailed(
        error: e,
        retry: () async {
          // Half of the services may exist; the next try begins from nothing.
          await Get.deleteAll(force: true);
          await sl.reset();
          await _start();
        },
      ),
    );
  }
  runApp(const NoteItApp());
}
