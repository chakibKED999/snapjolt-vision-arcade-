import 'package:web/web.dart' as web;

/// Keep the Firebase notice visible and use the same language as the arcade.
void syncBrowser({required bool french, required bool lab}) {
  web.document.documentElement?.setAttribute('lang', french ? 'fr' : 'en');
  if (!lab) return;
  final warning = web.document.querySelector('.firebase-emulator-warning');
  warning?.textContent = french
      ? 'Mode Lab · Utilise seulement des identifiants de test.'
      : 'Lab mode · Use test credentials only.';
}
