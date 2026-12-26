// Run only with tool/local.py --browser-test. The browser then has a fixture camera.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:snapjolt/core/domain.dart';
import 'package:snapjolt/core/network.dart';
import 'package:snapjolt/core/preferences.dart';
import 'package:snapjolt/core/session.dart';
import 'package:snapjolt/main.dart';
import 'package:snapjolt/play/results.dart';
import 'package:snapjolt/play/score_card.dart';
import 'package:snapjolt/ui/design.dart';
import 'package:uuid/uuid.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Browser → Firebase → camera → model → score → history → deletion',
    (tester) async {
      const local = bool.fromEnvironment('SNAPJOLT_LAB');
      if (!kIsWeb || !local || !const bool.fromEnvironment('TEST_CAMERA')) {
        fail(
          'Launch with python tool/local.py --browser-test, which supplies the test camera.',
        );
      }
      final api = await CloudArcade.connect().timeout(
        const Duration(seconds: 40),
      );
      expect(api.local, isTrue);
      const id = Uuid();
      final name = 'j${id.v4().split('-').first}@example.test';
      final password = id.v4();
      final prefs = Preferences(persistent: false)..reduceMotion = true;
      final s = Session(api, prefs);
      await s.create(name, password, 'Zina', 'Martin', Game.echo);
      expect(s.player!.points, 0);
      expect(s.games!.limits.length, 3);
      await s.exit();
      await s.signIn(name, password);
      expect(s.player!.first, 'Zina');
      await tester.pumpWidget(SnapJolt(session: s));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Zina Martin'), findsOneWidget);
      Finder keyed(String key) => find.byKey(Key(key));
      Future<void> until(bool Function() condition, String label) async {
        final deadline = DateTime.now().add(const Duration(seconds: 34));
        while (!condition()) {
          if (DateTime.now().isAfter(deadline)) fail('Timeout at $label');
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> press(String key) async {
        final target = keyed(key);
        await until(() => target.evaluate().isNotEmpty, key);
        await tester.ensureVisible(target);
        await tester.pump(const Duration(milliseconds: 410));
        await tester.tap(target);
        await tester.pump(const Duration(milliseconds: 410));
      }

      // Go through the real Flutter routes, disclosure, lens and shutter.
      await press('tab.1');
      await press('game.duel');
      await press('intro.play');
      await press('intro.agree');
      for (int i = 1; i <= 5; i++) {
        final shutter = keyed('game.shutter');
        await until(
          () =>
              shutter.evaluate().isNotEmpty &&
              tester.widget<GestureDetector>(shutter).onTap != null,
          'camera ready for throw $i',
        );
        await press('game.shutter');
        await until(
          () => find.byType(TurnCard).evaluate().isNotEmpty,
          'classification $i',
        );
        final turn = tester.widget<TurnCard>(find.byType(TurnCard)).run;
        expect(turn.attempts, i);
        expect(turn.last?.label, 'rock');
        expect(turn.turn, i);
        expect(turn.throwsLog.length, i);
        await press('turn.next');
      }
      await until(() => find.byType(Results).evaluate().isNotEmpty, 'score');
      final done = tester.widget<Results>(find.byType(Results)).result;
      expect(done.early, isFalse);
      expect(done.attempts, 5);
      await press('results.share');
      await until(
        () =>
            keyed('card.export').evaluate().isNotEmpty &&
            !tester.widget<ActionButton>(keyed('card.export')).busy,
        'rendered score card',
      );
      expect(
        tester.widget<ScoreCard>(find.byType(ScoreCard)).score,
        done.score,
      );
      await press('card.cancel');
      await press('results.close');
      await until(() => s.player!.played == 1, 'dashboard refresh');
      expect(s.player!.points, done.score);
      expect(s.player!.activeId, isNull);
      final entries = await api
          .history(20)
          .firstWhere((r) => r.isNotEmpty)
          .timeout(const Duration(seconds: 10));
      expect(entries.single.id, done.id);
      final ranks = await api
          .standings()
          .firstWhere((r) => r.isNotEmpty)
          .timeout(const Duration(seconds: 10));
      expect(ranks.single.points, done.score);
      await press('tab.2');
      await until(
        () => find.text(s.player!.nickname).evaluate().isNotEmpty,
        'live standings',
      );
      await s.exit(deleteWithPassword: password);
      expect(api.uid, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      s.dispose();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
