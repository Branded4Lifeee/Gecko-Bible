/// A crisis line for one country. Each number was read from the service's own
/// or a government page; notes/HELPLINES.md records where and when.
class Helpline {
  const Helpline(this.region, this.country, this.service, this.number);

  /// The country code a phone reports.
  final String region;
  final String country;
  final String service;
  final String number;

  Uri get dial => Uri(scheme: 'tel', path: number.replaceAll(' ', ''));
}

const helplines = [
  Helpline('AU', 'Australia', 'Lifeline', '13 11 14'),
  Helpline('CA', 'Canada', 'Suicide Crisis Helpline', '988'),
  Helpline('IN', 'India', 'Tele-MANAS', '14416'),
  Helpline('IE', 'Ireland', 'Samaritans', '116 123'),
  Helpline('NZ', 'New Zealand', '1737, Need to talk?', '1737'),
  Helpline('SG', 'Singapore', 'Samaritans of Singapore', '1767'),
  Helpline(
    'ZA',
    'South Africa',
    'SADAG Suicide Crisis Helpline',
    '0800 567 567',
  ),
  Helpline('GB', 'United Kingdom', 'Samaritans', '116 123'),
  Helpline('US', 'United States', 'Suicide & Crisis Lifeline', '988'),
];

/// A directory covering many more countries, kept by others.
final helplineDirectory = Uri.https('findahelpline.com', '/');

Helpline? helplineFor(String? region) =>
    helplines.where((line) => line.region == region).firstOrNull;
