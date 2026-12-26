import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/domain.dart';
import '../core/session.dart';
import 'auth.dart';
import 'design.dart';
import 'records.dart';
import 'words.dart';

class PlayerPage extends StatelessWidget {
  const PlayerPage({super.key});

  @override
  Widget build(BuildContext c) {
    final p = c.session.player!;
    return ListView(
      key: const PageStorageKey('player'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(c.t('Profile', 'Profil'), style: headline(34)),
            ),
            RoundButton(
              Icons.settings_outlined,
              label: c.t('Settings', 'Réglages'),
              tap: () => openScreen(c, const SettingsPage()),
            ),
          ],
        ),
        gap16,
        Panel(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Row(
                children: [
                  Avatar(p.avatar, size: 80, ring: p.avatar.tint),
                  gap12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.fullName, style: headline(23)),
                        gap4,
                        Text(
                          p.nickname,
                          style: body(13, weight: 750, color: InkTone.grape),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: c.t('Edit profile', 'Modifier le profil'),
                    onPressed: () => sheet<void>(c, const EditPlayer()),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
              gap16,
              const Divider(height: 1, color: InkTone.stroke),
              gap16,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Metric(c.t('Games', 'Parties'), c.number(p.played)),
                  _Metric(c.t('Clears', 'Victoires'), c.number(p.clears)),
                  _Metric(
                    c.t('Day streak', 'Jours de suite'),
                    c.number(p.streak),
                  ),
                ],
              ),
            ],
          ),
        ),
        gap20,
        Section(c.t('Personal bests', 'Records personnels')),
        gap10,
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 15),
          child: Column(
            children: [
              for (final g in Game.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Avatar(g, size: 40, ring: g.tint),
                      gap12,
                      Expanded(
                        child: Text(g.title, style: body(15, weight: 800)),
                      ),
                      Text(
                        p.best.containsKey(g.name)
                            ? '${c.number(p.best[g.name]!)} pts'
                            : '—',
                        style: headline(18),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 8, color: InkTone.stroke),
              _MenuItem(
                icon: Icons.history_rounded,
                label: c.t('Game history', 'Historique'),
                onTap: () => openScreen(c, const HistoryPage()),
              ),
            ],
          ),
        ),
        gap20,
        Row(
          children: [
            Expanded(
              child: Text(
                c.t('Badge collection', 'Mes badges'),
                style: headline(22),
              ),
            ),
            Pill('${p.badges.length} / ${badges.length}'),
          ],
        ),
        gap12,
        LayoutBuilder(
          builder: (ctx, box) {
            final n =
                box.maxWidth < 305 || MediaQuery.textScalerOf(c).scale(13) > 16
                ? 2
                : 4;
            return Wrap(
              runSpacing: 14,
              spacing: 8,
              children: [
                for (final id in badges.keys)
                  SizedBox(
                    width: (box.maxWidth - (n - 1) * 8) / n,
                    child: _Badge(id, p.badges.contains(id)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.name, this.value);
  final String name, value;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(value, style: headline(25)),
        gap4,
        Text(
          name,
          textAlign: TextAlign.center,
          style: body(12, color: InkTone.soft),
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.id, this.got);
  final String id;
  final bool got;
  @override
  Widget build(BuildContext c) {
    final data = badges[id]!;
    final name = c.t(data.$2, data.$3);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => sheet<void>(
          c,
          Column(
            children: [
              Glyph(data.$1, size: 90),
              gap12,
              Text(name, style: headline(27)),
              gap10,
              Text(c.t(data.$4, data.$5), style: body(15)),
              gap16,
              Pill(
                got ? c.t('Unlocked', 'Débloqué') : c.t('Locked', 'Verrouillé'),
                icon: got ? Icons.verified_rounded : Icons.lock_outline_rounded,
                background: got ? InkTone.mint : InkTone.bg,
                color: got ? InkTone.good : InkTone.soft,
              ),
            ],
          ),
        ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1.1,
              child: Container(
                decoration: BoxDecoration(
                  color: got
                      ? const Color(0xFFFFF1C2)
                      : const Color(0xFFECECF5),
                  borderRadius: rounded(22),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: got ? 1 : .36,
                      child: Glyph(data.$1, size: 44),
                    ),
                    if (!got)
                      const Positioned(
                        bottom: 6,
                        right: 7,
                        child: Icon(
                          Icons.lock_rounded,
                          size: 15,
                          color: InkTone.soft,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            gap6,
            Text(
              name,
              textAlign: TextAlign.center,
              style: body(
                11.5,
                weight: 750,
                color: got ? InkTone.ink : InkTone.soft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EditPlayer extends StatefulWidget {
  const EditPlayer({super.key});
  @override
  State<EditPlayer> createState() => _EditPlayerState();
}

class _EditPlayerState extends State<EditPlayer> {
  late final player = context.read.player!;
  late final first = TextEditingController(text: player.first);
  late final last = TextEditingController(text: player.last);
  late Game avatar = player.avatar;
  final key = GlobalKey<FormState>();
  bool saving = false;
  Object? error;
  @override
  void dispose() {
    first.dispose();
    last.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!key.currentState!.validate() || saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read.save(first.text, last.text, avatar);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e;
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext c) => Form(
    key: key,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(c.t('Edit profile', 'Modifier le profil'), style: headline(26)),
        gap20,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final game in Game.values)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Semantics(
                    label: game.heroName,
                    button: true,
                    selected: avatar == game,
                    child: GestureDetector(
                      onTap: () => setState(() => avatar = game),
                      child: Avatar(
                        game,
                        size: 78,
                        ring: avatar == game ? InkTone.purple : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        gap20,
        NameFields(first: first, last: last),
        gap12,
        Notice(
          c.t(
            'Other players see ${player.nickname} and your avatar.',
            'Les autres joueurs voient ${player.nickname} et ton avatar.',
          ),
        ),
        if (error != null) ...[gap8, Notice(c.failure(error), bad: true)],
        gap20,
        ActionButton(
          c.t('Save changes', 'Enregistrer'),
          busy: saving,
          onPressed: save,
          icon: Icons.check_rounded,
        ),
      ],
    ),
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool busy = false;
  Future<void> logout() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await context.read.exit();
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, context.failure(e));
      }
    }
  }

  Future<void> reminders(bool enabled) async {
    final prefs = context.read.prefs;
    final c = context;
    final ok = await prefs.alerts(enabled);
    if (ok || !c.mounted) return;
    await sheet<void>(
      c,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            c.t('Allow notifications', 'Autoriser les notifications'),
            style: headline(25),
          ),
          gap12,
          Text(
            c.t(
              'Enable notifications for SnapJolt in your phone settings, then turn on reminders here.',
              'Autorise les notifications pour SnapJolt dans les réglages du téléphone, puis active les rappels ici.',
            ),
            style: body(15),
          ),
          gap20,
          ActionButton(
            c.t('Phone settings', 'Réglages du téléphone'),
            onPressed: () {
              Navigator.pop(c);
              openAppSettings();
            },
            icon: Icons.open_in_new_rounded,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final s = c.session, prefs = s.prefs, player = s.player;
    if (player == null) return const Scaffold(body: Loading());
    return Scaffold(
      appBar: AppBar(title: Text(c.t('Settings', 'Réglages'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
          children: [
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  _MenuItem(
                    icon: Icons.language_rounded,
                    label: c.t('Language', 'Langue'),
                    caption: c.t('English • Français', 'Français • English'),
                    onTap: prefs.toggleLanguage,
                  ),
                  _Toggle(
                    icon: Icons.volume_up_outlined,
                    text: c.t('Game sounds', 'Sons du jeu'),
                    value: prefs.sound,
                    changed: (value) {
                      prefs.setSound(value);
                      if (value) prefs.play(Cue.win);
                    },
                  ),
                  if (prefs.android)
                    _Toggle(
                      icon: Icons.vibration_rounded,
                      text: c.t('Haptics', 'Vibrations'),
                      value: prefs.vibration,
                      changed: prefs.setVibration,
                    ),
                  _Toggle(
                    icon: Icons.motion_photos_off_outlined,
                    text: c.t('Reduce motion', 'Réduire les animations'),
                    value: prefs.reduceMotion,
                    changed: prefs.setMotion,
                  ),
                  _Toggle(
                    icon: Icons.timer_3_rounded,
                    text: c.t('3-second shutter', 'Retardateur 3 s'),
                    value: prefs.timer,
                    changed: prefs.setTimer,
                  ),
                  if (prefs.android)
                    _Toggle(
                      icon: Icons.notifications_outlined,
                      text: c.t('Notifications', 'Notifications'),
                      caption: c.t(
                        'One daily reminder and new badge alerts.',
                        'Un rappel quotidien et les nouveaux badges.',
                      ),
                      value: prefs.reminders,
                      changed: reminders,
                    ),
                ],
              ),
            ),
            gap20,
            Section(c.t('Account', 'Compte')),
            gap10,
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  _MenuItem(
                    icon: Icons.manage_accounts_outlined,
                    label: c.t('Edit profile', 'Modifier le profil'),
                    caption: player.email,
                    onTap: () => sheet<void>(c, const EditPlayer()),
                  ),
                  _MenuItem(
                    icon: Icons.lock_reset_rounded,
                    label: c.t(
                      'Reset password',
                      'Réinitialiser le mot de passe',
                    ),
                    onTap: () async {
                      try {
                        await s.api.requestReset(player.email);
                        if (c.mounted) {
                          toast(
                            c,
                            s.api.local
                                ? c.t(
                                    'Reset link in .local/firebase.log',
                                    'Lien dans .local/firebase.log',
                                  )
                                : c.t(
                                    'Check your email for a reset link.',
                                    'Consulte tes e-mails.',
                                  ),
                          );
                        }
                      } catch (e) {
                        if (c.mounted) toast(c, c.failure(e));
                      }
                    },
                  ),
                  _MenuItem(
                    icon: Icons.privacy_tip_outlined,
                    label: c.t('Privacy', 'Confidentialité'),
                    onTap: () => privacySheet(c),
                  ),
                  _MenuItem(
                    icon: Icons.logout_rounded,
                    label: c.t('Sign out', 'Se déconnecter'),
                    onTap: logout,
                  ),
                  _MenuItem(
                    icon: Icons.delete_outline_rounded,
                    label: c.t('Delete account', 'Supprimer le compte'),
                    color: InkTone.bad,
                    onTap: () => confirmDeletion(c),
                  ),
                ],
              ),
            ),
            gap20,
            if (s.api.local)
              TextButton(
                onPressed: () => labInfo(c),
                child: Text(c.t('About Lab mode', 'À propos du mode Lab')),
              ),
            TextButton(
              onPressed: () => showLicensePage(
                context: c,
                applicationName: 'SnapJolt',
                applicationVersion: '1.0.0',
                applicationIcon: const Mark(size: 54),
              ),
              child: Text(c.t('Open-source licenses', 'Licences open source')),
            ),
            Center(
              child: Text(
                'SnapJolt 1.0.0',
                style: body(12, color: InkTone.soft),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.caption,
    this.color = InkTone.ink,
  });
  final IconData icon;
  final String label;
  final String? caption;
  final VoidCallback onTap;
  final Color color;
  @override
  Widget build(BuildContext c) => ListTile(
    contentPadding: EdgeInsets.zero,
    onTap: onTap,
    minLeadingWidth: 22,
    horizontalTitleGap: 12,
    leading: Icon(icon, color: color),
    trailing: Icon(Icons.chevron_right_rounded, color: color),
    title: Text(label, style: body(14, weight: 750, color: color)),
    subtitle: caption == null
        ? null
        : Text(caption!, style: body(12, color: InkTone.soft)),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.text,
    required this.value,
    required this.changed,
    this.caption,
  });
  final IconData icon;
  final String text;
  final String? caption;
  final bool value;
  final ValueChanged<bool> changed;
  @override
  Widget build(BuildContext c) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(icon),
    title: Text(text, style: body(14, weight: 750)),
    value: value,
    onChanged: changed,
    subtitle: caption == null
        ? null
        : Text(caption!, style: body(12, color: InkTone.soft)),
  );
}
