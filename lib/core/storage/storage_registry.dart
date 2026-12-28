/// What a stored key may be used for. Every `cc.` and `cyclecare.` key in the
/// app has to be listed in [storageRegistry]; a test reads the source and
/// fails when one is missing, so a new store cannot be left out of backups or
/// slip a secret into one.
enum StorageKind {
  /// The person's own records and choices. Goes into a backup.
  backup,

  /// Belongs to this phone: caches, partner links, reminders already asked.
  deviceOnly,

  /// PIN, keys and credentials. Never leaves the phone, never in a backup.
  secret,
}

/// How two copies of a store become one when a backup is merged. Where both
/// sides have the same record, the one on this phone always wins.
enum MergeRule {
  /// Use the backup's value only when this phone has none.
  keepMine,

  /// JSON list of maps, matched by `id`.
  rowsById,

  /// JSON map whose [StorageKey.rowsField] is a list of maps with an `id`.
  nestedRowsById,

  /// String list of JSON maps, matched by `id`.
  encodedRowsById,

  /// String list treated as a set.
  textSet,

  /// JSON map; missing entries are added.
  mapEntries,

  /// Period records: skipped when one on this phone covers the same days.
  periods,

  /// Daily logs: one per calendar day.
  days,
}

class StorageKey {
  const StorageKey(
    this.key,
    this.kind, {
    this.label,
    this.merge = MergeRule.keepMine,
    this.json = false,
    this.rowsField,
    this.survivesErase = false,
  });

  final String key;
  final StorageKind kind;

  /// Named in the restore preview. Null for plain settings, which are shown
  /// together as "Settings".
  final String? label;
  final MergeRule merge;

  /// The value is JSON text, so a restore refuses it when it does not parse.
  final bool json;
  final String? rowsField;

  /// Kept when everything is erased. Only for something that holds no record
  /// and is needed to finish the erase, such as the anonymous identity whose
  /// data on the partner server still has to be deleted.
  final bool survivesErase;
}

const String periodsKey = 'cyclecare.periods.v1';
const String dailyLogsKey = 'cyclecare.daily_logs.v1';
const String cyclePreferencesKey = 'cyclecare.preferences.v1';

const List<StorageKey> storageRegistry = [
  // Cycle records
  StorageKey(periodsKey, StorageKind.backup,
      label: 'Periods', merge: MergeRule.periods, json: true),
  StorageKey(dailyLogsKey, StorageKind.backup,
      label: 'Daily logs', merge: MergeRule.days, json: true),
  StorageKey(cyclePreferencesKey, StorageKind.backup,
      label: 'Cycle settings', json: true),
  StorageKey('cyclecare.custom_tags.v1', StorageKind.backup,
      label: 'Your own tags', merge: MergeRule.textSet),
  StorageKey('cyclecare.log_layout.v1', StorageKind.backup, json: true),
  StorageKey('cc.life.postpartum_since', StorageKind.backup,
      label: 'Birth or loss'),
  StorageKey('cc.life.postpartum_birth', StorageKind.backup),
  StorageKey('cc.life.hormones_from', StorageKind.backup),
  StorageKey('cc.life.hormones_until', StorageKind.backup),
  StorageKey('cc.log.favourites.v1', StorageKind.backup,
      merge: MergeRule.textSet),
  StorageKey('cc.log.hide_private.v1', StorageKind.backup),
  StorageKey('cc.log.strength_taught.v1', StorageKind.backup),
  StorageKey('cc.tracking.quarantine.v1', StorageKind.backup),
  StorageKey('cc.tracking.period_merges.v1', StorageKind.backup),
  StorageKey('cc.import.last_undo.v1', StorageKind.backup, json: true),

  // Health
  StorageKey('cyclecare.pain_entries.v1', StorageKind.backup,
      label: 'Pain diary', merge: MergeRule.encodedRowsById),
  StorageKey('cyclecare.health_conditions.v1', StorageKind.backup,
      label: 'Conditions', merge: MergeRule.textSet),
  StorageKey('cc.health.premenstrual.v1', StorageKind.backup,
      label: 'Premenstrual check-ins', merge: MergeRule.mapEntries, json: true),
  StorageKey('cc.health.help_region', StorageKind.backup),
  StorageKey('cc.health.medicines.v1', StorageKind.backup,
      label: 'Medicines',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'medicines'),
  StorageKey('cc.health.medicine_days.v1', StorageKind.backup,
      label: 'Days medicines were taken',
      merge: MergeRule.mapEntries,
      json: true),
  StorageKey('cc.period_care.products.v1', StorageKind.backup,
      label: 'Period products',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'wears'),
  StorageKey('cc.period_care.pain_map.v1', StorageKind.backup,
      label: 'Pain map',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'maps'),

  // Contraception
  StorageKey('cc.bc.method', StorageKind.backup, label: 'Contraception'),
  StorageKey('cc.bc.streak', StorageKind.backup),
  StorageKey('cc.bc.lastTaken', StorageKind.backup),
  StorageKey('cyclecare.birth_control.checkins.v1', StorageKind.backup,
      label: 'Pill check-ins', merge: MergeRule.mapEntries, json: true),
  StorageKey('cyclecare.birth_control.pack_layout.v1', StorageKind.backup),
  StorageKey('cyclecare.birth_control.pack_start.v1', StorageKind.backup),
  StorageKey('cc.bc.schedules.v1', StorageKind.backup, json: true),

  // Pregnancy
  StorageKey('cc.preg.active', StorageKind.backup),
  StorageKey('cc.preg.dueDate', StorageKind.backup, label: 'Due date'),
  StorageKey('cc.preg.kicks', StorageKind.backup),
  StorageKey('cc.preg.kickSession', StorageKind.backup),
  StorageKey('cyclecare.pregnancy_appointments.v1', StorageKind.backup,
      label: 'Appointments', merge: MergeRule.rowsById, json: true),
  StorageKey('cyclecare.pregnancy_contractions', StorageKind.backup,
      label: 'Contractions',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'contractions'),
  StorageKey('cc.preg.dating', StorageKind.backup),
  StorageKey('cc.preg.datingDate', StorageKind.backup),
  StorageKey('cc.preg.previousGoal', StorageKind.backup),
  StorageKey('cc.preg.ended', StorageKind.backup),
  StorageKey('cc.preg.movement.v1', StorageKind.backup,
      label: 'Movement notes',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'notes'),
  StorageKey('cc.preg.lists.v1', StorageKind.backup,
      label: 'Own list items',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'added'),
  StorageKey('cc.postpartum.records.v1', StorageKind.backup,
      label: 'Postpartum notes',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'notes'),

  // Life stage tools (lib/features/stages)
  StorageKey('cc.stages.movements.v1', StorageKind.backup,
      label: 'Movement sessions', merge: MergeRule.nestedRowsById, json: true, rowsField: 'sessions'),
  StorageKey('cc.stages.antenatal.v1', StorageKind.backup, json: true),
  StorageKey('cc.stages.first_period.v1', StorageKind.backup, json: true),
  StorageKey('cc.stages.feeds.v1', StorageKind.backup,
      label: 'Feeds', merge: MergeRule.nestedRowsById, json: true, rowsField: 'feeds'),
  StorageKey('cc.stages.nappies.v1', StorageKind.backup,
      label: 'Nappies', merge: MergeRule.nestedRowsById, json: true, rowsField: 'nappies'),
  StorageKey('cc.stages.recovery.v1', StorageKind.backup,
      label: 'Recovery checks', merge: MergeRule.nestedRowsById, json: true, rowsField: 'checks'),

  // Trying to conceive, perimenopause
  StorageKey('cc.conceive.v1', StorageKind.backup, json: true),
  StorageKey('cc.peri.flushes.v1', StorageKind.backup,
      label: 'Hot flushes',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'flushes'),

  // Reminders, companion, reading
  StorageKey('cyclecare.reminders.v1', StorageKind.backup,
      label: 'Reminders', json: true),
  StorageKey('cc.reminders.settings.v1', StorageKind.backup, json: true),
  StorageKey('cc.reminders.done.v1', StorageKind.backup, json: true),
  StorageKey('cc.reminders.one_time.v1', StorageKind.backup, json: true),
  // What was put in the calendar, so a new file updates it. Web version only.
  StorageKey('cc.reminders.calendar.v1', StorageKind.backup, json: true),
  StorageKey('cc.companion.enabled', StorageKind.backup),
  StorageKey('cc.companion.v2', StorageKind.backup,
      label: 'Companion', json: true),
  // The version before it, kept for one release so an older app still opens.
  StorageKey('cc.pet.v1', StorageKind.backup, json: true),
  StorageKey('cyclecare.education_bookmarks.v1', StorageKind.backup,
      label: 'Saved articles', merge: MergeRule.textSet),
  StorageKey('cyclecare.education_read.v1', StorageKind.backup,
      merge: MergeRule.textSet),
  StorageKey('cc.relax.mix.v1', StorageKind.backup, json: true),
  StorageKey('cc.courses.progress.v1', StorageKind.backup,
      label: 'Courses', merge: MergeRule.mapEntries, json: true),

  // Together, for two people on this phone (lib/features/together)
  StorageKey('cc.us.v1', StorageKind.backup,
      label: 'Together',
      merge: MergeRule.nestedRowsById,
      json: true,
      rowsField: 'rows'),

  // Read from Health Connect, and where each value came from
  StorageKey('cc.health_connect.records.v1', StorageKind.backup,
      label: 'Read from Health Connect',
      merge: MergeRule.mapEntries,
      json: true),
  StorageKey('cc.health_connect.marks.v1', StorageKind.backup,
      merge: MergeRule.mapEntries, json: true),
  StorageKey('cc.health_connect.steps.v1', StorageKind.backup,
      label: 'Steps', merge: MergeRule.mapEntries, json: true),

  // Settings
  StorageKey('cc.palette', StorageKind.backup),
  StorageKey('cc.dark', StorageKind.backup),
  StorageKey('cc.theme_mode', StorageKind.backup),
  StorageKey('cc.motion', StorageKind.backup),
  StorageKey('cc.privacy', StorageKind.backup),
  StorageKey('cc.haptics', StorageKind.backup),
  StorageKey('cc.week_start', StorageKind.backup),
  StorageKey('cc.show_fertile', StorageKind.backup),
  StorageKey('cc.show_ovulation', StorageKind.backup),
  StorageKey('cc.reduce_transparency', StorageKind.backup),
  StorageKey('cc.hydration_goal_ml', StorageKind.backup),
  StorageKey('cc.deviation_notices', StorageKind.backup),
  StorageKey('cc.predict_periods', StorageKind.backup),
  StorageKey('cc.home_widget.discreet', StorageKind.backup),
  StorageKey('cc.unit.temperature', StorageKind.backup),
  StorageKey('cc.unit.weight', StorageKind.backup),
  StorageKey('cc.unit.volume', StorageKind.backup),

  // This phone only
  // Chosen and measured for this phone, so another phone starts afresh.
  StorageKey('cc.glass_quality', StorageKind.deviceOnly),
  StorageKey('cc.glass_measured', StorageKind.deviceOnly),
  StorageKey('cc.feature-tour.v1', StorageKind.deviceOnly),
  StorageKey('cc.tips.v1', StorageKind.deviceOnly),
  StorageKey('cc.stories.read.v1', StorageKind.deviceOnly),
  StorageKey('cc.companion.corrupt', StorageKind.deviceOnly),
  // A restored file must never start reading or writing by itself.
  StorageKey('cc.health_connect.settings.v1', StorageKind.deviceOnly),
  StorageKey('cc.tracking.estimate.v1', StorageKind.deviceOnly),
  StorageKey('cc.tracking.not_yet.v1', StorageKind.deviceOnly),
  StorageKey('cc.health.advice_dismissed', StorageKind.deviceOnly),
  StorageKey('cc.reminders.scheduled.v1', StorageKind.deviceOnly),
  StorageKey('cyclecare.notifications.asked.v1', StorageKind.deviceOnly),
  StorageKey('cyclecare.notifications.stable_ids.v1', StorageKind.deviceOnly),
  StorageKey('cyclecare.lock_enabled', StorageKind.deviceOnly),
  StorageKey('cyclecare.lock_type', StorageKind.deviceOnly),
  StorageKey('cc.lock.grace_seconds', StorageKind.deviceOnly),
  StorageKey('cc.lock.device_reset', StorageKind.deviceOnly),
  StorageKey('cc.backup.last_at', StorageKind.deviceOnly),
  StorageKey('cc.backup.snoozed_until', StorageKind.deviceOnly),
  StorageKey('cc.restore.safety.v1', StorageKind.deviceOnly),

  // Web version, in the page's own storage because they are read before the
  // app starts: light or dark, and which servers the page may talk to.
  StorageKey('cyclecare.look', StorageKind.deviceOnly),
  StorageKey('cyclecare.hosts', StorageKind.deviceOnly),

  // Partner sharing. What is shared, and with whom, is decided again on a new
  // phone: a restored file must never switch sharing on.
  StorageKey('cc.partner.inbox.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.about_notes.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.together_settled.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.links.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.look_around.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.pending.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.reminder.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.remote_cache.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.server.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.space.v1', StorageKind.deviceOnly),
  StorageKey('cc.partner.share_settings.v2', StorageKind.deviceOnly),
  StorageKey('cc.partner.start_as_partner', StorageKind.deviceOnly),
  StorageKey('cc.partner.uploads_paused.v1', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.saved_codes', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.fertile', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.mood', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.next_period', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.note', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.ovulation', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.pain', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.phase', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.pms', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.symptoms', StorageKind.deviceOnly),
  StorageKey('cyclecare.partner.tip', StorageKind.deviceOnly),

  // Secure storage
  StorageKey('cc.store.key.v1', StorageKind.secret),
  StorageKey('cyclecare.pin', StorageKind.secret),
  StorageKey('cc.lock.attempts.v1', StorageKind.secret),
  StorageKey('cc.partner.session.v1', StorageKind.secret),
  StorageKey('cc.partner.session.v2', StorageKind.secret),
  StorageKey('cc.partner.secrets.v1', StorageKind.secret),
  StorageKey('cc.partner.erase_later.v1', StorageKind.secret,
      survivesErase: true),
  StorageKey('cc.assistant.connection.v1', StorageKind.secret),
];

final Map<String, StorageKey> storageKeys = {
  for (final entry in storageRegistry) entry.key: entry,
};

/// The stores a full backup contains, in the order a preview lists them.
final List<StorageKey> backupKeys = [
  for (final entry in storageRegistry)
    if (entry.kind == StorageKind.backup) entry,
];
