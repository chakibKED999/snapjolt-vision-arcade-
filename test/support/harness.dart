import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapjolt/core/session.dart';
import 'package:snapjolt/main.dart';
import 'package:snapjolt/ui/design.dart';

Future<void> loadFonts() async {
  for (final entry in {
    'Jakarta': 'PlusJakartaSans',
    'Bricolage': 'BricolageGrotesque',
  }.entries) {
    final loader = FontLoader(entry.key)
      ..addFont(rootBundle.load('assets/fonts/${entry.value}.ttf'));
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  final font = File(
    '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      font.existsSync()
          ? Future.value(ByteData.sublistView(font.readAsBytesSync()))
          : rootBundle.load('fonts/MaterialIcons-Regular.otf'),
    );
  await icons.load();
}

void sizeAt(
  WidgetTester t, [
  Size size = const Size(390, 844),
  double text = 1,
]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

Widget renderApp(Session s, Widget? content, {Key? key, bool pushed = false}) {
  return RepaintBoundary(
    key: key,
    child: content == null
        ? SnapJolt(session: s)
        : ArcadeScope(
            session: s,
            child: MaterialApp(
              theme: joltTheme(),
              debugShowCheckedModeBanner: false,
              home: pushed ? const Scaffold() : content,
              initialRoute: pushed ? '/preview' : null,
              routes: {if (pushed) '/preview': (_) => content},
            ),
          ),
  );
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Finder key(String key) => find.byKey(ValueKey(key));
