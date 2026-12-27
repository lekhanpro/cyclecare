import '../../health/domain/help_lines.dart';

// Domestic abuse lines for the countries in [helpRegions].
//
// Each number was read by hand on the page in its `source`: a government or
// national health service, or the national service itself. A country is left out
// where no national line could be confirmed that way, and the page then leads to
// findahelpline.com, as it does for every other country.
//
// Left out: the European Union (116 016 is not answered in every member state,
// and no official list of those that do could be opened).

/// When every number below was last read on its source.
final DateTime abuseLinesChecked = DateTime(2026, 12, 26);

const _govUk = 'https://www.gov.uk/guidance/domestic-abuse-how-to-get-help';
const _nhs = 'https://www.nhs.uk/live-well/getting-help-for-domestic-violence/';
const _govIe =
    'https://www.gov.ie/en/department-of-justice-home-affairs-and-migration/'
    'publications/information-for-survivors-of-domestic-violence/';
const _ncw = 'https://www.ncw.gov.in/other-useful-helplines/';

const Map<String, List<HelpNumber>> _lines = {
  'AU': [
    HelpNumber(
      '1800RESPECT',
      '1800 737 732',
      'https://www.1800respect.org.au/',
      note: 'For anyone, 24 hours. Or text 0458 737 732.',
    ),
  ],
  'GB': [
    HelpNumber(
      'England: National Domestic Abuse Helpline',
      '0808 2000 247',
      _govUk,
      note: 'Free, 24 hours',
    ),
    HelpNumber(
      'Scotland: Domestic Abuse and Forced Marriage Helpline',
      '0800 027 1234',
      _govUk,
    ),
    HelpNumber(
      'Wales: Live Fear Free',
      '0808 80 10 100',
      _govUk,
      note: '24 hours',
    ),
    HelpNumber(
      'Northern Ireland: Domestic and Sexual Abuse Helpline',
      '0808 802 1414',
      _govUk,
    ),
    HelpNumber(
      'Men’s Advice Line',
      '0808 801 0327',
      _govUk,
      note: 'For men, in the whole UK, on weekdays',
    ),
    HelpNumber('Galop', '0800 999 5428', _nhs, note: 'For LGBT+ people'),
  ],
  'IE': [
    HelpNumber(
      'Women’s Aid',
      '1800 341 900',
      _govIe,
      note: 'For women, free, 24 hours',
    ),
    HelpNumber('Male Advice Line', '1800 816 588', _govIe, note: 'For men'),
  ],
  'IN': [
    HelpNumber(
      'National Commission for Women',
      '14490',
      _ncw,
      note: 'For women, 24 hours',
    ),
    HelpNumber('National Women Helpline', '181', _ncw, note: 'For women'),
  ],
  'US': [
    HelpNumber(
      'National Domestic Violence Hotline',
      '1-800-799-7233',
      'https://www.thehotline.org/',
      note: '24 hours. Or text START to 88788.',
    ),
  ],
};

/// The lines for [region]. Empty where none was confirmed.
List<HelpNumber> abuseLinesFor(HelpRegion region) =>
    _lines[region.code] ?? const [];

/// Canada has no single line. Its government lists one for each province and
/// territory on this page.
const _canada =
    'https://www.canada.ca/en/public-health/services/health-promotion/'
    'stop-family-violence/services.html';

/// An official page that lists local lines, where there is no national one.
String? abuseLinePageFor(HelpRegion region) =>
    region.code == 'CA' ? _canada : null;
