import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/domain.dart';
import '../core/network.dart';
import '../core/session.dart';
import 'design.dart';
import 'words.dart';

enum _Mode { login, register, reset }

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.complete = false});
  final bool complete;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _key = GlobalKey<FormState>();
  final _first = TextEditingController(), _last = TextEditingController();
  final _email = TextEditingController(), _password = TextEditingController();
  bool _busy = false, _obscure = true, _resetSent = false;
  var _mode = _Mode.login;
  Object? _error;

  bool get creating => _mode == _Mode.register || widget.complete;
  bool get resetting => _mode == _Mode.reset && !widget.complete;
  bool get login => !creating && !resetting;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void switchMode(_Mode mode) {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    _key.currentState?.reset();
    setState(() {
      _mode = mode;
      _error = null;
      _resetSent = false;
      _password.clear();
      _obscure = true;
    });
  }

  Future<void> submit() async {
    if (_busy || !_key.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final s = context.read;
    final email = _email.text.trim(), password = _password.text;
    setState(() {
      _busy = true;
      _error = null;
      _resetSent = false;
    });
    try {
      if (resetting) {
        await s.api.requestReset(email);
        if (mounted) setState(() => _resetSent = true);
      } else if (widget.complete) {
        await s.save(_first.text, _last.text, Game.duel);
      } else if (creating) {
        await s.create(email, password, _first.text, _last.text, Game.duel);
        TextInput.finishAutofillContext();
      } else {
        await s.signIn(email, password);
        TextInput.finishAutofillContext();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context;
    final s = c.session;
    final small = MediaQuery.sizeOf(c).height < 720;
    final title = widget.complete
        ? c.t('One last step', 'Dernière étape')
        : resetting
        ? c.t('Reset password', 'Mot de passe oublié')
        : creating
        ? c.t('Create account', 'Créer un compte')
        : c.t('Welcome back!', 'Bon retour !');
    final subtitle = widget.complete
        ? c.t(
            'Add your name to finish setting up your player profile.',
            'Ajoute ton nom pour terminer ton profil.',
          )
        : resetting
        ? c.t(
            'We’ll send a reset link to your account email.',
            'Reçois un lien de réinitialisation par e-mail.',
          )
        : creating
        ? c.t(
            'Your real name stays private. We give you a nickname for the leaderboard.',
            'Ton nom reste privé. Un pseudo est créé pour le classement.',
          )
        : c.t(
            'Sign in to play with your camera.',
            'Connecte-toi pour jouer avec ta caméra.',
          );
    final action = widget.complete
        ? c.t('Finish profile', 'Terminer le profil')
        : creating
        ? c.t('Create account', 'Créer un compte')
        : resetting
        ? c.t('Send reset link', 'Envoyer le lien')
        : c.t('Sign in', 'Se connecter');
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        key: ValueKey((creating, resetting)),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: _WelcomeArt(
              height: creating ? (small ? 152 : 195) : (small ? 205 : 265),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
            sliver: SliverToBoxAdapter(
              child: Form(
                key: _key,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title, style: headline(33)),
                      gap8,
                      Text(
                        subtitle,
                        style: body(14, color: InkTone.soft, weight: 550),
                      ),
                      gap20,
                      if (creating) ...[
                        NameFields(first: _first, last: _last),
                        gap12,
                      ],
                      if (!widget.complete) ...[
                        TextFormField(
                          key: const Key('auth.email'),
                          controller: _email,
                          autofillHints: const [AutofillHints.email],
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          textInputAction: resetting
                              ? TextInputAction.done
                              : TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: c.t('Email address', 'Adresse e-mail'),
                            prefixIcon: const Icon(
                              Icons.alternate_email_rounded,
                              size: 21,
                            ),
                          ),
                          validator: (value) =>
                              RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(value?.trim() ?? '')
                              ? null
                              : c.t(
                                  'Enter a valid email address.',
                                  'Saisis une adresse e-mail valide.',
                                ),
                          onFieldSubmitted: resetting ? (_) => submit() : null,
                        ),
                        if (!resetting) ...[
                          gap12,
                          TextFormField(
                            key: const Key('auth.password'),
                            controller: _password,
                            autofillHints: [
                              creating
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            obscureText: _obscure,
                            enableSuggestions: false,
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: c.t('Password', 'Mot de passe'),
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                size: 21,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? c.t(
                                        'Show password',
                                        'Afficher le mot de passe',
                                      )
                                    : c.t(
                                        'Hide password',
                                        'Masquer le mot de passe',
                                      ),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 21,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                            onFieldSubmitted: (_) => submit(),
                            validator: (v) => (v ?? '').isEmpty
                                ? c.t(
                                    'Enter your password.',
                                    'Saisis ton mot de passe.',
                                  )
                                : creating && v!.length < 8
                                ? c.t(
                                    'Use at least 8 characters.',
                                    'Utilise au moins 8 caractères.',
                                  )
                                : null,
                          ),
                        ],
                      ],
                      if (login)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => switchMode(_Mode.reset),
                            child: Text(
                              c.t('Forgot password?', 'Mot de passe oublié ?'),
                            ),
                          ),
                        )
                      else
                        gap20,
                      if (_error != null) ...[
                        Notice(c.failure(_error), bad: true),
                        gap12,
                      ],
                      if (_resetSent) ...[
                        Notice(
                          s.api.local
                              ? c.t(
                                  'In Lab mode the reset link is in .local/firebase.log on the host.',
                                  'En mode Lab, le lien se trouve dans .local/firebase.log sur le PC.',
                                )
                              : c.t(
                                  'If this address has an account, check your inbox for a reset link.',
                                  'Si ce compte existe, consulte tes e-mails pour réinitialiser ton mot de passe.',
                                ),
                          icon: Icons.mark_email_read_outlined,
                        ),
                        gap12,
                      ],
                      ActionButton(
                        action,
                        key: const Key('auth.submit'),
                        onPressed: submit,
                        busy: _busy,
                      ),
                      gap10,
                      if (widget.complete)
                        TextButton(
                          onPressed: _busy ? null : () => s.exit(),
                          child: Text(c.t('Sign out', 'Se déconnecter')),
                        )
                      else if (resetting)
                        TextButton.icon(
                          onPressed: () => switchMode(_Mode.login),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: Text(
                            c.t('Back to sign in', 'Retour à la connexion'),
                          ),
                        )
                      else
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              creating
                                  ? c.t('Already a player?', 'Déjà un compte ?')
                                  : c.t('New to SnapJolt?', 'Nouveau ici ?'),
                              style: body(14, color: InkTone.soft),
                            ),
                            TextButton(
                              key: const Key('auth.switch'),
                              onPressed: () => switchMode(
                                creating ? _Mode.login : _Mode.register,
                              ),
                              child: Text(
                                creating
                                    ? c.t('Sign in', 'Se connecter')
                                    : c.t('Create account', 'Créer un compte'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () => privacySheet(c),
                      child: Text(
                        c.t('Privacy', 'Confidentialité'),
                        style: body(12, color: InkTone.soft),
                      ),
                    ),
                    if (s.api.local)
                      TextButton.icon(
                        icon: const Icon(Icons.cable_rounded, size: 15),
                        onPressed: () => labInfo(c),
                        label: Text(
                          c.t('Lab mode', 'Mode Lab'),
                          style: body(12, color: InkTone.grape),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeArt extends StatelessWidget {
  const _WelcomeArt({required this.height});
  final double height;
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final base = height.clamp(0.0, width * .8);
    final inset = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height + inset,
      child: ArtBox(
        Game.bingo,
        radius: 0,
        purple: true,
        center: const Alignment(.1, .68),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 22,
              top: inset + 12,
              right: 18,
              child: Row(
                children: [
                  const Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Brand(inverted: true),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: context.session.prefs.toggleLanguage,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: .15),
                    ),
                    icon: const Icon(Icons.language_rounded, size: 18),
                    label: Text(
                      context.fr ? 'EN' : 'FR',
                      style: body(13, weight: 800, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: base * .22,
              left: width * .06,
              child: const Spark(color: InkTone.lime, size: 21),
            ),
            Positioned(
              bottom: base * .46,
              right: width * .1,
              child: const Spark(size: 27),
            ),
            Positioned(
              bottom: -base * .07,
              left: width * .5 - base * .68,
              child: Mascot(Game.duel, size: base * .63, tilt: -.15),
            ),
            Positioned(
              bottom: -base * .045,
              left: width * .5 + base * .105,
              child: Mascot(Game.echo, size: base * .59, tilt: .14),
            ),
            Positioned(
              bottom: -base * .065,
              left: width * .5 - base * .36,
              child: Mascot(
                Game.bingo,
                size: base * .76,
                tilt: -.045,
                float: true,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              child: Container(
                height: 30,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NameFields extends StatelessWidget {
  const NameFields({super.key, required this.first, required this.last});
  final TextEditingController first, last;
  @override
  Widget build(BuildContext c) {
    Widget input(TextEditingController controller, bool given) => TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      autofillHints: [
        given ? AutofillHints.givenName : AutofillHints.familyName,
      ],
      maxLength: 35,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: given
            ? c.t('First name', 'Prénom')
            : c.t('Last name', 'Nom'),
        counterText: '',
      ),
      validator: (v) =>
          RegExp(r'\p{L}', unicode: true).hasMatch(v?.trim() ?? '')
          ? null
          : c.t('Enter a name', 'Nom requis'),
    );
    if (MediaQuery.textScalerOf(c).scale(14) > 18 ||
        MediaQuery.sizeOf(c).width < 340) {
      return Column(children: [input(first, true), gap12, input(last, false)]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: input(first, true)),
        gap12,
        Expanded(child: input(last, false)),
      ],
    );
  }
}

Future<void> openPrivacy(BuildContext c) async {
  final link = CloudArcade.privacy(french: c.fr);
  try {
    if (await launchUrl(link, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Keep the link available on devices with no default browser.
  }
  if (c.mounted) {
    await sheet<void>(c, SelectableText(link.toString(), style: body(16)));
  }
}

void privacySheet(BuildContext c) {
  sheet<void>(
    c,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(c.t('Your privacy', 'Confidentialité'), style: headline(27)),
        gap16,
        for (final (title, description) in [
          (
            c.t('Camera', 'Caméra'),
            c.t(
              'Only photos you take in a game go to the SnapJolt server. It classifies them in memory and keeps no photos. Avoid people and private information.',
              'Seules tes photos de jeu sont envoyées au serveur SnapJolt. Il les analyse en mémoire sans les conserver. Évite les visages et les données privées.',
            ),
          ),
          (
            c.t('Your profile', 'Ton profil'),
            c.t(
              'Firebase stores your name, email, scores, saved game and history. Other players see your arcade nickname, avatar, points and game count.',
              'Firebase conserve ton nom, ton e-mail, tes scores, ta partie en cours et ton historique. Les joueurs voient ton pseudo, ton avatar, tes points et le nombre de parties.',
            ),
          ),
          (
            c.t('Technical data', 'Données techniques'),
            c.t(
              'MediaPipe may send usage and performance metrics to Google from our server. These metrics do not contain your photos.',
              'MediaPipe peut transmettre à Google des mesures d’utilisation et de performance du serveur. Elles ne contiennent pas tes photos.',
            ),
          ),
          (
            c.t('You decide', 'À toi de choisir'),
            c.t(
              'Reminders are optional. Delete your account and your game data from Profile → Settings. SnapJolt contains no ads.',
              'Les rappels sont facultatifs. Supprime ton compte et tes parties dans Profil → Réglages. SnapJolt ne contient pas de publicité.',
            ),
          ),
        ]) ...[
          Text(title, style: headline(18)),
          gap6,
          Text(
            description,
            style: body(14, color: InkTone.slate, height: 1.55),
          ),
          gap20,
        ],
        TextButton.icon(
          onPressed: () => openPrivacy(c),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(
            c.t('Full privacy policy', 'Politique de confidentialité'),
          ),
        ),
        gap8,
        ActionButton(
          c.t('Got it', 'Compris'),
          icon: Icons.check_rounded,
          onPressed: () => Navigator.pop(c),
        ),
      ],
    ),
  );
}

void labInfo(BuildContext c) {
  sheet<void>(
    c,
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(c.t('SnapJolt Lab', 'SnapJolt Lab'), style: headline(27)),
        gap12,
        Text(
          c.t(
            'This build uses a local test server. Use a test email and a unique test password.',
            'Cette version utilise un serveur local. Utilise une adresse et un mot de passe de test.',
          ),
          style: body(15),
        ),
        gap12,
        Notice(
          c.t(
            'On Android, connect by USB with debugging enabled and run Play-USB.cmd on the PC. Keep its window open while you play.',
            'Sur Android, active le débogage USB, branche le téléphone et lance Play-USB.cmd sur le PC. Laisse la fenêtre ouverte.',
          ),
        ),
      ],
    ),
  );
}

class ConnectionError extends StatelessWidget {
  const ConnectionError({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Brand(),
                gap32,
                const Mascot(Game.bingo, size: 160),
                gap16,
                Text(
                  context.t('Let’s reconnect', 'Reconnexion'),
                  style: headline(28),
                ),
                gap12,
                Text(
                  context.failure(s.error),
                  textAlign: TextAlign.center,
                  style: body(15, color: InkTone.soft),
                ),
                gap24,
                ActionButton(
                  context.t('Try again', 'Réessayer'),
                  onPressed: s.restore,
                  icon: Icons.refresh_rounded,
                ),
                if (s.error is ArcadeError &&
                    (s.error as ArcadeError).code == 'deleting')
                  TextButton(
                    onPressed: () => confirmDeletion(context),
                    child: Text(
                      context.t('Finish deletion', 'Terminer la suppression'),
                    ),
                  ),
                TextButton(
                  onPressed: () => s.exit(),
                  child: Text(context.t('Sign out', 'Se déconnecter')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> confirmDeletion(BuildContext c) =>
    sheet<void>(c, const _EraseAccount(), dismissible: false);

class _EraseAccount extends StatefulWidget {
  const _EraseAccount();

  @override
  State<_EraseAccount> createState() => _EraseAccountState();
}

class _EraseAccountState extends State<_EraseAccount> {
  final pass = TextEditingController();
  bool busy = false;
  Object? failure;

  @override
  void dispose() {
    pass.dispose();
    super.dispose();
  }

  Future<void> erase() async {
    if (busy || pass.text.isEmpty) return;
    final session = context.read;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await session.exit(deleteWithPassword: pass.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        failure = e;
      });
    }
  }

  @override
  Widget build(BuildContext c) => PopScope(
    canPop: !busy,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          c.t('Delete account?', 'Supprimer le compte ?'),
          style: headline(26),
        ),
        gap12,
        Text(
          c.t(
            'Your account, score, badges and game history will be permanently deleted. Enter your password to confirm.',
            'Ton compte, tes points, tes badges et ton historique seront supprimés définitivement. Saisis ton mot de passe pour confirmer.',
          ),
          style: body(14),
        ),
        gap16,
        TextField(
          key: const Key('erase.password'),
          controller: pass,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          enabled: !busy,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: c.t('Current password', 'Mot de passe actuel'),
          ),
        ),
        gap12,
        if (failure != null) ...[Notice(c.failure(failure), bad: true), gap12],
        ActionButton(
          c.t('Delete permanently', 'Supprimer définitivement'),
          key: const Key('erase.confirm'),
          busy: busy,
          icon: Icons.delete_forever_outlined,
          color: InkTone.bad,
          onPressed: pass.text.isEmpty ? null : erase,
        ),
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(c),
          child: Text(c.t('Cancel', 'Annuler')),
        ),
      ],
    ),
  );
}
