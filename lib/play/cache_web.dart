import 'package:web/web.dart' as web;

Future<void> discardCapture(String path) async {
  if (path.startsWith('blob:')) web.URL.revokeObjectURL(path);
}

Future<void> sweepCaptures() async {}
