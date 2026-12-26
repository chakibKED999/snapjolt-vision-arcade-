import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/browser_stub.dart'
    if (dart.library.js_interop) 'core/browser.dart';
import 'core/network.dart';
import 'core/preferences.dart';
import 'core/session.dart';
import 'ui/auth.dart';
import 'ui/design.dart';
import 'ui/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  LicenseRegistry.addLicense(() async* {
    for (final name in ['BricolageGrotesque', 'PlusJakartaSans']) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/fonts/$name-OFL.txt'));
    }
    yield LicenseEntryWithLineBreaks([
      'Google Noto Emoji graphics',
    ], await rootBundle.loadString('assets/glyphs/LICENSE.txt'));
  });
  runApp(const Bootstrap());
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  Session? session;
  bool failed = false;
  final fr = ui.PlatformDispatcher.instance.locale.languageCode == 'fr';

  @override
  void initState() {
    super.initState();
    unawaited(start());
  }

  Future<void> start() async {
    setState(() => failed = false);
    try {
      final prefs = Preferences(french: fr);
      await prefs.load();
      final api = await CloudArcade.connect();
      if (!mounted) return;
      final ready = Session(api, prefs);
      setState(() => session = ready);
      await ready.restore();
    } catch (error) {
      if (kDebugMode) debugPrint('Startup failure: ${error.runtimeType}');
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (session != null) return SnapJolt(session: session!);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: joltTheme(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Brand(),
                gap24,
                if (!failed)
                  const Loading()
                else ...[
                  Text(
                    fr
                        ? 'Impossible de démarrer SnapJolt.'
                        : 'SnapJolt couldn’t start.',
                    style: body(16),
                  ),
                  gap16,
                  ActionButton(
                    fr ? 'Réessayer' : 'Try again',
                    onPressed: start,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SnapJolt extends StatefulWidget {
  const SnapJolt({super.key, required this.session});
  final Session session;
  @override
  State<SnapJolt> createState() => _SnapJoltState();
}

class _SnapJoltState extends State<SnapJolt> with WidgetsBindingObserver {
  final _theme = joltTheme();
  void _syncBrowser() {
    syncBrowser(
      french: widget.session.prefs.french,
      lab: widget.session.api.local,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session.prefs.addListener(_syncBrowser);
    _syncBrowser();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.session.prefs.removeListener(_syncBrowser);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) widget.session.prefs.quiet();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return ArcadeScope(
      session: s,
      child: ListenableBuilder(
        listenable: s.prefs,
        builder: (_, _) => MaterialApp(
          title: 'SnapJolt',
          theme: _theme,
          debugShowCheckedModeBanner: false,
          locale: Locale(s.prefs.french ? 'fr' : 'en'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('en'), Locale('fr')],
          builder: (context, child) {
            final info = MediaQuery.of(context);
            final width = info.size.width.clamp(0.0, 600.0);
            // The Firebase JS emulator owns a fixed DOM notice. Keep navigation,
            // buttons and dialogs inside the remaining viewport.
            final footer = kIsWeb && s.api.local ? 36.0 : 0.0;
            final content = MediaQuery(
              data: info.copyWith(
                size: Size(
                  width,
                  (info.size.height - footer).clamp(0.0, double.infinity),
                ),
                disableAnimations:
                    s.prefs.reduceMotion || info.disableAnimations,
              ),
              child: child!,
            );
            return Padding(
              padding: EdgeInsets.only(bottom: footer),
              child: width == info.size.width
                  ? content
                  : ColoredBox(
                      color: const Color(0xFFE6E3F3),
                      child: Center(
                        child: SizedBox(width: width, child: content),
                      ),
                    ),
            );
          },
          home: const Entry(),
        ),
      ),
    );
  }
}

class Entry extends StatelessWidget {
  const Entry({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return switch (s.stage) {
      Stage.restoring => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Brand(), gap28, Loading()],
          ),
        ),
      ),
      Stage.signedOut => const AuthPage(),
      Stage.incomplete => const AuthPage(complete: true),
      Stage.failed => const ConnectionError(),
      Stage.ready => const ArcadeHome(),
    };
  }
}
