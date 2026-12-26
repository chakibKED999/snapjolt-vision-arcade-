import 'dart:async';

import 'package:flutter/material.dart';

import 'domain.dart';
import 'preferences.dart';

enum Stage { restoring, signedOut, incomplete, ready, failed }

class Session extends ChangeNotifier {
  Session(this.api, this.prefs) {
    prefs.addListener(_changed);
  }
  final ArcadeService api;
  final Preferences prefs;
  Stage stage = Stage.restoring;
  Object? error;
  Profile? player;
  Catalog? games;
  bool _disposed = false;
  int _generation = 0;
  int homeIndex = 0;
  // Ask once for each signed-in session, before creating or resuming a game.
  bool cameraConsent = false;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void go(int index) {
    homeIndex = index;
    _changed();
  }

  Future<void> restore() async {
    if (api.uid == null) {
      stage = Stage.signedOut;
      _changed();
      return;
    }
    stage = Stage.restoring;
    _changed();
    try {
      await refresh();
    } catch (failure) {
      error = failure;
      stage = switch (failure) {
        ArcadeError(code: 'profile_missing') => Stage.incomplete,
        _ => Stage.failed,
      };
      _changed();
    }
  }

  Future<void> refresh() async {
    final serial = ++_generation;
    final profile = await api.fetchProfile();
    final catalog = await api.catalog();
    if (_disposed || serial != _generation) return;
    player = profile;
    games = catalog;
    stage = Stage.ready;
    error = null;
    _changed();
  }

  Future<void> signIn(String email, String password) async {
    await api.signIn(email.trim(), password);
    await restore();
  }

  Future<void> create(
    String email,
    String password,
    String first,
    String last,
    Game avatar,
  ) async {
    await api.register(email.trim(), password);
    try {
      await save(first, last, avatar);
    } catch (_) {
      // Firebase Auth may have succeeded while the API was unavailable.
      // Complete that account on the next visit without signing up twice.
      stage = Stage.incomplete;
      _changed();
      rethrow;
    }
  }

  Future<void> save(String first, String last, Game avatar) async {
    _generation++;
    final profile = await api.saveProfile(first.trim(), last.trim(), avatar);
    games ??= await api.catalog();
    player = profile;
    stage = Stage.ready;
    _changed();
  }

  Future<void> exit({String? deleteWithPassword}) async {
    _generation++;
    if (deleteWithPassword == null) {
      await api.signOut();
    } else {
      await api.deleteAccount(deleteWithPassword);
    }
    if (prefs.reminders) await prefs.alerts(false);
    player = null;
    games = null;
    homeIndex = 0;
    cameraConsent = false;
    stage = Stage.signedOut;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    prefs.removeListener(_changed);
    api.close();
    prefs.dispose();
    super.dispose();
  }
}

class ArcadeScope extends InheritedNotifier<Session> {
  const ArcadeScope({super.key, required Session session, required super.child})
    : super(notifier: session);
}

extension ArcadeContext on BuildContext {
  Session get session =>
      dependOnInheritedWidgetOfExactType<ArcadeScope>()!.notifier!;
  Session get read => getInheritedWidgetOfExactType<ArcadeScope>()!.notifier!;
  bool get fr => session.prefs.french;
  String t(String english, String french) => fr ? french : english;
  bool get still =>
      session.prefs.reduceMotion || MediaQuery.disableAnimationsOf(this);
}
