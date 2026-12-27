import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../together/together.dart' show TogetherPaths, togetherOpenProvider;
import '../tracking/application/cycle_tracker_controller.dart';
import 'application/partner_live_controller.dart';
import 'application/partner_start.dart';
import 'data/partner_inbox_repository.dart';
import 'domain/partner_code.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_share_settings.dart';
import 'partner_end_dialog.dart' show TogetherLine;
import 'partner_kit.dart';
import 'room/room_door.dart';
import 'room/room_page.dart';

/// "I have a partner code": an optional first name, eight boxes, connect.
///
/// Asks nothing about a cycle. A long one-off code can be pasted into the same
/// boxes, alone or with the whole message around it.
class PartnerJoinScreen extends ConsumerStatefulWidget {
  const PartnerJoinScreen({
    super.key,
    this.onJoined,
    this.onBack,
    this.onLookAround,
  });

  /// For the first page of the partner app, which has nothing beneath it.
  final VoidCallback? onBack;

  /// Called with the source to open: `live:<id>` or `local:<id>`.
  final ValueChanged<String>? onJoined;

  /// Opens the dashboard without a code. Null where it is open already.
  final VoidCallback? onLookAround;

  @override
  ConsumerState<PartnerJoinScreen> createState() => _PartnerJoinScreenState();
}

class _PartnerJoinScreenState extends ConsumerState<PartnerJoinScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _long = TextEditingController();
  String? _error;
  bool _opening = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _long.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    var onboarded = false;
    try {
      final own = await ref.read(cycleTrackerControllerProvider.future);
      onboarded = own.preferences.onboardingCompleted;
    } catch (_) {
      // Unreadable is not evidence of a phone without tracking.
      onboarded = true;
    }
    await startAsPartnerIfNothingElse(onboarded: onboarded);
  }

  void _pasted(String text) {
    // Called a frame after the paste, when the screen may have gone.
    if (!mounted) return;
    final found = findPartnerCode(text);
    setState(() => _error = null);
    switch (found?.kind) {
      case PartnerCodeKind.live:
        _code.text = found!.value;
      case PartnerCodeKind.snapshot:
        _open(found!.value);
      case PartnerCodeKind.outdated:
        setState(
          () => _error =
              'That invitation is from an older version of CycleCare. Ask for '
              'a new code.',
        );
      case null:
        setState(() => _error = 'There is no partner code in that text.');
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (mounted) _pasted(data?.text ?? '');
  }

  /// A one-off code is kept on this phone and never touches a server.
  Future<void> _open(String code) async {
    setState(() => _opening = true);
    try {
      final id = await PartnerInboxRepository().receive(code);
      await _start();
      if (mounted) widget.onJoined?.call('local:$id');
    } on ShareCodeException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'That could not be saved. Try again.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _connect() async {
    setState(() => _error = null);
    final link = await ref
        .read(partnerLiveProvider.notifier)
        .redeem(_code.text, _name.text);
    if (!mounted) return;
    if (link == null) {
      setState(() => _error = ref.read(partnerLiveProvider).valueOrNull?.error);
      ref.read(partnerLiveProvider.notifier).clearError();
      return;
    }
    await _start();
    if (mounted) widget.onJoined?.call('live:${link.id}');
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(partnerLiveProvider).valueOrNull;
    final busy = _opening || (live?.busy ?? false);
    final available = live?.available ?? false;
    return RoomSurface(
      builder: (context, light) => GlassPageScaffold(
        title: 'Come in',
        onBack: widget.onBack,
        children: [
          if (roomIsRoomy(context)) ...[
            const RoomDoor(height: 218),
            const SizedBox(height: AppSpacing.xl),
          ],
          Semantics(
            header: true,
            child: Text(
              'Enter your partner’s code',
              style: AppTextStyles.heading(
                fontSize: 28,
              ).copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          PartnerText.muted(
            available
                ? 'Ask them to open Partner in CycleCare and send you a code.'
                : 'Ask them to send you a snapshot from Partner in CycleCare, '
                      'then paste their message here.',
            size: 15,
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (available) ...[
            PartnerCodeBoxes(
              controller: _code,
              enabled: !busy,
              onPasted: _pasted,
              onChanged: () => setState(() => _error = null),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const ValueKey('partner-paste'),
                onPressed: busy ? null : _paste,
                icon: const Icon(AppIcons.paste, size: 18),
                label: const Text('Paste'),
              ),
            ),
            _errorText(context),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const ValueKey('partner-join-name'),
              controller: _name,
              enabled: !busy,
              maxLength: PartnerShareSettings.maxNameLength,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              decoration: const InputDecoration(
                labelText: 'Your first name (optional)',
                helperText: 'So they know it is you.',
                helperMaxLines: 3,
                counterText: '',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              key: const ValueKey('partner-connect'),
              label: 'Connect',
              loading: busy,
              onPressed: _code.text.length == pairingCodeLength
                  ? _connect
                  : null,
            ),
          ] else ...[
            TextField(
              key: const ValueKey('partner-long-code'),
              controller: _long,
              enabled: !busy,
              minLines: 3,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Their message',
                suffixIcon: IconButton(
                  tooltip: 'Paste',
                  icon: const Icon(AppIcons.paste),
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) _long.text = data!.text!;
                  },
                ),
              ),
            ),
            _errorText(context),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              key: const ValueKey('partner-open-long'),
              label: 'Open',
              loading: busy,
              onPressed: () {
                final found = findPartnerCode(_long.text);
                if (found?.kind == PartnerCodeKind.live) {
                  setState(
                    () => _error =
                        'This version of CycleCare cannot connect live. Ask for '
                        'a snapshot instead.',
                  );
                } else {
                  _pasted(_long.text);
                }
              },
            ),
          ],
          if (widget.onLookAround != null) ...[
            const SizedBox(height: AppSpacing.sm),
            GlassButton(
              key: const ValueKey('partner-look-around'),
              label: 'Just look around',
              kind: GlassButtonKind.quiet,
              expand: true,
              onPressed: widget.onLookAround,
            ),
          ],
          if (ref.watch(togetherOpenProvider)) ...[
            const SectionGap(large: true),
            TogetherLine(
              key: const ValueKey('partner-join-together'),
              title: 'No code yet?',
              text: 'Time for two works on one phone. No code needed.',
              onTap: () => context.push(TogetherPaths.home),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          const PartnerText.muted(
            'You only see what your partner chooses. It is theirs: please do not '
            'pass it on or use it against them.',
            size: 13,
          ),
        ],
      ),
    );
  }

  Widget _errorText(BuildContext context) => _error == null
      ? const SizedBox.shrink()
      : Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              _error!,
              key: const ValueKey('partner-join-error'),
              style: AppTextStyles.body(fontSize: 14, height: 1.45).copyWith(
                color: AccentRoles.dangerText(Theme.of(context).brightness),
              ),
            ),
          ),
        );
}

/// Eight boxes drawn over one text field, so the keyboard, long-press paste and
/// screen readers all treat it as a single field.
class PartnerCodeBoxes extends StatefulWidget {
  const PartnerCodeBoxes({
    super.key,
    required this.controller,
    required this.onPasted,
    required this.onChanged,
    this.enabled = true,
  });

  final TextEditingController controller;

  /// Text that arrived in one go and is not simply a code.
  final ValueChanged<String> onPasted;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<PartnerCodeBoxes> createState() => _PartnerCodeBoxesState();
}

class _PartnerCodeBoxesState extends State<PartnerCodeBoxes> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_redraw);
    widget.controller.addListener(_redraw);
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    return SizedBox(
      height: 56,
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < pairingCodeLength; i++) ...[
                    if (i > 0) SizedBox(width: i == 4 ? 16 : 5),
                    Expanded(
                      child: _Box(
                        character: i < text.length ? text[i] : null,
                        // The box the next character lands in.
                        current:
                            _focus.hasFocus &&
                            i == text.length.clamp(0, pairingCodeLength - 1),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: TextField(
              key: const ValueKey('partner-code-field'),
              controller: widget.controller,
              focusNode: _focus,
              enabled: widget.enabled,
              autocorrect: false,
              enableSuggestions: false,
              showCursor: false,
              expands: true,
              maxLines: null,
              keyboardType: TextInputType.visiblePassword,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              inputFormatters: [_CodeFormatter(widget.onPasted)],
              onChanged: (_) => widget.onChanged(),
              onTapOutside: (_) => _focus.unfocus(),
              style: const TextStyle(color: Colors.transparent, fontSize: 1),
              decoration: InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                label: Semantics(
                  label: 'Partner code, 8 characters',
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.character, required this.current});
  final String? character;
  final bool current;

  @override
  Widget build(BuildContext context) => LiquidPane(
    decoration: GlassDecoration.of(
      context,
      material: GlassMaterial.thin,
      borderRadius: BorderRadius.circular(AppRadii.compact),
      borderColor: current ? context.accent.text : null,
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            character ?? '',
            style: AppTextStyles.body(
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ).copyWith(color: context.inkColor),
          ),
        ),
      ),
    ),
  );
}

/// Upper-cases, reads O as 0 and I or L as 1, and hands anything pasted that is
/// more than a code to [onPasted].
class _CodeFormatter extends TextInputFormatter {
  _CodeFormatter(this.onPasted);
  final ValueChanged<String> onPasted;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue before,
    TextEditingValue after,
  ) {
    if (after.text.length > pairingCodeLength &&
        after.text.length > before.text.length + 1) {
      // After this edit has settled: the handler writes to the same field.
      WidgetsBinding.instance.addPostFrameCallback((_) => onPasted(after.text));
      return before;
    }
    final b = StringBuffer();
    for (final c in after.text.split('')) {
      final read = pairingCharacter(c);
      if (read != null && b.length < pairingCodeLength) b.write(read);
    }
    final text = b.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
