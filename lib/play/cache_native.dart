import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<void> discardCapture(String path) async {
  final root = await getTemporaryDirectory();
  if (!p.isWithin(root.path, path)) return;
  final capture = File(path);
  if (await capture.exists()) await capture.delete();
}

/// Clean up orphaned CameraX captures if Android terminated the process mid-shot.
Future<void> sweepCaptures() async {
  final root = await getTemporaryDirectory();
  await for (final item in root.list(followLinks: false)) {
    if (item is File &&
        RegExp(r'^CAP[\d-]+\.jpg$').hasMatch(p.basename(item.path))) {
      if (DateTime.now().difference(await item.lastModified()).inMinutes > 5) {
        await item.delete();
      }
    }
  }
}
