import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';

// Small pieces shared by the pregnancy, after-birth, contraception and mode
// screens, so they all read as one calm set of cards.

/// Opens [url] in the browser or dialler, and says so when it cannot.
Future<void> openExternal(BuildContext context, String url) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // No app can open it; reported below.
  }
  if (!opened && context.mounted) {
    showAppToast(
      context,
      message: 'Could not open ${url.replaceFirst('tel:', '')}',
      kind: ToastKind.warning,
    );
  }
}

/// Runs a save and reports a failure instead of losing it silently.
Future<bool> trySave(
  BuildContext context,
  Future<void> Function() save, {
  String failure = 'Could not save. Try again.',
}) async {
  try {
    await save();
    return true;
  } catch (_) {
    if (context.mounted) {
      showAppToast(context, message: failure, kind: ToastKind.error);
    }
    return false;
  }
}

/// Opens the daily log on today.
Future<void> openTodayLog(BuildContext context, WidgetRef ref) async {
  await trySave(
    context,
    () => ref
        .read(cycleTrackerControllerProvider.notifier)
        .selectDate(ref.read(todayProvider)),
    failure: 'Could not open today’s log. Try again.',
  );
  if (context.mounted) context.push(AppRoutes.log);
}

/// Text so large that a picture beside it would break words.
bool careLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

TextStyle careTitle(BuildContext context, {double size = 17}) =>
    AppTextStyles.body(
      fontSize: size,
      height: 1.3,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.inkColor);

TextStyle careBody(BuildContext context, {double size = 14}) =>
    AppTextStyles.body(
      fontSize: size,
      height: 1.45,
    ).copyWith(color: context.mutedColor);

/// A text link that lines up with the copy above it.
final ButtonStyle careLinkStyle = TextButton.styleFrom(
  padding: EdgeInsets.zero,
  alignment: AlignmentDirectional.centerStart,
  // Square, or large text on two lines loses its corners.
  shape: const RoundedRectangleBorder(),
);

/// A picture for a card: an icon in a soft disc of its [tone]. Decorative.
class ToneDisc extends StatelessWidget {
  const ToneDisc({
    super.key,
    required this.icon,
    required this.tone,
    this.diameter = 40,
  });

  final IconData icon;
  final AppTone tone;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(color: roles.surface, shape: BoxShape.circle),
        child: SizedBox.square(
          dimension: diameter,
          child: Icon(icon, size: diameter * 0.52, color: roles.ink),
        ),
      ),
    );
  }
}

/// Title, one idea per line, and whatever goes under it.
class CareCard extends StatelessWidget {
  const CareCard({
    super.key,
    required this.title,
    this.lines = const [],
    this.children = const [],
    this.emphasis = CardEmphasis.raised,
    this.symbol,
    this.icon,
    this.tone,
  });

  final String title;
  final List<String> lines;
  final List<Widget> children;
  final CardEmphasis emphasis;

  /// An `AppSymbol` beside the title.
  final String? symbol;

  /// For a card nobody drew a symbol for, in a disc of [tone].
  final IconData? icon;
  final AppTone? tone;

  Widget _heading(BuildContext context) {
    final picture = symbol != null
        ? AppSymbol(symbol!, size: 44)
        : icon != null
        ? ToneDisc(icon: icon!, tone: tone ?? AppTone.neutral, diameter: 44)
        : null;
    final words = Semantics(
      header: true,
      child: WholeWords(title, style: careTitle(context)),
    );
    if (picture == null) return words;
    // Large text gets the whole width, with the picture over it.
    if (careLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          picture,
          const SizedBox(height: AppSpacing.sm),
          words,
        ],
      );
    }
    return Row(
      children: [
        picture,
        const SizedBox(width: AppSpacing.md),
        Expanded(child: words),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: emphasis,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(context),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(line, style: careBody(context)),
          ),
        ...children,
      ],
    ),
  );
}

/// The pinned way into "When to get help".
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, required this.onTap, this.afterBirth = false});

  final VoidCallback onTap;
  final bool afterBirth;

  @override
  Widget build(BuildContext context) => AppCard(
    key: const ValueKey('help-card'),
    emphasis: CardEmphasis.outlined,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    borderColor: AppColors.warning.withValues(alpha: 0.4),
    child: ListRow(
      leading: const AppSymbol('help_now', size: 44),
      title: 'When to get help',
      subtitle: afterBirth
          ? 'Signs to act on for a year after birth'
          : 'Signs to act on now, day or night',
      showDivider: false,
      showChevron: true,
      onTap: onTap,
    ),
  );
}

/// A tick-box line. The whole row is the target.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.text,
    required this.checked,
    required this.onTap,
    this.detail,
    this.onRemove,
  });

  final String text;
  final String? detail;
  final bool checked;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          checked: checked,
          child: Pressable(
            onTap: onTap,
            scale: 0.99,
            semanticButton: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    checked ? AppIcons.checkCircle : AppIcons.radioOff,
                    size: 22,
                    color: checked ? context.accent.text : context.mutedColor,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          style: AppTextStyles.body(fontSize: 15, height: 1.35)
                              .copyWith(
                                color: checked
                                    ? context.mutedColor
                                    : context.inkColor,
                              ),
                        ),
                        if (detail != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              detail!,
                              style: careBody(context, size: 13),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (onRemove != null)
        IconButton(
          tooltip: 'Remove $text',
          onPressed: onRemove,
          icon: Icon(AppIcons.close, size: 18, color: context.mutedColor),
        ),
    ],
  );
}

/// A dated note with a way to delete it.
class NoteRow extends StatelessWidget {
  const NoteRow({
    super.key,
    required this.when,
    required this.text,
    this.onRemove,
  });

  final String when;
  final String text;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(when, style: careBody(context, size: 12)),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: careBody(context).copyWith(color: context.inkColor),
                ),
              ],
            ),
          ),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: 'Delete note from $when',
            onPressed: onRemove,
            icon: Icon(AppIcons.trash, size: 18, color: context.mutedColor),
          ),
      ],
    ),
  );
}

/// Links to the pages the wording came from.
class SourceLinks extends StatelessWidget {
  const SourceLinks({super.key, required this.sources, this.title = 'Sources'});

  final List<(String, String)> sources;
  final String title;

  @override
  Widget build(BuildContext context) => GlassGroup(
    title: title,
    dividerInset: AppSpacing.lg,
    padding: EdgeInsets.zero,
    children: [
      for (final (label, url) in sources)
        ListRow(
          title: label,
          showDivider: false,
          trailing: Icon(
            AppIcons.external,
            size: 18,
            color: context.mutedColor,
          ),
          semanticLabel: '$label, opens your browser',
          onTap: () => openExternal(context, url),
        ),
    ],
  );
}

/// One text field in a sheet. Returns the trimmed text, or null if dismissed.
Future<String?> askForText(
  BuildContext context, {
  required String title,
  required String hint,
  String initial = '',
  String? help,
  String action = 'Save',
  int maxLines = 5,
  int maxLength = 1000,
  TextInputType? keyboardType,
  bool allowEmpty = false,
}) => showAppSheet<String>(
  context: context,
  title: title,
  child: _TextSheet(
    hint: hint,
    initial: initial,
    help: help,
    action: action,
    maxLines: maxLines,
    maxLength: maxLength,
    keyboardType: keyboardType,
    allowEmpty: allowEmpty,
  ),
);

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.hint,
    required this.initial,
    required this.help,
    required this.action,
    required this.maxLines,
    required this.maxLength,
    required this.keyboardType,
    required this.allowEmpty,
  });

  final String hint;
  final String initial;
  final String? help;
  final String action;
  final int maxLines;
  final int maxLength;
  final TextInputType? keyboardType;
  final bool allowEmpty;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.help != null) ...[
        Text(widget.help!, style: careBody(context)),
        const SizedBox(height: AppSpacing.md),
      ],
      TextField(
        controller: _controller,
        autofocus: true,
        minLines: widget.maxLines > 1 ? 2 : 1,
        maxLines: widget.maxLines,
        maxLength: widget.maxLength,
        keyboardType: widget.keyboardType,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: widget.hint, counterText: ''),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: AppSpacing.lg),
      PrimaryButton(
        label: widget.action,
        onPressed: _controller.text.trim().isEmpty && !widget.allowEmpty
            ? null
            : () => Navigator.of(context).pop(_controller.text.trim()),
      ),
    ],
  );
}
