// Render actual Flutter widgets using sample player records from the test package.
// Run with: flutter test tool/render_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/play/intro.dart';
import 'package:snapjolt/play/play_page.dart';
import 'package:snapjolt/play/results.dart';
import 'package:snapjolt/play/score_card.dart';
import 'package:snapjolt/ui/home.dart';
import 'package:snapjolt/ui/profile.dart';
import 'package:snapjolt/ui/records.dart';

import '../test/support/harness.dart';
import '../test/support/lab.dart';
import 'store_art.dart';

Future<void> outputPng(ui.Image image, File file, {bool alpha = false}) async {
  if (alpha) {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    file.writeAsBytesSync(png!.buffer.asUint8List());
  } else {
    final raw = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final rgba = img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: raw.buffer,
      bytesOffset: raw.offsetInBytes,
      numChannels: 4,
    );
    file.writeAsBytesSync(
      img.encodePng(rgba.convert(numChannels: 3), level: 5),
    );
  }
  image.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  testWidgets('Export localized feature graphics and the Play icon', (t) async {
    const dense = bool.fromEnvironment('STORE');
    final dir = Directory(dense ? 'docs/store' : '.local/screens')
      ..createSync(recursive: true);
    const boundary = Key('art');
    for (final (name, size, art) in [
      ('feature-en', const Size(1024, 500), const StoreBanner(french: false)),
      ('feature-fr', const Size(1024, 500), const StoreBanner(french: true)),
      ('icon', const Size(512, 512), const StoreIcon()),
      if (!dense)
        (
          'card',
          const Size(360, 450),
          const ScoreCard(
            game: Game.duel,
            score: 325,
            hits: 4,
            attempts: 5,
            french: true,
          ),
        ),
    ]) {
      sizeAt(t, size);
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MediaQuery(
            data: MediaQueryData(size: size),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: DefaultTextStyle(
                style: const TextStyle(decoration: TextDecoration.none),
                child: art,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (int i = 0; i < 4; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await t.pump(const Duration(milliseconds: 160));
      }
      final render = t.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      await t.runAsync(() async {
        await outputPng(
          await render.toImage(),
          File('${dir.path}/$name.png'),
          alpha: name == 'icon',
        );
      });
      expect(t.takeException(), isNull, reason: name);
    }
  });
  testWidgets('Capture three actual app screens for the project overview', (
    t,
  ) async {
    const dense = bool.fromEnvironment('STORE');
    final output = File(
      dense ? 'docs/showcase.png' : '.local/screens/showcase.png',
    );
    final s = await example();
    s.go(1);
    const boundary = Key('gallery');
    const size = Size(1350, 920);
    sizeAt(t, size);
    Widget phone(Widget page) => DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1B2B),
        borderRadius: BorderRadius.circular(37),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2C37225F),
            offset: Offset(0, 14),
            blurRadius: 22,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: SizedBox(
            width: 390,
            height: 844,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(390, 844)),
              child: renderApp(s, page),
            ),
          ),
        ),
      ),
    );
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xffEAE7FF), Color(0xffD8D0FE)],
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                phone(const ArcadeHome()),
                phone(
                  PlayPage(
                    initial: Run({
                      ...gameJson(Game.bingo),
                      'marked': [0, 4],
                      'score': 100,
                      'hits': 2,
                      'attempts': 2,
                    }),
                    lens: TestLens(),
                  ),
                ),
                phone(
                  Scaffold(
                    body: Results(
                      RoundResult(demoResult),
                      replay: () {},
                      close: () {},
                      busy: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (int i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await t.pump(const Duration(milliseconds: 125));
    }
    final layer = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
    await t.runAsync(() async => outputPng(await layer.toImage(), output));
    await t.pumpWidget(const SizedBox.shrink());
    s.dispose();
    expect(t.takeException(), isNull);
  });
  testWidgets('Render the arcade at phone dimensions', (t) async {
    const dense = bool.fromEnvironment('STORE');
    const w = dense ? 450.0 : 390.0, h = dense ? 800.0 : 844.0;
    sizeAt(t, const Size(w, h));
    final output = Directory(dense ? 'docs/screens' : './.local/screens')
      ..createSync(recursive: true);
    final s = await example();
    final login = await example(authenticated: false);
    final french = await example(french: true);
    final fresh = await example(service: LabService(fresh: true));
    const boundary = ValueKey('capture');
    Future<void> capture(String name) async {
      await t.pumpAndSettle();
      for (int i = 0; i < 3; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await t.pump(const Duration(milliseconds: 110));
      }
      final render = t.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      await t.runAsync(() async {
        final image = await render.toImage(pixelRatio: dense ? 2.4 : 1.25);
        await outputPng(image, File('${output.path}/$name.png'), alpha: !dense);
      });
      expect(t.takeException(), isNull, reason: name);
    }

    Future<void> screen(String name, Widget page) async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        renderApp(
          s,
          page,
          key: boundary,
          pushed:
              page is HistoryPage || page is SettingsPage || page is GameIntro,
        ),
      );
      await capture(name);
    }

    await t.pumpWidget(renderApp(login, null, key: boundary));
    await capture('login');
    await tap(t, key('auth.switch'));
    await capture('signup');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(renderApp(s, null, key: boundary));
    for (final (i, title) in [
      'home',
      'games',
      'standings',
      'profile',
    ].indexed) {
      s.go(i);
      await capture(title);
    }
    await screen('history', const HistoryPage());
    await screen('settings', const SettingsPage());
    await screen('instructions', const GameIntro(Game.duel));
    await screen(
      'echo',
      PlayPage(initial: Run(gameJson(Game.echo)), lens: TestLens()),
    );
    await screen(
      'bingo',
      PlayPage(
        initial: Run({
          ...gameJson(Game.bingo),
          'marked': [0, 4],
          'score': 100,
          'hits': 2,
          'attempts': 2,
        }),
        lens: TestLens(),
      ),
    );
    if (!dense) {
      final file = File('.local/samples/fist.jpg');
      if (file.existsSync()) {
        await screen(
          'camera',
          PlayPage(
            initial: Run(gameJson(Game.duel)),
            lens: TestLens(testJpeg: base64Encode(file.readAsBytesSync())),
          ),
        );
      }
    }
    await screen(
      'duel',
      Scaffold(
        body: TurnCard(
          Run({
            ...gameJson(Game.duel),
            'turn': 2,
            'attempts': 2,
            'hits': 2,
            'score': 120,
            'throws': [
              {'you': 'scissors', 'bot': 'paper', 'outcome': 'win'},
              {'you': 'paper', 'bot': 'rock', 'outcome': 'win'},
            ],
            'last': {
              'label': 'paper',
              'bot': 'rock',
              'outcome': 'win',
              'confidence': .929,
              'delta': 60,
            },
          }),
          next: () {},
          exit: () {},
        ),
      ),
    );
    await screen(
      'results',
      Scaffold(
        body: Results(
          RoundResult(demoResult),
          replay: () {},
          close: () {},
          busy: false,
        ),
      ),
    );
    if (dense) {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(renderApp(french, null, key: boundary));
      await capture('accueil');
      french.go(1);
      await capture('jeux');
      s.prefs.french = true;
      await screen(
        'grille',
        PlayPage(
          initial: Run({
            ...gameJson(Game.bingo),
            'marked': [0, 4],
            'score': 100,
            'hits': 2,
            'attempts': 2,
          }),
          lens: TestLens(),
        ),
      );
      await screen(
        'memoire',
        PlayPage(initial: Run(gameJson(Game.echo)), lens: TestLens()),
      );
      await screen(
        'points',
        Scaffold(
          body: Results(
            RoundResult(demoResult),
            replay: () {},
            close: () {},
            busy: false,
          ),
        ),
      );
      await screen('regles', const GameIntro(Game.duel));
    }
    if (!dense) {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(renderApp(french, null, key: boundary));
      await capture('french');
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(renderApp(fresh, null, key: boundary));
      await capture('empty');
    }
    await t.pumpWidget(const SizedBox.shrink());
    for (final player in [s, login, french, fresh]) {
      player.dispose();
    }
  });
}
