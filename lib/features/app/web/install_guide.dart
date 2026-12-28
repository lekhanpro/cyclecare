import 'package:flutter/material.dart';

import '../../../core/platform/web_frame.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// Where a person finds "Add to Home Screen" on an iPhone or iPad. The words
/// are those of the browsers, December 2026.
enum InstallBrowser {
  /// iOS 27: the Page Menu button, three lines, left in the address bar.
  safari,

  /// iOS 26: the More button, three dots.
  safariMore,

  /// Older, or with the tabs at the bottom or top: a Share button of its own.
  safariShare,

  /// Chrome has Share in the address bar.
  chrome,

  /// Firefox, Edge and others have Share in their menu.
  other,

  /// A page opened inside another app, which cannot add anything.
  insideApp;

  static InstallBrowser read(String userAgent) {
    final agent = userAgent;
    if (agent.contains('CriOS/')) return chrome;
    if (RegExp('FxiOS/|EdgiOS/|OPiOS/|OPT/|DuckDuckGo/|Brave/')
        .hasMatch(agent)) {
      return other;
    }
    final safari = RegExp(r'Version/(\d+)').firstMatch(agent);
    if (safari == null || !agent.contains('Safari/')) return insideApp;
    final version = int.parse(safari.group(1)!);
    return version >= 27
        ? InstallBrowser.safari
        : version == 26
        ? safariMore
        : safariShare;
  }
}

final _address = Uri.parse('https://cyclecare.lekhanhr.online/app/');

enum _Button { page, more, share, menu, add }

/// Three drawn steps from a browser tab to the home screen.
class InstallGuide extends StatelessWidget {
  const InstallGuide({super.key, this.browser, this.ipad = false});

  /// Read from the browser when null.
  final InstallBrowser? browser;

  /// Safari on an iPad has its Share button at the top right.
  final bool ipad;

  @override
  Widget build(BuildContext context) {
    final found = browser ?? InstallBrowser.read(webUserAgent);
    if (found == InstallBrowser.insideApp) return const _InsideApp();
    final where = ipad && found.name.startsWith('safari')
        ? InstallBrowser.safariShare
        : found;

    final (button, first, help) = switch (where) {
      InstallBrowser.safari => (
        _Button.page,
        'Tap the three lines beside the address, then Share.',
        'If you see a Share button instead, tap that.',
      ),
      InstallBrowser.safariMore => (
        _Button.more,
        'Tap the three dots beside the address, then Share.',
        'If you see a Share button instead, tap that.',
      ),
      InstallBrowser.chrome => (
        _Button.share,
        'Tap Share beside the address.',
        null,
      ),
      InstallBrowser.other => (
        _Button.menu,
        'Open the menu of your browser, then tap Share.',
        'Or do this in Safari.',
      ),
      _ => (_Button.share, 'Tap the Share button.', null),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Step(
          number: 1,
          text: first,
          help: help,
          picture: _AddressBar(
            button: button,
            top: ipad || where == InstallBrowser.chrome,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Step(
          number: 2,
          text: where.name.startsWith('safari')
              ? 'Scroll down and tap Add to Home Screen. Keep Open as Web App '
                    'on, then tap Add.'
              : 'Tap Add to Home Screen, then Add.',
          help: where.name.startsWith('safari')
              ? 'Not in the list? Tap View More, or Edit Actions at its end.'
              : null,
          picture: const _ShareList(),
        ),
        const SizedBox(height: AppSpacing.md),
        const _Step(
          number: 3,
          text: 'Open CycleCare from your home screen.',
          picture: _HomeScreen(),
        ),
      ],
    );
  }
}

class _InsideApp extends StatelessWidget {
  const _InsideApp();

  @override
  Widget build(BuildContext context) => const InfoBanner(
    icon: AppIcons.explore,
    title: 'Open this page in Safari first',
    message:
        'You are looking at it inside another app, which cannot add it to '
        'your home screen. Open Safari and '
        'go to cyclecare.lekhanhr.online/app',
  );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.text,
    required this.picture,
    this.help,
  });

  final int number;
  final String text;
  final String? help;
  final Widget picture;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.card),
              ),
              child: MediaQuery.withNoTextScaling(child: picture),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.accent.fill,
                    shape: BoxShape.circle,
                  ),
                  child: MediaQuery.withNoTextScaling(
                    child: Text(
                      '$number',
                      semanticsLabel: 'Step $number.',
                      style: AppTextStyles.body(
                        fontSize: 14,
                        height: 1,
                        fontWeight: FontWeight.w700,
                      ).copyWith(color: context.accent.onFill),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text,
                        style: AppTextStyles.body(
                          fontSize: 16,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: context.inkColor),
                      ),
                      if (help != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xxs),
                          child: Text(
                            help!,
                            style: AppTextStyles.body(
                              fontSize: 14,
                              height: 1.4,
                            ).copyWith(color: context.mutedColor),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// ── The pictures ────────────────────────────────────────────────────────────
//
// Drawn from the parts a person looks for, not from screenshots: those show
// one phone, one language and one appearance.

class _Scene extends StatelessWidget {
  const _Scene({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: 132,
    color: context.isDark ? const Color(0xFF19151B) : const Color(0xFFEDE7EA),
    child: child,
  );
}

Color _sheet(BuildContext context) =>
    context.isDark ? const Color(0xFF3A343D) : Colors.white;

Color _faint(BuildContext context) =>
    context.inkColor.withValues(alpha: context.isDark ? 0.24 : 0.14);

/// The one thing to press.
class _Press extends StatelessWidget {
  const _Press({required this.child, this.radius = 24});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: context.accent.fill, width: 2.5),
      color: context.accent.fill.withValues(alpha: 0.14),
    ),
    child: child,
  );
}

class _AddressBar extends StatelessWidget {
  const _AddressBar({required this.button, required this.top});

  final _Button button;

  /// The bar is above the page.
  final bool top;

  @override
  Widget build(BuildContext context) {
    final ink = context.inkColor;
    final pressed = _Press(
      child: SizedBox.square(
        dimension: 44,
        child: CustomPaint(painter: _GlyphPainter(button, ink)),
      ),
    );
    // On iOS 26 the dots stand in a circle of their own.
    final apart = button == _Button.more;
    final address = Container(
      height: 52,
      decoration: BoxDecoration(
        color: _sheet(context),
        borderRadius: BorderRadius.circular(26),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          if (button == _Button.page) pressed else const SizedBox(width: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _address.host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 14,
              ).copyWith(color: context.mutedColor),
            ),
          ),
          const SizedBox(width: 8),
          if (button != _Button.page && !apart)
            pressed
          else
            const SizedBox(width: 14),
        ],
      ),
    );
    final bar = !apart
        ? address
        : Row(
            children: [
              Expanded(child: address),
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: _sheet(context),
                  shape: BoxShape.circle,
                ),
                child: pressed,
              ),
            ],
          );
    final lines = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final width in const [0.5, 0.85, 0.7])
            FractionallySizedBox(
              widthFactor: width,
              child: Container(
                height: 8,
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: _faint(context),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
        ],
      ),
    );
    return _Scene(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: top ? [bar, lines] : [lines, bar],
        ),
      ),
    );
  }
}

/// The signs of the browsers and of iOS, which are not among the app's icons.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.sign, this.ink);

  final _Button sign;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.translate(size.width / 2, size.height / 2);
    void stroke(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), line);
    RRect box(Rect rect) =>
        RRect.fromRectAndRadius(rect, const Radius.circular(3.5));
    switch (sign) {
      case _Button.page:
        // Lines of text, the last one shorter.
        stroke(-9, -6, 9, -6);
        stroke(-9, 0, 9, 0);
        stroke(-9, 6, 2, 6);
      case _Button.more:
        for (final x in const [-7.0, 0.0, 7.0]) {
          canvas.drawCircle(Offset(x, 0), 2, Paint()..color = ink);
        }
      case _Button.menu:
        for (final y in const [-6.0, 0.0, 6.0]) {
          stroke(-9, y, 9, y);
        }
      case _Button.share:
        // An arrow out of an open box.
        canvas.drawPath(
          Path()
            ..moveTo(-4, -4)
            ..lineTo(-8, -4)
            ..lineTo(-8, 10)
            ..lineTo(8, 10)
            ..lineTo(8, -4)
            ..lineTo(4, -4),
          line,
        );
        stroke(0, 4, 0, -11);
        stroke(0, -11, -4, -7);
        stroke(0, -11, 4, -7);
      case _Button.add:
        canvas.drawRRect(box(const Rect.fromLTRB(-8, -8, 8, 8)), line);
        stroke(-4, 0, 4, 0);
        stroke(0, -4, 0, 4);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.ink != ink || old.sign != sign;
}

class _ShareList extends StatelessWidget {
  const _ShareList();

  @override
  Widget build(BuildContext context) {
    Widget other(double width) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: _faint(context),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: width,
            height: 8,
            decoration: BoxDecoration(
              color: _faint(context),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
    return _Scene(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: 170,
          child: Container(
            decoration: BoxDecoration(
              color: _sheet(context),
              borderRadius: BorderRadius.circular(18),
            ),
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                other(96),
                _Press(
                  radius: 14,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 20,
                          child: CustomPaint(
                            painter: _GlyphPainter(
                              _Button.add,
                              context.inkColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Add to Home Screen',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.body(
                              fontSize: 15,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ).copyWith(color: context.inkColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                other(124),
                other(80),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeScreen extends StatelessWidget {
  const _HomeScreen();

  @override
  Widget build(BuildContext context) {
    Widget name(Widget child) => SizedBox(height: 16, child: Center(child: child));
    Widget app() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: _faint(context),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        name(
          Container(
            width: 34,
            height: 6,
            decoration: BoxDecoration(
              color: _faint(context),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ],
    );
    return _Scene(
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              app(),
              const SizedBox(width: 20),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Press(
                    radius: 20,
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        // The picture of the app itself, as on the phone.
                        child: Image.asset(
                          'assets/launcher/classic.png',
                          width: 56,
                          height: 56,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  name(
                    Text(
                      'CycleCare',
                      style: AppTextStyles.body(
                        fontSize: 12,
                        height: 1,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: context.inkColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              app(),
            ],
          ),
        ),
      ),
    );
  }
}
