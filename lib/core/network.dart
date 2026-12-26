import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'domain.dart';

class CloudArcade implements ArcadeService {
  CloudArcade._(this._auth, this._store);
  final FirebaseAuth _auth;
  final FirebaseFirestore _store;
  final _client = http.Client();
  static const _ids = Uuid();
  static const _lab = bool.fromEnvironment(
    'SNAPJOLT_LAB',
    defaultValue: !kReleaseMode,
  );
  static const _host = '127.0.0.1';
  static const _origin = _lab
      ? 'http://127.0.0.1:18140'
      : String.fromEnvironment('API_ORIGIN');
  static Uri privacy({required bool french}) =>
      Uri.parse('$_origin/privacy?lang=${french ? 'fr' : 'en'}');

  static Future<CloudArcade> connect() async {
    const options = _lab
        ? FirebaseOptions(
            // Non-secret emulator placeholder in the Android SDK's key format.
            apiKey: 'A00000000000000000000000000000000000000',
            appId: kIsWeb
                ? '1:101010101010:web:abcd1234abcd1234'
                : '1:101010101010:android:abcd1234abcd1234',
            messagingSenderId: '101010101010',
            projectId: 'demo-snapjolt',
            authDomain: 'demo-snapjolt.firebaseapp.com',
          )
        : FirebaseOptions(
            apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
            appId: String.fromEnvironment('FIREBASE_APP_ID'),
            messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
            projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
          );
    if (!_lab &&
        (Uri.tryParse(_origin)?.scheme != 'https' ||
            Uri.parse(_origin).host.isEmpty ||
            Uri.parse(_origin).userInfo.isNotEmpty ||
            options.appId.isEmpty ||
            options.messagingSenderId.isEmpty ||
            options.projectId.startsWith('demo-') ||
            options.apiKey.isEmpty ||
            options.projectId.isEmpty)) {
      throw const ArcadeError('config');
    }
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
    final auth = FirebaseAuth.instance;
    final store = FirebaseFirestore.instance;
    if (!kIsWeb) store.settings = const Settings(persistenceEnabled: false);
    if (_lab) {
      await auth.useAuthEmulator(_host, 19139, automaticHostMapping: false);
      store.useFirestoreEmulator(_host, 18139, automaticHostMapping: false);
    }
    await auth.authStateChanges().first.timeout(const Duration(seconds: 12));
    return CloudArcade._(auth, store);
  }

  @override
  String? get uid => _auth.currentUser?.uid;
  @override
  String? get email => _auth.currentUser?.email;
  @override
  bool get local => _lab;

  Future<Json> _call(String method, String path, [Json? data]) async {
    try {
      for (final retry in [false, true]) {
        final user = _auth.currentUser;
        if (user == null) throw const ArcadeError('sign_in');
        final token = await user
            .getIdToken(retry)
            .timeout(const Duration(seconds: 12));
        final request = http.Request(method, Uri.parse('$_origin/v1/$path'));
        request.headers.addAll({
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        });
        if (data != null) request.body = jsonEncode(data);
        // Send an explicit empty object for native and web POSTs without arguments.
        if (method == 'POST' && data == null) request.body = '{}';
        final response = await _client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(const Duration(seconds: 25));
        if (response.statusCode == 401 && !retry) continue;
        if (response.statusCode >= 500) throw const ArcadeError('unavailable');
        final json = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
        if (response.statusCode != 200) {
          throw ArcadeError(json['error'] as String? ?? 'unavailable');
        }
        return json;
      }
      throw const ArcadeError('sign_in');
    } on http.ClientException {
      throw const ArcadeError('offline');
    } on TimeoutException {
      throw const ArcadeError('offline');
    } on FormatException {
      throw const ArcadeError('unavailable');
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> register(String email, String password) async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> requestReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount(String password) async {
    final user = _auth.currentUser!;
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
    await user.getIdToken(true);
    await _call('DELETE', 'me');
    await signOut();
  }

  @override
  Future<Profile> saveProfile(String first, String last, Game avatar) async =>
      Profile(
        await _call('PUT', 'me', {
          'first': first,
          'last': last,
          'avatar': avatar.name,
        }),
      );

  @override
  Future<Profile> fetchProfile() async => Profile(await _call('GET', 'me'));

  @override
  Future<Catalog> catalog() async => Catalog(await _call('GET', 'games'));

  @override
  Future<Run> start(Game game, Room room) async => Run(
    await _call('POST', 'runs', {
      'id': _ids.v4(),
      'game': game.name,
      'room': room.name,
    }),
  );

  Future<Run> _validate(String id, String turn) async =>
      Run(await _call('POST', 'runs/$id/validate', {'id': turn}));

  @override
  Future<Run> resume(String id) async {
    final state = Run(await _call('GET', 'runs/$id'));
    return state.pending == null ? state : await _validate(id, state.pending!);
  }

  @override
  Future<Run> submit(
    Run run,
    String requestId,
    String jpeg,
    String? target,
  ) async {
    await _call('POST', 'runs/${run.id}/classify', {
      'id': requestId,
      'version': run.attempts,
      'jpeg': jpeg,
      'target': target,
    });
    return _validate(run.id, requestId);
  }

  @override
  Future<RoundResult?> finish(String id) async {
    final result = await _call('POST', 'runs/$id/finish');
    return result['cancelled'] == true ? null : RoundResult(result);
  }

  @override
  Stream<List<Standing>> standings() => _store
      .collection('standings')
      .orderBy('points', descending: true)
      .limit(50)
      .snapshots()
      .map(
        (snapshot) => Standing.rankRows([
          for (final doc in snapshot.docs) (doc.id, doc.data()),
        ]),
      );

  @override
  Stream<List<RoundResult>> history(int limit) => _store
      .collection('players')
      .doc(uid!)
      .collection('history')
      .orderBy('finished', descending: true)
      .limit(limit)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            RoundResult({
              ...doc.data(),
              'finished': (doc['finished'] as Timestamp)
                  .toDate()
                  .toUtc()
                  .toIso8601String(),
            }),
        ],
      );

  @override
  void close() => _client.close();
}
