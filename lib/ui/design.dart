import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/domain.dart';
import '../core/session.dart';

abstract final class InkTone {
  static const ink = Color(0xFF19172D);
  static const soft = Color(0xFF67657B);
  static const slate = Color(0xFF45415C);
  static const bg = Color(0xFFF7F7FC);
  static const stroke = Color(0xFFE8E7F2);
  static const purple = Color(0xFF5A3EF4);
  static const grape = Color(0xFF4931CC);
  static const lavender = Color(0xFFECE8FF);
  static const lime = Color(0xFFDAFF65);
  static const honey = Color(0xFFFFDE76);
  static const good = Color(0xFF067451);
  static const mint = Color(0xFFCDF8E5);
  static const bad = Color(0xFFB43148);
  static const rose = Color(0xFFFFE4E7);
}

extension GameColors on Game {
  Color get tint => switch (this) {
    Game.duel => const Color(0xFFFFE291),
    Game.echo => const Color(0xFFDCD4FF),
    Game.bingo => const Color(0xFFA4EEE3),
  };
  Color get endTint => switch (this) {
    Game.duel => const Color(0xFFFFC75F),
    Game.echo => const Color(0xFFB6A3FF),
    Game.bingo => const Color(0xFF5DD9D9),
  };
}

TextStyle headline(
  double size, {
  Color color = InkTone.ink,
  double height = 1.09,
  double weight = 800,
}) => TextStyle(
  fontFamily: 'Bricolage',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: FontWeight.w800,
  letterSpacing: -size * .036,
  fontVariations: [
    FontVariation('wght', weight),
    FontVariation('opsz', size.clamp(12, 72).toDouble()),
  ],
);

TextStyle body(
  double size, {
  Color color = InkTone.ink,
  double weight = 600,
  double height = 1.4,
  double spacing = -.18,
}) => TextStyle(
  fontFamily: 'Jakarta',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: weight >= 700 ? FontWeight.w700 : FontWeight.w500,
  fontVariations: [FontVariation('wght', weight)],
  letterSpacing: spacing,
);

ThemeData joltTheme() {
  const color = InkTone.purple;
  final scheme = ColorScheme.fromSeed(seedColor: color).copyWith(
    primary: color,
    surface: Colors.white,
    onSurface: InkTone.ink,
    error: InkTone.bad,
  );
  final theme = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Jakarta',
    useMaterial3: true,
  );
  final shape = RoundedRectangleBorder(borderRadius: rounded(18));
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: rounded(16),
        borderSide: BorderSide(color: color, width: width),
      );
  return theme.copyWith(
    textTheme: theme.textTheme.copyWith(
      bodyMedium: body(14),
      bodyLarge: body(15),
      titleMedium: headline(19),
      titleLarge: headline(22),
      headlineSmall: headline(26),
    ),
    scaffoldBackgroundColor: InkTone.bg,
    appBarTheme: AppBarTheme(
      backgroundColor: InkTone.bg,
      foregroundColor: InkTone.ink,
      titleTextStyle: headline(23),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    dividerColor: InkTone.stroke,
    splashFactory: InkRipple.splashFactory,
    iconTheme: const IconThemeData(color: InkTone.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        textStyle: body(15, weight: 800),
        shape: shape,
        foregroundColor: Colors.white,
        backgroundColor: color,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: body(14, weight: 800),
        foregroundColor: InkTone.grape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: InkTone.bg,
      isDense: true,
      hintStyle: body(14, color: InkTone.soft, weight: 500),
      prefixIconColor: InkTone.soft,
      suffixIconColor: InkTone.soft,
      labelStyle: body(14, color: InkTone.soft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
      enabledBorder: border(InkTone.stroke),
      border: border(InkTone.stroke),
      focusedBorder: border(color, 1.8),
      errorBorder: border(InkTone.bad),
      focusedErrorBorder: border(InkTone.bad, 1.5),
      errorMaxLines: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: InkTone.ink,
      contentTextStyle: body(14, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.white,
      showDragHandle: false,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
    ),
  );
}

BorderRadius rounded(double radius) => BorderRadius.circular(radius);
const side = EdgeInsets.symmetric(horizontal: 20);
const gap4 = SizedBox(height: 4, width: 4),
    gap6 = SizedBox(height: 6, width: 6),
    gap8 = SizedBox(height: 8, width: 8),
    gap10 = SizedBox(height: 10, width: 10),
    gap12 = SizedBox(height: 12, width: 12),
    gap16 = SizedBox(height: 16, width: 16),
    gap20 = SizedBox(height: 20, width: 20),
    gap24 = SizedBox(height: 24, width: 24),
    gap28 = SizedBox(height: 28, width: 28),
    gap32 = SizedBox(height: 32, width: 32);

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<T?> openScreen<T>(BuildContext context, Widget child) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => child));

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 36, this.inverted = false});
  final double size;
  final bool inverted;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: inverted ? Colors.white : InkTone.purple,
      borderRadius: rounded(size * .3),
    ),
    alignment: Alignment.center,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.crop_free_rounded,
          size: size * .84,
          color: inverted ? InkTone.purple : Colors.white,
        ),
        Icon(
          Icons.bolt_rounded,
          size: size * .65,
          color: inverted ? InkTone.purple : InkTone.lime,
        ),
      ],
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.inverted = false});
  final bool inverted;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'SnapJolt',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mark(inverted: inverted),
          gap8,
          Text.rich(
            TextSpan(
              text: 'Snap',
              children: [
                TextSpan(
                  text: 'Jolt',
                  style: TextStyle(
                    color: inverted ? InkTone.lime : InkTone.purple,
                  ),
                ),
              ],
            ),
            style: headline(28, color: inverted ? Colors.white : InkTone.ink),
          ),
        ],
      ),
    ),
  );
}

class Glyph extends StatelessWidget {
  const Glyph(this.name, {super.key, this.size = 34});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (const {'bottle', 'fork', 'remote'}.contains(name)) {
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _ObjectIcon(name)),
      );
    }
    final path = name == 'cell phone' ? 'phone' : name;
    return Image.asset(
      'assets/glyphs/$path.png',
      width: size,
      height: size,
      excludeFromSemantics: true,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}

// Match the target precisely where generic emoji depict a different item.
class _ObjectIcon extends CustomPainter {
  const _ObjectIcon(this.object);
  final String object;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    final p = Paint()..isAntiAlias = true;
    void box(double x, double y, double w, double h, double r, int color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        p..color = Color(color),
      );
    }

    if (object == 'bottle') {
      canvas.drawPath(
        Path()
          ..moveTo(25, 8)
          ..lineTo(39, 8)
          ..lineTo(39, 14)
          ..cubicTo(39, 19, 47, 20, 47, 26)
          ..lineTo(47, 55)
          ..quadraticBezierTo(47, 61, 41, 61)
          ..lineTo(23, 61)
          ..quadraticBezierTo(17, 61, 17, 55)
          ..lineTo(17, 26)
          ..cubicTo(17, 20, 25, 19, 25, 14)
          ..close(),
        p..color = const Color(0xFF7BCCFF),
      );
      box(23, 3, 18, 8, 2, 0xFF246ABC);
      box(17, 29, 30, 20, 2, 0xFF328DE1);
      box(20, 24, 4, 31, 2, 0x77FFFFFF);
      box(26, 36, 14, 5, 2.5, 0xFFE4F7F9);
    } else if (object == 'remote') {
      canvas.translate(32, 32);
      canvas.rotate(.24);
      canvas.translate(-32, -32);
      box(19, 2, 26, 60, 5, 0xFF29283B);
      box(20, 2, 23, 56, 5, 0xFF535267);
      box(23, 6, 7, 6, 3, 0xFFFF6263);
      box(34, 6, 6, 6, 3, 0xFFCBC8D5);
      for (final x in [23.0, 30.0, 37.0]) {
        for (final y in [17.0, 23.0, 29.0]) {
          box(x, y, 4.5, 3.5, 1.2, 0xFFE4E3F7);
        }
      }
      box(23, 37, 18, 18, 10, 0xFF28283D);
      box(28, 42, 8, 8, 5, 0xFFCCD0E1);
    } else {
      canvas.translate(32, 32);
      canvas.rotate(.55);
      canvas.translate(-32, -32);
      box(28, 22, 8, 40, 4, 0xFF8798AD);
      box(29, 26, 4, 33, 2, 0xFFD7DFE6);
      box(20, 15, 24, 12, 6, 0xFF9BAABB);
      for (int i = 0; i < 4; i++) {
        box(20 + 6.5 * i, 1, 4.5, 21, 2.2, 0xFF9BAABB);
        box(20 + 6.5 * i, 1, 2, 18, 1, 0xFFE2E7EE);
      }
    }
  }

  @override
  bool shouldRepaint(_ObjectIcon oldDelegate) => oldDelegate.object != object;
}

class Mascot extends StatelessWidget {
  const Mascot(
    this.game, {
    super.key,
    this.size,
    this.float = false,
    this.tilt = 0,
  });
  final Game game;
  final double? size;
  final bool float;
  final double tilt;
  @override
  Widget build(BuildContext context) {
    final image = Transform.rotate(
      angle: tilt,
      child: Image.asset(
        'assets/mascots/${game.name}.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        cacheWidth: size == null ? 640 : (size! * 2.3).clamp(120, 800).round(),
      ),
    );
    return float && !context.still ? _Bob(child: image) : image;
  }
}

class _Bob extends StatefulWidget {
  const _Bob({required this.child});
  final Widget child;
  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  )..repeat(reverse: true);
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    child: RepaintBoundary(child: widget.child),
    builder: (_, child) {
      final t = Curves.easeInOut.transform(_animation.value) - .5;
      return Transform.translate(
        offset: Offset(0, t * 8),
        child: Transform.rotate(angle: t * .055, child: child),
      );
    },
  );
  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }
}

class Avatar extends StatelessWidget {
  const Avatar(
    this.game, {
    super.key,
    this.size = 46,
    this.ring = Colors.white,
  });
  final Game game;
  final double size;
  final Color ring;
  @override
  Widget build(BuildContext context) => Container(
    height: size,
    width: size,
    padding: EdgeInsets.all(size * .05),
    decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
    child: ClipOval(
      child: ColoredBox(
        color: game.tint,
        child: Transform.translate(
          offset: Offset(0, size * .1),
          child: Transform.scale(scale: 1.06, child: Mascot(game, size: size)),
        ),
      ),
    ),
  );
}

class Rays extends CustomPainter {
  const Rays({this.center = const Alignment(.55, 0), this.strength = .14});
  final Alignment center;
  final double strength;
  @override
  void paint(Canvas canvas, Size size) {
    final point = center.alongSize(size);
    final paint = Paint()..color = Colors.white.withValues(alpha: strength);
    final reach = size.longestSide * 1.8;
    for (int i = 0; i < 17; i++) {
      final a = i * 2 * math.pi / 17;
      final a1 = point + Offset.fromDirection(a, reach);
      final b1 = point + Offset.fromDirection(a + .14, reach);
      canvas.drawPath(
        Path()
          ..moveTo(point.dx, point.dy)
          ..lineTo(a1.dx, a1.dy)
          ..lineTo(b1.dx, b1.dy)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(Rays oldDelegate) =>
      oldDelegate.center != center || oldDelegate.strength != strength;
}

class Spark extends StatelessWidget {
  const Spark({super.key, this.color = Colors.white, this.size = 24});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.auto_awesome_rounded, size: size, color: color);
}

class ArtBox extends StatelessWidget {
  const ArtBox(
    this.game, {
    super.key,
    required this.child,
    this.radius = 26,
    this.purple = false,
    this.center = const Alignment(.61, 0),
  });
  final Game game;
  final Widget child;
  final double radius;
  final bool purple;
  final Alignment center;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: rounded(radius),
    clipBehavior: radius == 0 ? Clip.hardEdge : Clip.antiAlias,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: purple
              ? const [Color(0xFF5033DE), Color(0xFF7753FF)]
              : [game.tint, game.endTint],
        ),
      ),
      child: CustomPaint(
        painter: Rays(center: center, strength: purple ? .072 : .17),
        child: child,
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.radius = 22,
    this.border = InkTone.stroke,
    this.onTap,
  });
  final Color color, border;
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: rounded(radius),
      side: BorderSide(color: border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class ActionButton extends StatelessWidget {
  const ActionButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    this.busy = false,
    this.color = InkTone.purple,
    this.foreground = Colors.white,
    this.compact = false,
  });
  final String text;
  final VoidCallback? onPressed;
  final bool busy, compact;
  final IconData? icon;
  final Color color, foreground;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: compact ? null : double.infinity,
    child: FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: foreground,
        minimumSize: Size(48, compact ? 44 : 56),
        disabledBackgroundColor: color.withValues(alpha: .35),
        disabledForegroundColor: foreground,
        shape: RoundedRectangleBorder(borderRadius: rounded(compact ? 15 : 18)),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 20,
          vertical: 11,
        ),
      ),
      child: busy
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                color: foreground,
                strokeWidth: 2.5,
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: body(
                      compact ? 14 : 16,
                      weight: 800,
                      color: foreground,
                    ),
                  ),
                ),
                if (icon != null) ...[
                  gap8,
                  Icon(icon, size: compact ? 19 : 21, color: foreground),
                ],
              ],
            ),
    ),
  );
}

class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.background = InkTone.lavender,
    this.color = InkTone.grape,
    this.icon,
  });
  final String text;
  final Color background, color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: background, borderRadius: rounded(50)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 15, color: color), gap4],
          Flexible(
            child: Text(
              text,
              style: body(
                11,
                color: color,
                weight: 800,
                spacing: .1,
                height: 1.12,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.link, this.action});
  final String title;
  final String? link;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: headline(22))),
      if (link != null) TextButton(onPressed: action, child: Text(link!)),
    ],
  );
}

class RoundButton extends StatelessWidget {
  const RoundButton(
    this.icon, {
    super.key,
    required this.label,
    required this.tap,
    this.color = Colors.white,
    this.ink = InkTone.ink,
  });
  final IconData icon;
  final String label;
  final VoidCallback? tap;
  final Color color, ink;
  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: label,
    style: IconButton.styleFrom(
      backgroundColor: color,
      foregroundColor: ink,
      fixedSize: const Size.square(46),
      disabledBackgroundColor: color.withValues(alpha: .5),
    ),
    icon: Icon(icon, size: 23),
    onPressed: tap,
  );
}

class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.bad = false, this.icon});
  final String text;
  final bool bad;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final color = bad ? InkTone.bad : InkTone.slate;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bad ? InkTone.rose : InkTone.lavender,
          borderRadius: rounded(17),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon ??
                  (bad
                      ? Icons.error_outline_rounded
                      : Icons.info_outline_rounded),
              size: 20,
              color: color,
            ),
            gap10,
            Expanded(
              child: Text(text, style: body(13, color: color, height: 1.48)),
            ),
          ],
        ),
      ),
    );
  }
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(
    child: SizedBox.square(
      dimension: 30,
      child: CircularProgressIndicator(strokeWidth: 3, color: InkTone.purple),
    ),
  );
}

Future<T?> sheet<T>(BuildContext c, Widget child, {bool dismissible = true}) =>
    showModalBottomSheet<T>(
      context: c,
      isDismissible: dismissible,
      enableDrag: dismissible,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dismissible)
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: InkTone.stroke,
                        borderRadius: rounded(10),
                      ),
                    ),
                  ),
                gap20,
                child,
              ],
            ),
          ),
        ),
      ),
    );
