import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'domain.dart';

/// Device preferences are intentionally independent of private profile data.
class Preferences extends ChangeNotifier {
  Preferences({this.persistent = true, this.french = false});
  final bool persistent;
  bool french, sound = true, vibration = true, reduceMotion = false;
  bool timer = false, reminders = false;
  final _sounds = <Cue, AudioPlayer>{};
  final _busy = <Cue>{};
  bool _disposed = false;
  FlutterLocalNotificationsPlugin? _notifier;
  SharedPreferencesAsync? _store;

  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'snapjolt_daily',
      'SnapJolt',
      channelDescription: 'Daily challenges and rewards',
      icon: 'ic_ping',
      importance: Importance.defaultImportance,
    ),
  );

  Future<void> load() async {
    if (!persistent) return;
    final store = _store = SharedPreferencesAsync();
    final local = await store.getAll();
    french = local['french'] as bool? ?? french;
    vibration = local['vibration'] as bool? ?? true;
    sound = local['sound'] as bool? ?? true;
    reduceMotion = local['motion'] as bool? ?? false;
    timer = local['timer'] as bool? ?? false;
    if (android) {
      try {
        final alerts = FlutterLocalNotificationsPlugin();
        await alerts.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_ping'),
          ),
        );
        _notifier = alerts;
        final granted =
            await _androidPlugin?.areNotificationsEnabled() ?? false;
        reminders = granted && local['reminders'] == true;
      } catch (_) {
        reminders = false;
      }
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin => _notifier
      ?.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> _change(String key, bool value) async {
    notifyListeners();
    if (persistent) await _store?.setBool(key, value);
  }

  Future<void> toggleLanguage() async {
    await _change('french', french = !french);
    if (reminders) await alerts(true);
  }

  Future<void> setTimer(bool value) => _change('timer', timer = value);
  Future<void> setSound(bool value) => _change('sound', sound = value);
  Future<void> setVibration(bool value) =>
      _change('vibration', vibration = value);
  Future<void> setMotion(bool value) => _change('motion', reduceMotion = value);

  Future<bool> alerts(bool value) async {
    if (!persistent) {
      reminders = value;
      notifyListeners();
      return true;
    }
    try {
      if (value) {
        if (await _androidPlugin?.requestNotificationsPermission() != true) {
          return false;
        }
        await _notifier!.periodicallyShow(
          id: 101,
          title: french
              ? 'Ton défi du jour est prêt'
              : 'Your daily game is ready',
          body: french
              ? 'Relève le défi dans SnapJolt et gagne 75 points bonus.'
              : 'Clear today’s game in SnapJolt for 75 bonus points.',
          repeatInterval: RepeatInterval.daily,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexact,
          payload: 'daily',
        );
      } else {
        await _notifier?.cancelAll();
      }
      await _change('reminders', reminders = value);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> reward(RoundResult result) async {
    if (!reminders || result.earned.isEmpty) return;
    try {
      await _notifier?.show(
        id: 102,
        title: french ? 'Nouveau badge !' : 'Badge unlocked!',
        body: french
            ? 'Découvre tes récompenses dans ton profil.'
            : 'Open your profile to see your rewards.',
        notificationDetails: _details,
      );
    } catch (_) {
      // Optional OS feedback should never block the saved result.
    }
  }

  Future<void> play(Cue cue) async {
    if (!persistent || _disposed) return;
    if (vibration && cue != Cue.tick && !kIsWeb) {
      if (cue == Cue.miss) {
        unawaited(HapticFeedback.mediumImpact());
      } else {
        unawaited(HapticFeedback.lightImpact());
      }
    }
    if (!sound || !_busy.add(cue)) return;
    try {
      final player = _sounds.putIfAbsent(
        cue,
        () => AudioPlayer(
          handleAudioSessionActivation: false,
          handleInterruptions: false,
        ),
      );
      if (player.audioSource == null) {
        await player.setAsset('assets/sounds/${cue.name}.wav');
      } else {
        await player.seek(Duration.zero);
      }
      if (!_disposed && sound) await player.play();
    } catch (_) {
      // Android may revoke audio focus when a call arrives.
    } finally {
      _busy.remove(cue);
    }
  }

  void quiet() {
    for (final player in _sounds.values) {
      unawaited(player.pause());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final player in _sounds.values) {
      unawaited(player.dispose());
    }
    super.dispose();
  }
}
