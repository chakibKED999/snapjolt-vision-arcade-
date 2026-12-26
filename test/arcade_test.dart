import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/core/session.dart';
import 'package:snapjolt/play/intro.dart';
import 'package:snapjolt/play/lens.dart';
import 'package:snapjolt/play/play_page.dart';
import 'package:snapjolt/play/results.dart';
import 'package:snapjolt/ui/profile.dart';
import 'package:snapjolt/ui/records.dart';

import 'support/harness.dart';
import 'support/lab.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('Upload is resized, orientation corrected, and EXIF stripped', () {
    final photo = img.Image(width: 1250, height: 640);
    photo.exif.imageIfd.orientation = 6;
    photo.exif.imageIfd.make = 'test camera';
    final result = img.decodeJpg(
      base64Decode(preparePhoto(img.encodeJpg(photo))),
    )!;
    expect(result.width, lessThan(960));
    expect(result.height, 960);
    expect(result.exif.imageIfd.make, isNull);
    expect(result.exif.imageIfd.orientation, isNull);
  });
  test('No arbitrary bytes can become a submitted photo', () {
    expect(
      () => preparePhoto(base64Decode('YWJj')),
      throwsA(isA<ArcadeError>()),
    );
  });
  test(
    'Session restores without a new login and clears profile on logout',
    () async {
      final s = await example();
      expect(s.stage, Stage.ready);
      expect(s.player!.fullName, 'Lina Benali');
      await s.exit();
      expect(s.api.uid, isNull);
      expect(s.player, isNull);
      expect(s.stage, Stage.signedOut);
      s.dispose();
    },
  );
  test(
    'An interrupted registration can finish on the existing account',
    () async {
      final api = LabService(authenticated: false)..failSave = true;
      final s = await example(service: api);
      await expectLater(
        s.create('l@example.test', 'unique-only', 'Ali', 'Haddad', Game.duel),
        throwsA(isA<ArcadeError>()),
      );
      expect(s.stage, Stage.incomplete);
      expect(api.authenticated, isTrue);
      api.failSave = false;
      await s.save(' Ali ', 'Haddad', Game.bingo);
      expect(s.stage, Stage.ready);
      expect(s.player!.fullName, 'Ali Haddad');
      s.dispose();
    },
  );

  testWidgets(
    'Registration, game library, profile, settings, logout and reset link',
    (t) async {
      sizeAt(t);
      final api = LabService(authenticated: false, fresh: true);
      final s = await example(service: api);
      await t.pumpWidget(renderApp(s, null));
      await t.pumpAndSettle();
      await tap(t, key('auth.switch'));
      await tap(t, key('auth.submit'));
      expect(find.text('Enter a name'), findsNWidgets(2));
      await t.enterText(find.byType(TextFormField).at(0), 'Nour');
      await t.enterText(find.byType(TextFormField).at(1), 'Amrani');
      await t.enterText(key('auth.email'), 'nour@example.test');
      await t.enterText(key('auth.password'), 'unique-only');
      await tap(t, key('auth.submit'));
      expect(find.text('Nour Amrani'), findsOneWidget);
      await tap(t, key('tab.1'));
      for (final g in Game.values) {
        await tap(t, key('game.${g.name}'));
        expect(find.byType(GameIntro), findsOneWidget);
        expect(key('intro.play'), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await tap(t, key('tab.2'));
      expect(find.byType(Rankings), findsOneWidget);
      await tap(t, key('tab.3'));
      await tap(t, find.byTooltip('Edit profile'));
      await t.enterText(find.byType(TextFormField).first, 'Lila');
      await tap(t, find.text('Save changes'));
      expect(find.text('Lila Amrani'), findsOneWidget);
      await t.drag(find.byType(ListView).first, const Offset(0, 300));
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Settings'));
      expect(find.byType(SettingsPage), findsOneWidget);
      await tap(t, find.text('Sign out'));
      expect(key('auth.email'), findsOneWidget);
      await tap(t, find.text('Forgot password?'));
      await t.enterText(key('auth.email'), 'nour@example.test');
      await tap(t, key('auth.submit'));
      expect(api.resetEmail, 'nour@example.test');
      await tap(t, find.text('Back to sign in'));
      await t.enterText(key('auth.email'), 'nour@example.test');
      await t.enterText(key('auth.password'), 'wrong');
      await tap(t, key('auth.submit'));
      expect(find.textContaining('Check your email'), findsOneWidget);
      await t.enterText(key('auth.password'), 'unique-only');
      await tap(t, key('auth.submit'));
      expect(s.stage, Stage.ready);
      await t.pumpWidget(const SizedBox.shrink());
      s.dispose();
    },
  );

  testWidgets(
    'Real UI flow handles permission retry, double tap, lost response, finish and replay',
    (t) async {
      sizeAt(t);
      final fixture = File('.local/samples/fist.jpg');
      final capture = fixture.existsSync()
          ? base64Encode(fixture.readAsBytesSync())
          : base64Encode(img.encodeJpg(img.Image(width: 128, height: 128)));
      final lens = TestLens(initial: CameraStatus.denied, testJpeg: capture);
      final service = LabService()..loseValidation = true;
      final s = await example(service: service);
      final run = await service.start(Game.duel, Room.desk);
      await t.pumpWidget(renderApp(s, PlayPage(initial: run, lens: lens)));
      await t.pumpAndSettle();
      expect(find.textContaining('Allow camera access'), findsOneWidget);
      await tap(t, find.text('Try again'));
      await t.tap(key('game.shutter'));
      await t.pumpAndSettle();
      expect(key('game.shutter'), findsNothing);
      expect(service.sent, 1);
      await tap(t, find.text('Try again'));
      expect(find.text('You win the throw!'), findsOneWidget);
      expect(service.sent, 1);
      await tap(t, key('turn.next'));
      await t.tap(key('game.shutter'));
      await t.tap(key('game.shutter'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(service.sent, 2);
      expect(lens.shots, 2);
      await tap(t, key('turn.next'));
      expect(service.finished, 1);
      expect(find.byType(Results), findsOneWidget);
      await tap(t, key('results.again'));
      expect(key('game.shutter'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      s.dispose();
    },
  );

  testWidgets('Memory hides the signs before the camera opens and can replay', (
    t,
  ) async {
    sizeAt(t);
    final s = await example();
    final lens = TestLens();
    await t.pumpWidget(
      renderApp(s, PlayPage(initial: Run(gameJson(Game.echo)), lens: lens)),
    );
    await t.pumpAndSettle();
    await t.tap(key('echo.watch'));
    await t.pump();
    expect(find.text('Paper'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1300));
    expect(find.text('Thumbs up'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1300));
    await t.pumpAndSettle();
    expect(find.text('Thumbs up'), findsNothing);
    expect(key('game.shutter'), findsOneWidget);
    await tap(t, find.byTooltip('Replay signs'));
    expect(lens.closed, greaterThan(0));
    expect(key('echo.watch'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    s.dispose();
  });

  testWidgets(
    'Bingo tile selection, timer cancellation and pause never send an accidental frame',
    (t) async {
      sizeAt(t);
      final s = await example();
      s.prefs.timer = true;
      final lens = TestLens();
      await t.pumpWidget(
        renderApp(s, PlayPage(initial: Run(gameJson(Game.bingo)), lens: lens)),
      );
      await t.pumpAndSettle();
      await tap(t, key('tile.cup'));
      expect(find.text('Cup'), findsOneWidget);
      await t.tap(key('game.shutter'));
      await t.pump();
      expect(find.text('3'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(seconds: 4));
      expect(lens.shots, 0);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Change tile'));
      expect(key('tile.cup'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      s.dispose();
    },
  );

  testWidgets(
    'A declined disclosure starts no game and logout clears consent',
    (t) async {
      sizeAt(t);
      final api = LabService();
      final s = await example(service: api);
      await t.pumpWidget(renderApp(s, const GameIntro(Game.echo)));
      await t.pumpAndSettle();
      await tap(t, key('intro.play'));
      await tap(t, find.text('Not now'));
      expect(api.current, isNull);
      expect(s.cameraConsent, isFalse);
      await tap(t, key('intro.play'));
      await tap(t, key('intro.agree'));
      expect(s.cameraConsent, isTrue);
      expect(key('echo.watch'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      await s.exit();
      expect(s.cameraConsent, isFalse);
      s.dispose();
    },
  );

  testWidgets(
    'Pause releases the camera and prevents a hidden Echo countdown',
    (t) async {
      sizeAt(t);
      final s = await example();
      final lens = TestLens();
      await t.pumpWidget(
        renderApp(s, PlayPage(initial: Run(gameJson(Game.echo)), lens: lens)),
      );
      await t.pumpAndSettle();
      await tap(t, key('echo.watch'));
      await tap(t, find.byTooltip('Leave game'));
      await t.pump(const Duration(seconds: 4));
      expect(lens.requested, isFalse);
      await tap(t, find.text('Keep playing'));
      expect(key('echo.watch'), findsOneWidget);
      await tap(t, key('echo.watch'));
      await t.pump(const Duration(milliseconds: 2600));
      await t.pumpAndSettle();
      expect(lens.status, CameraStatus.live);
      await tap(t, find.byTooltip('Leave game'));
      expect(lens.status, CameraStatus.stopped);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(lens.status, CameraStatus.stopped);
      await tap(t, find.text('Keep playing'));
      expect(lens.status, CameraStatus.live);
      expect(lens.shots, 0);
      await t.pumpWidget(const SizedBox.shrink());
      s.dispose();
    },
  );

  testWidgets('Canceling deletion preserves the account and clears the field', (
    t,
  ) async {
    sizeAt(t);
    final s = await example();
    await t.pumpWidget(renderApp(s, null));
    await t.pumpAndSettle();
    await tap(t, key('tab.3'));
    await tap(t, find.byTooltip('Settings'));
    await tap(t, find.text('Delete account'));
    await t.enterText(key('erase.password'), 'discard-me');
    await tap(t, find.text('Cancel'));
    expect(s.stage, Stage.ready);
    await tap(t, find.text('Delete account'));
    expect(
      t.widget<TextField>(key('erase.password')).controller!.text,
      isEmpty,
    );
    await t.enterText(key('erase.password'), 'confirm-test');
    await tap(t, key('erase.confirm'));
    expect(s.stage, Stage.signedOut);
    expect(key('auth.email'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    s.dispose();
  });

  for (final testCase in [
    (const Size(320, 568), 1.0, true),
    (const Size(320, 568), 1.7, true),
    (const Size(430, 932), 2.0, false),
    (const Size(375, 720), 1.45, true),
    (const Size(600, 900), 1.2, false),
  ]) {
    testWidgets(
      'Responsive paths ${testCase.$1} with text scale ${testCase.$2}',
      (t) async {
        sizeAt(t, testCase.$1, testCase.$2);
        final s = await example(french: testCase.$3);
        final l = await example(french: testCase.$3, authenticated: false);
        await t.pumpWidget(renderApp(l, null));
        await t.pumpAndSettle();
        await tap(t, key('auth.switch'));
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(renderApp(s, null));
        for (int index = 0; index < 4; index++) {
          s.go(index);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: 'tab $index');
        }
        for (final page in [
          const SettingsPage(),
          const HistoryPage(),
          for (final game in Game.values) GameIntro(game),
          for (final game in Game.values)
            PlayPage(initial: Run(gameJson(game)), lens: TestLens()),
          Scaffold(
            body: Results(
              RoundResult(demoResult),
              replay: () {},
              close: () {},
              busy: false,
            ),
          ),
        ]) {
          await t.pumpWidget(const SizedBox.shrink());
          await t.pumpWidget(renderApp(s, page));
          await t.pumpAndSettle();
          expect(
            t.takeException(),
            isNull,
            reason: page.runtimeType.toString(),
          );
        }
        await t.pumpWidget(const SizedBox.shrink());
        s.dispose();
        l.dispose();
      },
    );
  }
}
