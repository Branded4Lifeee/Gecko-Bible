import '../device/device.dart';

/// The older translations not offered in the United Kingdom while permission is
/// sought, by name. When it is given, take the entry out.
const ukHeldTranslations = {
  // The King James: rights in the United Kingdom are vested in the Crown.
  'kjv',
};

// The United Kingdom, with Guernsey, Jersey and the Isle of Man.
const _countries = {'gb', 'uk', 'gg', 'je', 'im'};
const _zones = {
  'Europe/London',
  'Europe/Belfast',
  'Europe/Guernsey',
  'Europe/Jersey',
  'Europe/Isle_of_Man',
  'GB',
  'GB-Eire',
};

/// Whether the phone gives any sign of being in the United Kingdom: the country
/// of the mobile network or the SIM, or the time zone. A phone with neither a
/// network nor a SIM is also judged by its language region.
bool seemsInUk(Map<String, String> signs) {
  bool british(String? code) => _countries.contains(code?.toLowerCase());
  final network = signs['network'] ?? '';
  final sim = signs['sim'] ?? '';
  return british(network) ||
      british(sim) ||
      _zones.contains(signs['zone']) ||
      (network.isEmpty && sim.isEmpty && british(signs['locale']));
}

/// Asks the phone where it is. Nothing is sent anywhere. A phone that cannot
/// say is treated as though it were in the United Kingdom.
Future<bool> phoneSeemsInUk(Device device) async {
  try {
    return seemsInUk(await device.region());
  } on Exception {
    return true;
  }
}
