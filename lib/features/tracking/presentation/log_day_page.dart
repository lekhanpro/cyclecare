import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/rising_screen.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/health_controller.dart';
import '../../health/application/urgent_advice_provider.dart';
import '../../health/domain/condition_packs.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/bleeding_detail_sheet.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../health/presentation/premenstrual_screen.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../quick_words/quick_words.dart';
import '../application/custom_tags_controller.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_autosave_controller.dart';
import '../application/log_layout_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/daily_log_patch.dart';
import '../domain/life_stage.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import '../domain/period_editing.dart';
import 'log_customise_sheet.dart';
import 'log_fields.dart';
import 'log_numbers.dart';
import 'log_rail.dart';
import 'log_tiles.dart';
import 'period_start_prompt.dart';

/// Where the numbers live: one card for all of them, whatever group each
/// belongs to.
const String logNumbersSection = 'numbers';

/// The rail stop, and the card, a field is found under.
String logSectionOf(String fieldId) => logNumberFields.contains(fieldId)
    ? logNumbersSection
    : logGroupOf(fieldId)?.id ?? '';

/// What the log shows for a day, once hidden groups are taken out.
class LogDayGroups {
  LogDayGroups(this.log, List<LogGroup> all, {required bool hidePrivate})
    : hasPrivate = all.any((group) => privateLogGroups.contains(group.id)),
      hiddenPrivate = hidePrivate
          ? all.where((group) => privateLogGroups.contains(group.id)).length
          : 0,
      shown = [
        for (final group in all)
          if (!hidePrivate || !privateLogGroups.contains(group.id)) group,
      ];

  final DailyLog log;
  final List<LogGroup> shown;
  final int hiddenPrivate;

  /// Whether there is anything the eye could hide or show.
  final bool hasPrivate;

  List<LogField> get numbers => [
    for (final id in logNumberFields)
      if (shown.any((group) => group.id == logGroupOf(id)!.id))
        LoggingCatalog.field(id)!,
  ];

  /// The stops of the rail, in the order of the page.
  List<LogRailItem> get sections {
    final numbers = this.numbers;
    var numbered = numbers.isEmpty;
    LogRailItem stop(String id, Iterable<LogField> fields, AppTone tone) =>
        LogRailItem(
          id: id,
          label: _railLabel(id),
          tone: tone,
          recorded: fields.any((field) => logFieldCount(field, log) > 0),
        );
    return [
      for (final group in shown) ...[
        if (!numbered && numbers.any(group.fields.contains)) ...[
          () {
            numbered = true;
            return stop(logNumbersSection, numbers, AppTone.blue);
          }(),
        ],
        if (group.id != 'body')
          stop(
            group.id,
            group.fields.where((field) => field.kind != LogFieldKind.number),
            logGroupTone(group.id),
          ),
      ],
    ];
  }

  static String _railLabel(String id) => switch (id) {
    logNumbersSection => 'Numbers',
    'fertility' => 'Discharge',
    'rest' => 'Energy',
    'medication' => 'Medicine',
    'personal' => 'Notes',
    'movement' => 'Movement',
    _ => logGroupTitle(LoggingCatalog.groups.firstWhere((g) => g.id == id)),
  };
}

/// Works out which groups [log] shows. Hidden ones still show on a day that
/// records something in them: hiding is presentation only and must never strand
/// a value.
LogDayGroups watchLogDayGroups(WidgetRef ref, DailyLog log) => LogDayGroups(
  log,
  ref
      .watch(logLayoutProvider)
      .shownFor(
        (group) => logGroupCount(group, log) > 0,
        ref.watch(suggestedLogGroupsProvider),
      ),
  hidePrivate: ref.watch(logPrivacyProvider),
);

/// The day of the cycle [day] falls in, counted from the last start. Null while
/// there is no cycle to count: in a pregnancy, and after one until a period.
int? logCycleDay(CycleTrackerState data, DateTime day, LifeStage stage) {
  if (stage == LifeStage.pregnant || stage == LifeStage.postpartum) return null;
  DateTime? start;
  for (final period in data.periods) {
    final first = dateOnly(period.startDate);
    if (!first.isAfter(day) && (start == null || first.isAfter(start))) {
      start = first;
    }
  }
  if (start == null) return null;
  final count = calendarDaysBetween(start, day) + 1;
  // Past three months this is a gap in the record, not a cycle day.
  return count > 90 ? null : count;
}

/// One piece of the page, built only when it is near the screen.
class _Piece {
  const _Piece(
    this.id,
    this.section,
    this.build, {
    this.weight = 1,
    this.gap = AppSpacing.md,
  });

  final String id;

  /// The rail stop it belongs to. Null above the categories.
  final String? section;
  final WidgetBuilder build;

  /// Roughly how many options it holds, to guess where an unbuilt one lies.
  final int weight;

  /// Room under it.
  final double gap;
}

/// Everything that can be recorded for one day, as open cards on one page.
///
/// It draws [LogAutosaveState.view], the stored day plus the edits still on
/// their way, and never holds a copy of its own.
class LogDayPage extends ConsumerStatefulWidget {
  const LogDayPage({
    super.key,
    required this.day,
    required this.data,
    required this.side,
    required this.active,
    required this.offer,
    required this.keptOpen,
    required this.errors,
    required this.onEdit,
    required this.onOfferAnswered,
    required this.onKeepOpen,
    required this.onDeleted,
    this.openAt,
  });

  final DateTime day;
  final CycleTrackerState data;

  /// The page margin.
  final double side;

  /// The rail stop in view. Written while this page scrolls.
  final ValueNotifier<String?> active;

  /// A question about the bleeding just recorded.
  final PeriodOffer? offer;

  /// The person said the open period has not ended.
  final bool keptOpen;

  /// Why the last change to a field was refused, by field id.
  final Map<String, String> errors;
  final LogEditCallback onEdit;
  final VoidCallback onOfferAnswered;
  final VoidCallback onKeepOpen;
  final VoidCallback onDeleted;

  /// The section to open at.
  final String? openAt;

  @override
  ConsumerState<LogDayPage> createState() => LogDayPageState();
}

class LogDayPageState extends ConsumerState<LogDayPage> {
  final _scroll = RisingScrollController();
  final _keys = <String, GlobalKey>{};
  final _adviceKey = GlobalKey(debugLabel: 'log-advice');
  final _questionKey = GlobalKey(debugLabel: 'log-question');
  List<_Piece> _pieces = const [];
  LogLayout _layout = LogLayout.standard;
  Units _units = const Units();
  List<String> _tags = const [];

  /// The card last tapped, where advice about a symptom belongs.
  String? _touched;
  UrgentReason? _advised;
  bool _seenAdvice = false;

  /// Bumped by every jump, so an older one stops looking.
  int _jump = 0;

  LogAutosaveController get _autosave => ref.read(logAutosaveProvider.notifier);
  CycleTrackerController get _tracker =>
      ref.read(cycleTrackerControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    if (widget.openAt case final section?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // The log may have closed, or swiped this page away, by then.
        if (mounted) jumpTo(section);
      });
    }
  }

  @override
  void didUpdateWidget(LogDayPage old) {
    super.didUpdateWidget(old);
    if (widget.offer != null && old.offer != widget.offer) _showQuestion();
  }

  void _showQuestion() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    final box = _questionKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) _showWhole(box);
  });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _edit(String piece, List<LogEdit> edits) {
    _touched = piece;
    widget.onEdit(edits);
  }

  // ── The page ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final log = ref
        .watch(logAutosaveProvider)
        .view(widget.day, widget.data.logFor(widget.day));
    final failed = ref.watch(logAutosaveProvider.select((s) => s.failed));
    final policy = ref.watch(estimatePolicyProvider);
    final pregnant = policy.stage == LifeStage.pregnant;
    final suggestions = ref.watch(conditionSuggestionsProvider);
    final groups = watchLogDayGroups(ref, log);
    // Read here: the cards are built later, while the list is laid out.
    _layout = ref.watch(logLayoutProvider);
    _units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    _tags = ref.watch(customTagsProvider);
    // Whether they may be pregnant on this day, from a followed pregnancy or
    // a recent positive test: the same answer as every other screen.
    final mayBePregnant = ref.watch(mayBePregnantProvider)(widget.day);
    final advice = shownUrgentAdvice(ref, log);

    _pieces = _place(
      [
        if (failed)
          _Piece(
            'failed',
            null,
            (_) => InfoBanner(
              icon: AppIcons.warning,
              title: 'Not saved yet',
              message: 'Your changes are still here.',
              actionLabel: 'Try again',
              onAction: _autosave.flush,
            ),
          ),
        ..._quick(log, groups, policy.stage, suggestions),
        _Piece(
          'tools',
          null,
          (_) => _Tools(hasPrivate: groups.hasPrivate),
          gap: AppSpacing.xs,
        ),
        for (final group in groups.shown)
          ..._cards(group, groups, log, pregnant, suggestions),
        _Piece(
          'foot',
          null,
          (_) => _foot(groups.hiddenPrivate, log.hasObservations),
        ),
      ],
      advice,
      log,
      mayBePregnant,
    );
    _announce(advice);

    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (note) {
        if (note.depth == 0 && note.metrics.axis == Axis.vertical)
          markSection();
        return false;
      },
      child: ListView.custom(
        key: ValueKey('log-page-${widget.day.toIso8601String()}'),
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          widget.side,
          AppSpacing.sm,
          widget.side,
          AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
        ),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        childrenDelegate: SliverChildBuilderDelegate(
          childCount: _pieces.length,
          findChildIndexCallback: (key) {
            final index = _pieces.indexWhere((piece) => _keys[piece.id] == key);
            return index < 0 ? null : index;
          },
          (context, index) {
            final piece = _pieces[index];
            return Padding(
              key: _keys[piece.id] ??= GlobalKey(
                debugLabel: 'log-piece-${piece.id}',
              ),
              padding: EdgeInsets.only(bottom: piece.gap),
              child: piece.build(context),
            );
          },
        ),
      ),
    );
  }

  /// Puts urgent advice beside whatever brought it up, so it is seen without
  /// scrolling.
  List<_Piece> _place(
    List<_Piece> pieces,
    UrgentAdvice? advice,
    DailyLog log,
    bool mayBePregnant,
  ) {
    if (advice == null) return pieces;
    final sections = urgentSections(log, advice, mayBePregnant: mayBePregnant);
    // The piece just answered, when it is one of those that raised it.
    var at = pieces.lastIndexWhere(
      (piece) => piece.id == _touched && sections.contains(piece.section),
    );
    String? section = at < 0 ? null : pieces[at].section;
    for (final next in sections) {
      if (at >= 0) break;
      at = next == 'symptoms'
          ? pieces.lastIndexWhere((piece) => piece.id == _lastSymptoms(log))
          : pieces.lastIndexWhere((piece) => piece.section == next);
      if (at >= 0) section = next;
    }
    final slot = _Piece(
      'advice',
      at < 0 ? null : section,
      (_) => KeyedSubtree(
        key: _adviceKey,
        child: UrgentAdviceSlot(log: log, pregnant: mayBePregnant),
      ),
    );
    // Its card is switched off: at the top, where it cannot be missed.
    return [...pieces]..insert(at < 0 ? 0 : at + 1, slot);
  }

  String? _lastSymptoms(DailyLog log) {
    String? last;
    for (final family in symptomFamilies) {
      final field = family.picks.first.field;
      if (logFieldCount(field, log) > 0) last = field.id;
    }
    return last;
  }

  /// Brings advice into view the moment an answer calls for it.
  void _announce(UrgentAdvice? advice) {
    final reason = advice?.reason;
    final isNew = reason != null && reason != _advised && _seenAdvice;
    _advised = reason;
    _seenAdvice = true;
    if (!isNew) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final box = _adviceKey.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        _showWhole(box);
      } else if (box == null) {
        // Not even built, so a long way off.
        unawaited(_reveal('advice'));
      }
    });
  }

  /// Something has to be answered or read: it may not wait below the edge.
  void _showWhole(RenderBox box) {
    if (box.size.height == 0) return;
    final position = _scroll.position;
    final viewport = RenderAbstractViewport.of(box);
    final top = viewport.getOffsetToReveal(box, 0).offset;
    final bottom =
        viewport.getOffsetToReveal(box, 1).offset +
        MediaQuery.paddingOf(context).bottom +
        AppSpacing.sm;
    final target = math.min(top - 8, math.max(bottom, position.pixels));
    if ((target - position.pixels).abs() < 1) return;
    unawaited(_moveTo(target));
  }

  // ── Above the categories ───────────────────────────────────────────────────

  bool _opening = false;

  /// Opens "Tell CycleCare". It adds to the day as it is stored, so what was
  /// tapped here is written first. If that fails the log stays, with its own
  /// "Not saved yet" at the top.
  Future<void> _say() async {
    if (_opening) return;
    _opening = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      if (!await _autosave.flush() || !mounted) return;
      await context.push<void>(QuickWordsScreen.route);
    } finally {
      _opening = false;
    }
  }

  /// That page reads a sentence as today unless it names a day, so on another
  /// day the card says which words mean the one in view.
  String? get _sayDay => switch (calendarDaysBetween(
    widget.day,
    ref.read(todayProvider),
  )) {
    0 => null,
    1 => 'In a sentence, say “yesterday” for this day',
    final ago => 'In a sentence, say “$ago days ago” for this day',
  };

  LikelyPicks? _likely;
  Object? _likelyFor;

  /// Looking back over months of days is not work for every tap.
  LikelyPicks _likelyPicks(LifeStage stage, Set<String> suggested) {
    final key = (
      identityHashCode(widget.data.logs),
      identityHashCode(widget.data.periods),
      stage,
      suggested.join('|'),
    );
    if (_likely case final likely? when _likelyFor == key) return likely;
    _likelyFor = key;
    return _likely = likelyPicks(
      widget.data.logs,
      day: widget.day,
      cycleDay: logCycleDay(widget.data, widget.day, stage),
      starts: [for (final period in widget.data.periods) period.startDate],
      suggested: suggested,
    );
  }

  Iterable<_Piece> _quick(
    DailyLog log,
    LogDayGroups groups,
    LifeStage stage,
    ConditionSuggestions suggestions,
  ) sync* {
    final hidePrivate = ref.watch(logPrivacyProvider);
    final yesterday = widget.data.logFor(addCalendarDays(widget.day, -1));
    final same = sameAsYesterday(yesterday, log, includePrivate: !hidePrivate);
    bool visible(LogPick pick) =>
        !hidePrivate ||
        !privateLogGroups.contains(logGroupOf(pick.field.id)?.id);
    final likely = _likelyPicks(stage, suggestions.symptoms);
    final picks = {
      for (final pick in ref.watch(logFavouritesProvider))
        if (visible(pick)) pick,
      ...likely.picks,
    }.toList();
    yield _Piece(
      'likely',
      null,
      (context) => LogCard(
        key: const ValueKey('log-likely'),
        title: switch (likely.reason) {
          LikelyReason.pattern when widget.day == ref.read(todayProvider) =>
            'Likely today',
          LikelyReason.common => 'Quick picks',
          _ => 'Often logged',
        },
        note: _sayDay,
        action: _SayIt(onTap: _say),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: LogDiscs(
          picks: picks,
          log: log,
          onEdit: (edits) => _edit('likely', edits),
        ),
      ),
      gap: same.isEmpty ? AppSpacing.xs : AppSpacing.md,
    );
    if (same.isNotEmpty) {
      yield _Piece(
        'same',
        null,
        (_) => _same(yesterday!, same),
        gap: AppSpacing.xs,
      );
    }
  }

  Widget _same(DailyLog yesterday, Map<LogField, Object> same) {
    final isToday = widget.day == ref.read(todayProvider);
    final words = [
      for (final field in same.keys)
        logFieldSummary(
          field,
          // How strong it was is about that day, and is not copied.
          yesterday.copyWith(symptomLevels: const {}),
        )!,
    ].join(', ');
    return Pressable(
      key: const ValueKey('log-same-as-yesterday'),
      onTap: () => _edit('same', [
        for (final MapEntry(key: field, :value) in same.entries)
          if (value is List)
            for (final item in value)
              LogEdit.toggle(field, item as String, on: true)
          else
            LogEdit.set(field, value),
      ]),
      semanticLabel:
          'Same as ${isToday ? 'yesterday' : 'the day before'}: $words',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isToday ? 'Same as yesterday' : 'Same as the day before',
                    style: AppTextStyles.body(
                      fontSize: 16,
                      height: 1.3,
                      letterSpacing: -0.2,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                  const SizedBox(height: 6),
                  // Cramps and pain in the lower belly are one picture.
                  _SymbolRow(
                    {
                      for (final field in same.keys)
                        for (final option in field.options)
                          if (logOptionSelected(field, option, yesterday))
                            ?logOptionSymbol(field, option),
                    }.toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(AppIcons.plus, size: 22, color: context.accent.text),
          ],
        ),
      ),
    );
  }

  // ── Categories ─────────────────────────────────────────────────────────────

  Iterable<_Piece> _cards(
    LogGroup group,
    LogDayGroups groups,
    DailyLog log,
    bool pregnant,
    ConditionSuggestions suggestions,
  ) sync* {
    final numbers = groups.numbers;
    // One card for all of them, where the first group that has any comes.
    if (numbers.isNotEmpty &&
        group ==
            groups.shown.firstWhere((g) => numbers.any(g.fields.contains))) {
      yield _Piece(
        logNumbersSection,
        logNumbersSection,
        (_) => _numbers(numbers, groups, log),
        weight: 6,
      );
    }
    final note = _layout.isHidden(group.id)
        ? 'Switched off, has an entry'
        : null;
    final first = ValueKey('log-group-${group.id}');
    switch (group.id) {
      case 'flow':
        yield _Piece(
          'flow',
          'flow',
          (_) => LogCard(
            key: first,
            title: 'Flow',
            note: note,
            child: _flow(log, pregnant, suggestions.bleedingDetail),
          ),
          weight: 6,
        );
      case 'mood':
        for (final (i, family) in moodFamilies.indexed) {
          yield _Piece(
            'mood-${family.title}',
            'mood',
            (_) => _family(
              'mood-${family.title}',
              family,
              log,
              key: i == 0 ? first : null,
              note: i == 0 ? note : null,
              last: i == moodFamilies.length - 1,
            ),
            weight: family.picks.length,
          );
        }
        if (suggestions.premenstrualCheckIn) {
          yield _Piece('premenstrual', 'mood', _premenstrual);
        }
      case 'symptoms':
        for (final (i, family) in symptomFamilies.indexed) {
          final id = family.picks.first.field.id;
          yield _Piece(
            id,
            'symptoms',
            (_) => _family(
              id,
              family,
              log,
              key: i == 0 ? first : null,
              note: i == 0 ? note : null,
            ),
            weight: family.picks.length,
          );
        }
      case 'body':
        break;
      case 'fertility':
        final (discharge, signs) = (group.fields.first, group.fields.skip(1));
        yield _Piece(
          'fertility',
          'fertility',
          (_) => LogCard(
            key: first,
            title: 'Discharge',
            note: note,
            child: _field(discharge, 'fertility', log, heading: false),
          ),
          weight: 9,
        );
        yield _Piece(
          'fertility-signs',
          'fertility',
          (_) => LogCard(
            title: 'Fertility signs',
            child: _fields(signs, 'fertility-signs', log),
          ),
          weight: 14,
        );
      default:
        final fields = group.fields
            .where((field) => field.kind != LogFieldKind.number)
            .toList();
        yield _Piece(
          group.id,
          group.id,
          (_) => LogCard(
            key: first,
            title: switch (group.id) {
              'rest' => 'Energy and sleep',
              'personal' => 'Notes and tags',
              _ => logGroupTitle(group),
            },
            note: note,
            child: group.id == 'pain'
                ? _pain(fields, log)
                : _fields(fields, group.id, log),
          ),
          weight: fields.fold(0, (sum, f) => sum + 3 + f.options.length),
        );
    }
  }

  Widget _family(
    String piece,
    LogFamily family,
    DailyLog log, {
    Key? key,
    String? note,
    bool last = false,
  }) {
    return LogCard(
      key: key,
      title: _familyTitle(family),
      note: note,
      child: LogWrap(
        children: [
          for (final pick in [
            ...family.picks,
            // Older words that match nothing in the catalogue any more.
            if (last)
              for (final option in legacyLogOptions(
                family.picks.first.field,
                log,
              ))
                LogPick(family.picks.first.field, option),
          ])
            LogPill(
              key: ValueKey('log-option-${pick.id.replaceFirst('|', '-')}'),
              pick: pick,
              log: log,
              onEdit: (edits) => _edit(piece, edits),
            ),
        ],
      ),
    );
  }

  static String _familyTitle(LogFamily family) => switch (family.title) {
    'Good' => 'Feeling good',
    'Calm' => 'Feeling calm',
    'Low' => 'Feeling low',
    'Tense' => 'Feeling tense',
    'Tired' => 'Feeling tired',
    'Mixed' => 'Mixed feelings',
    'Body' => 'Aches and body',
    'Sleep and energy' => 'Rest and temperature',
    final title => title,
  };

  Widget _fields(Iterable<LogField> fields, String piece, DailyLog log) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, field) in fields.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            // The card has already said it.
            _field(field, piece, log, heading: field.id != 'intimacy'),
          ],
        ],
      );

  Widget _field(
    LogField field,
    String piece,
    DailyLog log, {
    bool heading = true,
  }) {
    void edit(List<LogEdit> edits) => _edit(piece, edits);
    return KeyedSubtree(
      key: ValueKey('log-field-${field.id}'),
      child: switch (field.kind) {
        LogFieldKind.single || LogFieldKind.multi => LogChoiceField(
          field: field,
          log: log,
          onEdit: edit,
          showHeading: heading,
        ),
        LogFieldKind.text || LogFieldKind.textarea => LogTextField(
          field: field,
          log: log,
          onEdit: edit,
          error: widget.errors[field.id],
        ),
        LogFieldKind.custom => LogCustomTagsField(
          field: field,
          library: _tags,
          log: log,
          onEdit: edit,
          onAddToLibrary: (tag) =>
              ref.read(customTagsProvider.notifier).add(tag),
          onRemoveFromLibrary: _removeTag,
        ),
        LogFieldKind.scale => LogScaleField(
          field: field,
          log: log,
          onEdit: edit,
        ),
        // Numbers have a card of their own.
        LogFieldKind.number || LogFieldKind.date => const SizedBox.shrink(),
      },
    );
  }

  Widget _pain(List<LogField> fields, DailyLog log) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _fields(fields, 'pain', log),
      const SizedBox(height: AppSpacing.xs),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: LogLink(
          label: 'When to get help with pain',
          onTap: () =>
              showGetHelpSheet(context, reason: UrgentReason.severePain),
        ),
      ),
    ],
  );

  Widget _numbers(List<LogField> fields, LogDayGroups groups, DailyLog log) {
    final context = LoggingCatalog.field('temperatureContext')!;
    // Context is about a reading, so it waits for one.
    final aboutReading =
        fields.any((field) => field.id == 'temperatureCelsius') &&
        (log.temperatureCelsius != null || context.binding.isLogged(log));
    return LogCard(
      key: const ValueKey('log-group-numbers'),
      title: 'Numbers',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LogNumberCells(
            fields: fields,
            log: log,
            units: _units,
            onOpen: _openNumber,
          ),
          if (aboutReading) ...[
            const SizedBox(height: AppSpacing.md),
            _field(context, logNumbersSection, log),
          ],
        ],
      ),
    );
  }

  void _openNumber(LogField field) {
    _touched = logNumbersSection;
    unawaited(
      showLogNumberSheet(
        context,
        field: field,
        day: widget.day,
        previous: _lastValue(field),
      ),
    );
  }

  /// The last value before this day. Logs are newest first.
  num? _lastValue(LogField field) {
    for (final log in widget.data.logs) {
      if (!log.date.isBefore(widget.day)) continue;
      if (field.binding.read(log) case final num value) return value;
    }
    return null;
  }

  Widget _premenstrual(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: ListRow(
      title: 'Premenstrual check-in',
      leading: const AppSymbol('premenstrual_days', size: 44),
      showChevron: true,
      showDivider: false,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PremenstrualScreen()),
      ),
    ),
  );

  // ── Flow and periods ───────────────────────────────────────────────────────

  Widget _flow(DailyLog log, bool pregnant, bool wantsDetail) {
    final field = LoggingCatalog.field('flow')!;
    final day = widget.day;
    final period = widget.data.periodFor(day);
    final bleeding =
        (log.flow?.intensity ?? 0) > FlowIntensity.spotting.intensity;
    final question = _periodQuestion(log, pregnant);
    final canEnd =
        period != null &&
        period.endDate == null &&
        !pregnant &&
        question == null &&
        day.isAfter(dateOnly(period.startDate));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: log.flow == null ? 'Flow, not logged' : 'Flow',
          child: LogWrap(
            children: [
              for (final option in field.options)
                ItemPill(
                  key: ValueKey('log-option-flow-${option.label}'),
                  label: option.label,
                  symbol: logOptionSymbol(field, option),
                  tone: AppTone.rose,
                  exclusive: true,
                  selected: log.flow == option.value,
                  semanticHint: log.flow == option.value
                      ? 'Tap to clear'
                      : 'Tap to record',
                  onTap: () {
                    _edit('flow', [logOptionEdit(field, option, log)]);
                    // "None" may ask whether the period has ended.
                    if (option.value == FlowIntensity.none) _showQuestion();
                  },
                ),
            ],
          ),
        ),
        if (question != null)
          KeyedSubtree(key: _questionKey, child: question)
        else if (period != null || bleeding || wantsDetail)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (period != null)
                  Text(
                    'Period day '
                    '${calendarDaysBetween(period.startDate, day) + 1}',
                    style: AppTextStyles.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: PhaseColors.of(context).period.text),
                  ),
                Wrap(
                  spacing: AppSpacing.md,
                  children: [
                    if (canEnd)
                      LogLink(
                        key: const ValueKey('log-period-end'),
                        label: 'This was the last day',
                        onTap: () =>
                            _changePeriod(() => _tracker.endPeriod(day)),
                      ),
                    LogLink(
                      key: const ValueKey('log-bleeding-detail'),
                      label: 'Add bleeding detail',
                      onTap: () async {
                        await _autosave.flush();
                        if (mounted) {
                          await showBleedingDetailSheet(context, day: day);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// What logging bleeding, or none, leaves unclear about the period. Only
  /// one thing is asked at a time, and "no" is remembered for the day.
  Widget? _periodQuestion(DailyLog log, bool pregnant) {
    if (pregnant) return null;
    final day = widget.day;
    final offer = widget.offer;
    if (offer != null) {
      final starts = offer.kind == PeriodOfferKind.start;
      return _Question(
        text: starts
            ? day == ref.read(todayProvider)
                  ? 'Did your period start today?'
                  : 'Did a period start this day?'
            : 'Take this day out of your period?',
        yes: starts ? 'Yes, it started' : 'Take it out',
        no: starts ? 'No' : 'Keep it',
        onYes: () async {
          widget.onOfferAnswered();
          if (starts) {
            await recordPeriodStart(context, ref, day);
          } else {
            await _changePeriod(() => _tracker.setPeriodDay(day, false));
          }
        },
        onNo: widget.onOfferAnswered,
      );
    }
    if (log.flow != FlowIntensity.none || widget.keptOpen) return null;
    for (final period in widget.data.periods) {
      if (period.endDate != null) continue;
      final last = period.lastRecordedDay;
      final gap = calendarDaysBetween(last, day);
      if (gap < 1 || gap > 3) continue;
      return _Question(
        text: 'Has your period ended?',
        yes: 'Yes, on ${shortDate(last)}',
        no: 'Not yet',
        onYes: () => _changePeriod(() => _tracker.endPeriod(last)),
        onNo: widget.onKeepOpen,
      );
    }
    return null;
  }

  Future<void> _changePeriod(Future<PeriodChange> Function() change) async {
    final tracker = _tracker;
    try {
      final result = await change();
      if (mounted) showPeriodChangeToast(context, tracker, result);
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Could not save. Your records are unchanged.',
        kind: ToastKind.error,
      );
    }
  }

  // ── The foot ───────────────────────────────────────────────────────────────

  Widget _foot(int hiddenPrivate, bool hasEntry) {
    final off = _layout.hiddenKnown().length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hiddenPrivate > 0)
          _FootRow(
            key: const ValueKey('log-private-hidden'),
            icon: AppIcons.eyeOff,
            label: hiddenPrivate == 1
                ? '1 private section hidden'
                : '$hiddenPrivate private sections hidden',
            action: 'Show',
            onTap: () => ref.read(logPrivacyProvider.notifier).set(false),
          ),
        if (off > 0)
          _FootRow(
            key: const ValueKey('log-switched-off'),
            icon: AppIcons.sliders,
            label: off == 1
                ? '1 section switched off'
                : '$off sections switched off',
            action: 'Customise',
            onTap: () => showLogCustomiseSheet(context),
          ),
        if (hasEntry)
          Center(
            child: GlassButton(
              key: const ValueKey('log-delete'),
              label: 'Delete this day',
              icon: AppIcons.trash,
              kind: GlassButtonKind.destructiveGlass,
              compact: true,
              onPressed: _delete,
            ),
          ),
      ],
    );
  }

  Future<void> _delete() async {
    final day = widget.day;
    final tracker = _tracker;
    try {
      await _autosave.flush();
      final stored = ref
          .read(cycleTrackerControllerProvider)
          .valueOrNull
          ?.logFor(day);
      if (stored == null) return;
      await tracker.deleteLog(day);
      _autosave.clearUndo(day);
      if (!mounted) return;
      widget.onDeleted();
      showUndoToast(
        context,
        message: 'Entry deleted',
        // The deleted day comes back under anything recorded for it since,
        // which is newer and stays.
        onUndo: () => tracker.patchLog(
          day,
          (latest) => mergeLogEdits(
            base: DailyLog(date: day),
            edited: latest,
            latest: stored,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Could not delete this entry. It is still here.',
        kind: ToastKind.error,
      );
    }
  }

  Future<void> _removeTag(String tag) async {
    final tags = ref.read(customTagsProvider.notifier);
    await tags.remove(tag);
    if (!mounted) return;
    showUndoToast(
      context,
      message: '“$tag” removed. Days already logged keep it.',
      onUndo: () => tags.add(tag),
    );
  }

  // ── Getting around ─────────────────────────────────────────────────────────

  /// Marks the section at the top of the screen on the rail.
  void markSection() {
    if (!mounted || !_scroll.hasClients || _jumping) return;
    final position = _scroll.position;
    String? section;
    if (position.pixels >= position.maxScrollExtent - 1 &&
        position.maxScrollExtent > 0) {
      section = _pieces.lastWhere((piece) => piece.section != null).section;
    } else {
      for (final piece in _pieces) {
        if (piece.section == null) continue;
        final box = _keys[piece.id]?.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final top = RenderAbstractViewport.of(
          box,
        ).getOffsetToReveal(box, 0).offset;
        if (top > position.pixels + 72 && section != null) break;
        section = piece.section;
        if (top > position.pixels + 72) break;
      }
    }
    if (section != null) widget.active.value = section;
  }

  /// True while a tap on the rail is being carried out, which has already
  /// marked where it is going.
  bool _jumping = false;

  /// Brings [section] to the top of the page.
  Future<void> jumpTo(String section) async {
    final piece = _pieces.where((piece) => piece.section == section);
    if (piece.isEmpty) return;
    widget.active.value = section;
    // The first stop shows what is above it too.
    if (section == _pieces.firstWhere((p) => p.section != null).section) {
      await _run(() => _moveTo(0));
      return;
    }
    await _reveal(piece.first.id);
  }

  /// Scrolls to where a field is, for a search.
  Future<void> jumpToField(String fieldId) async {
    final number = logNumberFields.contains(fieldId);
    final piece = switch (fieldId) {
      _ when number => logNumbersSection,
      _ when _pieces.any((piece) => piece.id == fieldId) => fieldId,
      _ => logSectionOf(fieldId),
    };
    if (!_pieces.any((other) => other.id == piece)) {
      await jumpTo(logSectionOf(fieldId));
    } else {
      widget.active.value = logSectionOf(fieldId);
      await _reveal(piece);
    }
    if (number && mounted) _openNumber(LoggingCatalog.field(fieldId)!);
  }

  Future<void> _run(Future<void> Function() move) async {
    final jump = ++_jump;
    _jumping = true;
    try {
      await move();
    } finally {
      if (jump == _jump) _jumping = false;
    }
  }

  Future<void> _reveal(String pieceId) => _run(() async {
    final jump = _jump;
    // The list builds only what is near the screen. Head for where the card
    // should be, then correct as the cards on the way are laid out.
    for (var tries = 0; tries < 24; tries++) {
      if (!mounted || jump != _jump || !_scroll.hasClients) return;
      final exact = _offsetOf(pieceId);
      if (exact != null) {
        await _moveTo(exact);
        return;
      }
      if (tries == 0) {
        await _moveTo(_guess(pieceId), settle: false);
      } else {
        _scroll.jumpTo(
          _guess(pieceId).clamp(0, _scroll.position.maxScrollExtent),
        );
        await WidgetsBinding.instance.endOfFrame;
      }
    }
  });

  double? _offsetOf(String pieceId) {
    final box = _keys[pieceId]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset -
        AppSpacing.sm;
  }

  /// Where an unbuilt piece should be, reckoned from the nearest one that is
  /// laid out, by the options between them and how tall those have been so far.
  double _guess(String pieceId) {
    final target = _pieces.indexWhere((piece) => piece.id == pieceId);
    var measured = 0.0;
    var counted = 0;
    var from = 0;
    var offset = 0.0;
    for (final (i, piece) in _pieces.indexed) {
      final box = _keys[piece.id]?.currentContext?.findRenderObject();
      final at = _offsetOf(piece.id);
      if (box is! RenderBox || at == null) continue;
      measured += box.size.height;
      counted += piece.weight + 3;
      if ((i - target).abs() <= (from - target).abs()) {
        from = i;
        offset = at;
      }
    }
    final each = counted == 0 ? 24.0 : measured / counted;
    double between(int a, int b) =>
        _pieces.sublist(a, b).fold(0, (sum, p) => sum + (p.weight + 3) * each);
    return target >= from
        ? offset + between(from, target)
        : offset - between(target, from);
  }

  Future<void> _moveTo(double offset, {bool settle = true}) async {
    final position = _scroll.position;
    final target = offset.clamp(0.0, position.maxScrollExtent);
    if (Motion.of(context).reduced) {
      _scroll.jumpTo(target);
      if (!settle) await WidgetsBinding.instance.endOfFrame;
      return;
    }
    await _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: AppCurves.out,
    );
  }
}

// ─── Pieces ──────────────────────────────────────────────────────────────────

/// The way to log the day in words, beside the title of the first card: at the
/// top of the page, and taking no line of its own.
class _SayIt extends StatelessWidget {
  const _SayIt({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SpringPressable(
    key: const ValueKey('log-say'),
    onTap: onTap,
    growth: 4,
    semanticLabel: 'Say it in a sentence',
    semanticHint: 'Type or dictate how the day was',
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppSymbol('quick_words', size: 28),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Say it in a sentence',
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.accent.text),
          ),
        ),
        const SizedBox(width: 4),
        Icon(AppIcons.forward, size: 14, color: context.accent.text),
      ],
    ),
  );
}

/// Above the first category: what shows, and hiding the private ones before
/// someone looks over a shoulder.
class _Tools extends ConsumerWidget {
  const _Tools({required this.hasPrivate});

  final bool hasPrivate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(logPrivacyProvider);
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: AppSpacing.xs,
      children: [
        if (hasPrivate)
          _Tool(
            key: const ValueKey('log-private-toggle'),
            icon: hidden ? AppIcons.eye : AppIcons.eyeOff,
            label: hidden ? 'Show private' : 'Hide private',
            semanticHint: 'Fertility signs, intimacy, tests and notes',
            onTap: () => ref.read(logPrivacyProvider.notifier).set(!hidden),
          ),
        _Tool(
          key: const ValueKey('log-customise'),
          icon: AppIcons.sliders,
          label: 'Customise',
          semanticHint: 'Order sections or switch them off',
          onTap: () => showLogCustomiseSheet(context),
        ),
      ],
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({
    super.key,
    required this.icon,
    required this.label,
    required this.semanticHint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String semanticHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SpringPressable(
    onTap: onTap,
    growth: 4,
    semanticLabel: label,
    semanticHint: semanticHint,
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: context.accent.text),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.accent.text),
            ),
          ),
        ],
      ),
    ),
  );
}

/// As many pictures as fit on one line, whole, and how many more there are.
class _SymbolRow extends StatelessWidget {
  const _SymbolRow(this.symbols);
  final List<String> symbols;

  static const _size = 32.0;
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fit = ((constraints.maxWidth + _gap) / (_size + _gap)).floor();
      final shown = symbols.length <= fit ? symbols.length : fit - 1;
      return Row(
        children: [
          for (final symbol in symbols.take(shown))
            Padding(
              padding: const EdgeInsetsDirectional.only(end: _gap),
              child: AppSymbol(symbol, size: _size),
            ),
          if (shown < symbols.length)
            Text(
              '+${symbols.length - shown}',
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.2),
              style: logNoteStyle(context),
            ),
        ],
      );
    },
  );
}

/// A question answered in place, with two plain buttons.
class _Question extends StatelessWidget {
  const _Question({
    required this.text,
    required this.yes,
    required this.no,
    required this.onYes,
    required this.onNo,
  });

  final String text;
  final String yes;
  final String no;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    explicitChildNodes: true,
    child: Padding(
      key: const ValueKey('log-period-question'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              GlassButton(
                label: yes,
                kind: GlassButtonKind.tonal,
                onPressed: onYes,
              ),
              TextButton(onPressed: onNo, child: Text(no)),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A quiet line under the sections: what is not shown, and how to get it back.
class _FootRow extends StatelessWidget {
  const _FootRow({
    super.key,
    required this.icon,
    required this.label,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: '$label. $action',
    excludeChildSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Builder(
          builder: (context) {
            final words = Text(label, style: logNoteStyle(context));
            final link = Text(
              action,
              style: AppTextStyles.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.accent.text),
            );
            // With large text the action goes under the words, so neither is
            // squeezed to a letter a line.
            final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4;
            return Row(
              children: [
                Icon(icon, size: 16, color: context.mutedColor),
                const SizedBox(width: AppSpacing.sm),
                if (large)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [words, link],
                      ),
                    ),
                  )
                else ...[
                  Expanded(child: words),
                  const SizedBox(width: AppSpacing.sm),
                  link,
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}
