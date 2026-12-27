import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'domain/partner_about.dart';
import 'partner_kit.dart';
import 'room/room_page.dart';

/// The ten lines to fill in, for the person themself or for a partner who asks.
/// Pops with the lines, or null when left without saving.
class AboutEditorScreen extends StatefulWidget {
  const AboutEditorScreen({
    super.key,
    required this.lines,
    required this.owner,
    this.known = const {},
  });

  final Map<AboutLine, String> lines;

  /// Written about oneself and shared, or about the other and kept here.
  final bool owner;

  /// Lines the other person already shared: nothing to ask there.
  final Set<AboutLine> known;

  static Future<Map<AboutLine, String>?> open(
    BuildContext context, {
    required Map<AboutLine, String> lines,
    required bool owner,
    Set<AboutLine> known = const {},
  }) => Navigator.of(context).push(
    MaterialPageRoute<Map<AboutLine, String>>(
      builder: (_) =>
          AboutEditorScreen(lines: lines, owner: owner, known: known),
    ),
  );

  @override
  State<AboutEditorScreen> createState() => _AboutEditorScreenState();
}

class _AboutEditorScreenState extends State<AboutEditorScreen> {
  late final _fields = {
    for (final line in AboutLine.values)
      if (!widget.known.contains(line))
        line: TextEditingController(text: widget.lines[line]),
  };

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RoomSurface(
    builder: (context, _) => GlassPageScaffold(
      title: widget.owner ? 'About me' : 'The small things',
      bottomBar: PrimaryButton(
        key: const ValueKey('partner-about-save'),
        label: 'Save',
        onPressed: () => Navigator.of(context).pop({
          for (final MapEntry(:key, :value) in _fields.entries)
            if (value.text.trim().isNotEmpty) key: AboutLine.clip(value.text),
        }),
      ),
      children: [
        Text(
          widget.owner ? 'Help them get it right' : 'Ask, then write it down',
          style: AppTextStyles.heading(
            fontSize: 28,
            height: 1.15,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.sm),
        PartnerText.muted(
          widget.owner
              ? 'One is enough. They see the lines you fill in, and nothing '
                    'about the empty ones.'
              : 'Over dinner is a good time. This stays on your phone.',
          size: 15,
        ),
        for (final MapEntry(key: line, value: field) in _fields.entries) ...[
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              AppSymbol(line.symbol, size: 40),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: ExcludeSemantics(
                  child: PartnerText(line.label, size: 16, strong: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            label: line.label,
            child: TextField(
              key: ValueKey('partner-about-${line.name}'),
              controller: field,
              maxLength: AboutLine.maxLength,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: line.example,
                counterText: '',
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
