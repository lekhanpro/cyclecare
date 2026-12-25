/// A phone number someone can choose to call.
class HelpNumber {
  const HelpNumber(this.label, this.number, this.source, {this.note});

  final String label;

  /// As the service prints it. [dialable] strips everything a dialler cannot
  /// use.
  final String number;

  /// The official page this number was read on, on [helpLinesChecked].
  final String source;
  final String? note;

  String get dialable => number.replaceAll(RegExp(r'[^0-9+]'), '');
}

/// Numbers for one country.
///
/// Only numbers read on an official page are listed. A missing [health] or
/// [crisis] line means "not checked", and the sheet says where to look
/// instead of guessing.
class HelpRegion {
  const HelpRegion({
    required this.code,
    required this.name,
    this.emergency,
    this.health,
    this.crisis,
  });

  /// ISO 3166-1 alpha-2, 'EU112' for the shared European entry, or 'OTHER'.
  final String code;
  final String name;
  final HelpNumber? emergency;
  final HelpNumber? health;
  final HelpNumber? crisis;

  List<HelpNumber> get numbers => [?emergency, ?health, ?crisis];
}

/// When every number below was last checked against its source.
final DateTime helpLinesChecked = DateTime(2026, 12, 25);

/// Finds crisis lines by country. Used wherever no line has been checked.
const String findAHelplineUrl = 'https://findahelpline.com';

const HelpRegion helpRegionOther = HelpRegion(
  code: 'OTHER',
  name: 'Another country',
);

const _eu112 = 'https://digital-strategy.ec.europa.eu/en/policies/112';

const List<HelpRegion> helpRegions = [
  HelpRegion(
    code: 'AU',
    name: 'Australia',
    emergency: HelpNumber(
      'Emergency',
      '000',
      'https://www.healthdirect.gov.au/',
    ),
    health: HelpNumber(
      'healthdirect',
      '1800 022 222',
      'https://www.healthdirect.gov.au/',
      note: 'Health advice, 24 hours',
    ),
    crisis: HelpNumber('Lifeline', '13 11 14', 'https://www.lifeline.org.au/'),
  ),
  HelpRegion(
    code: 'CA',
    name: 'Canada',
    emergency: HelpNumber('Emergency', '911', 'https://988.ca/'),
    health: HelpNumber(
      'Health line',
      '811',
      'https://www.cda-amc.ca/sites/default/files/attachments/2023-10/'
          'canadian_telephone_triage_programs_infographic.pdf',
      note: 'Works in most provinces and territories',
    ),
    crisis: HelpNumber(
      'Suicide Crisis Helpline',
      '988',
      'https://988.ca/',
      note: 'Call or text, 24 hours',
    ),
  ),
  HelpRegion(
    code: 'EU112',
    name: 'European Union',
    emergency: HelpNumber(
      'Emergency',
      '112',
      _eu112,
      note: 'Free in every EU country',
    ),
  ),
  HelpRegion(
    code: 'IN',
    name: 'India',
    emergency: HelpNumber('Emergency', '112', 'https://112.gov.in/about'),
    crisis: HelpNumber(
      'Tele-MANAS',
      '14416',
      'https://pib.gov.in/PressReleasePage.aspx?PRID=1866498',
      note: 'Mental health support, free, 24 hours',
    ),
  ),
  HelpRegion(
    code: 'IE',
    name: 'Ireland',
    emergency: HelpNumber(
      'Emergency',
      '112',
      'https://www2.hse.ie/mental-health/services-support/get-urgent-help/',
      note: '999 also works',
    ),
    health: HelpNumber(
      'HSELive',
      '1800 700 700',
      'https://www2.hse.ie/mental-health/services-support/get-urgent-help/',
      note: 'Weekdays 8am to 8pm, Saturday 9am to 5pm',
    ),
    crisis: HelpNumber(
      'Samaritans',
      '116 123',
      'https://www2.hse.ie/mental-health/services-support/get-urgent-help/',
      note: 'Free, 24 hours',
    ),
  ),
  HelpRegion(
    code: 'GB',
    name: 'United Kingdom',
    emergency: HelpNumber('Emergency', '999', _nhsUrgent),
    health: HelpNumber(
      'NHS 111',
      '111',
      _nhsUrgent,
      note: 'Urgent health and mental health advice',
    ),
    crisis: HelpNumber('Samaritans', '116 123', _nhsUrgent),
  ),
  HelpRegion(
    code: 'US',
    name: 'United States',
    emergency: HelpNumber(
      'Emergency',
      '911',
      'https://www.cdc.gov/stroke/signs-symptoms/index.html',
    ),
    crisis: HelpNumber(
      '988 Lifeline',
      '988',
      'https://988lifeline.org/',
      note: 'Call or text, 24 hours',
    ),
  ),
  helpRegionOther,
];

const _nhsUrgent =
    'https://www.nhs.uk/nhs-services/mental-health-services/'
    'where-to-get-urgent-help-for-mental-health/';

/// EU members without an entry of their own share the 112 entry.
const _euMembers = {
  'AT', 'BE', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', //
  'HU', 'IT', 'LV', 'LT', 'LU', 'MT', 'NL', 'PL', 'PT', 'RO', 'SK', 'SI',
  'ES', 'SE',
};

/// The entry for a stored region code or a phone's country code.
HelpRegion helpRegionFor(String? code) {
  final upper = code?.toUpperCase();
  for (final region in helpRegions) {
    if (region.code == upper) return region;
  }
  if (_euMembers.contains(upper)) return helpRegionFor('EU112');
  return helpRegionOther;
}
