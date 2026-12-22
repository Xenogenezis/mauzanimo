import 'geo_utils.dart';

/// The nine districts of Mauritius plus Rodrigues, stored as these keys in
/// the `district` field of pets and lost & found posts. Labels come from
/// AppStrings ('district_<key>'). firestore.rules (districtOk) mirrors the list.
const List<String> kDistricts = [
  'port_louis',
  'pamplemousses',
  'riviere_du_rempart',
  'flacq',
  'grand_port',
  'savanne',
  'black_river',
  'plaines_wilhems',
  'moka',
  'rodrigues',
];

bool isDistrict(String? key) => key != null && kDistricts.contains(key);

/// Towns and villages (lower case, no accents) and the district they are in.
/// Used to place posts that were written before the district field existed,
/// and to suggest a district from the location the user typed.
const Map<String, String> _places = {
  // Port Louis
  'port louis': 'port_louis', 'plaine verte': 'port_louis', 'roche bois': 'port_louis',
  'cassis': 'port_louis', 'sainte croix': 'port_louis', 'ste croix': 'port_louis',
  'vallee pitot': 'port_louis', 'tranquebar': 'port_louis', 'caudan': 'port_louis',
  'cite la cure': 'port_louis', 'champ de mars': 'port_louis', 'vallee des pretres': 'port_louis',
  // Pamplemousses
  'pamplemousses': 'pamplemousses', 'triolet': 'pamplemousses', 'terre rouge': 'pamplemousses',
  'baie du tombeau': 'pamplemousses', 'arsenal': 'pamplemousses', 'balaclava': 'pamplemousses',
  'pointe aux piments': 'pamplemousses', 'trou aux biches': 'pamplemousses',
  'mont choisy': 'pamplemousses', 'le hochet': 'pamplemousses', 'calebasses': 'pamplemousses',
  'long mountain': 'pamplemousses', 'creve coeur': 'pamplemousses',
  'morcellement st andre': 'pamplemousses', 'plaine des papayes': 'pamplemousses',
  // Riviere du Rempart
  'riviere du rempart': 'riviere_du_rempart', 'grand baie': 'riviere_du_rempart',
  'pereybere': 'riviere_du_rempart', 'cap malheureux': 'riviere_du_rempart',
  'goodlands': 'riviere_du_rempart', 'grand gaube': 'riviere_du_rempart',
  'poudre d or': 'riviere_du_rempart', 'roche terre': 'riviere_du_rempart',
  'mapou': 'riviere_du_rempart', 'calodyne': 'riviere_du_rempart',
  'petit raffray': 'riviere_du_rempart',
  'amaury': 'riviere_du_rempart', 'cottage': 'riviere_du_rempart',
  'roches noires': 'riviere_du_rempart', 'belle vue maurel': 'riviere_du_rempart',
  // Flacq
  'flacq': 'flacq', 'belle mare': 'flacq', 'lalmatie': 'flacq', 'bon accueil': 'flacq',
  'quatre cocos': 'flacq', 'trou d eau douce': 'flacq', 'palmar': 'flacq',
  'camp de masque': 'flacq', 'brisee verdiere': 'flacq', 'saint julien': 'flacq',
  'st julien': 'flacq', 'olivia': 'flacq', 'lallmatie': 'flacq', 'ile aux cerfs': 'flacq',
  'grande riviere sud est': 'flacq', 'bel air riviere seche': 'flacq',
  // Grand Port
  'grand port': 'grand_port', 'mahebourg': 'grand_port', 'plaine magnien': 'grand_port',
  'rose belle': 'grand_port', 'new grove': 'grand_port', 'blue bay': 'grand_port',
  'beau vallon': 'grand_port', 'mare d albert': 'grand_port', 'nouvelle france': 'grand_port',
  'union park': 'grand_port', 'cluny': 'grand_port', 'bambous virieux': 'grand_port',
  'pointe d esny': 'grand_port', 'ferney': 'grand_port',
  // Savanne
  'savanne': 'savanne', 'souillac': 'savanne', 'surinam': 'savanne',
  'chemin grenier': 'savanne', 'riviere des anguilles': 'savanne', 'bel ombre': 'savanne',
  'baie du cap': 'savanne', 'st aubin': 'savanne', 'saint aubin': 'savanne',
  'l escalier': 'savanne', 'britannia': 'savanne', 'grand bois': 'savanne',
  'grand bassin': 'savanne',
  // Black River
  'black river': 'black_river', 'riviere noire': 'black_river', 'flic en flac': 'black_river',
  'tamarin': 'black_river', 'la gaulette': 'black_river', 'le morne': 'black_river',
  'bambous': 'black_river', 'albion': 'black_river', 'cascavelle': 'black_river',
  'wolmar': 'black_river', 'petite riviere': 'black_river', 'case noyale': 'black_river',
  'chamarel': 'black_river', 'la preneuse': 'black_river', 'grande riviere noire': 'black_river',
  // Plaines Wilhems
  'plaines wilhems': 'plaines_wilhems', 'curepipe': 'plaines_wilhems',
  'quatre bornes': 'plaines_wilhems', 'rose hill': 'plaines_wilhems',
  'beau bassin': 'plaines_wilhems', 'vacoas': 'plaines_wilhems', 'phoenix': 'plaines_wilhems',
  'floreal': 'plaines_wilhems', 'coromandel': 'plaines_wilhems', 'ebene': 'plaines_wilhems',
  'highlands': 'plaines_wilhems', 'la marie': 'plaines_wilhems', 'glen park': 'plaines_wilhems',
  'sodnac': 'plaines_wilhems', 'palma': 'plaines_wilhems', 'trianon': 'plaines_wilhems',
  'belle rose': 'plaines_wilhems', 'petit camp': 'plaines_wilhems',
  'henrietta': 'plaines_wilhems', 'forest side': 'plaines_wilhems',
  // Moka
  'moka': 'moka', 'saint pierre': 'moka', 'st pierre': 'moka', 'quartier militaire': 'moka',
  'montagne blanche': 'moka', 'verdun': 'moka', 'nouvelle decouverte': 'moka',
  'dagotiere': 'moka', 'la laura': 'moka', 'reduit': 'moka', 'helvetia': 'moka',
  'alma': 'moka', 'l avenir': 'moka', 'melrose': 'moka', 'providence': 'moka',
  'camp thorel': 'moka', 'bois cheri': 'moka',
  // Rodrigues
  'rodrigues': 'rodrigues', 'port mathurin': 'rodrigues',
};

/// Rough centre of each district, for posts that have a map pin but no
/// recognisable place name. Good enough to pick a district, not to draw one.
const Map<String, (double, double)> _centres = {
  'port_louis': (-20.165, 57.505),
  'pamplemousses': (-20.095, 57.575),
  'riviere_du_rempart': (-20.045, 57.655),
  'flacq': (-20.205, 57.715),
  'grand_port': (-20.385, 57.650),
  'savanne': (-20.465, 57.485),
  'black_river': (-20.360, 57.395),
  'plaines_wilhems': (-20.300, 57.505),
  'moka': (-20.225, 57.585),
  'rodrigues': (-19.700, 63.420),
};

final List<String> _placesByLength = _places.keys.toList()
  ..sort((a, b) => b.length.compareTo(a.length));

String _normalise(String s) {
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c',
  };
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(accents[ch] ?? ch);
  }
  // Hyphens, apostrophes and punctuation become spaces: "Flic-en-Flac" and
  // "Poudre d'Or" match "flic en flac" and "poudre d or".
  return ' ${b.toString().replaceAll(RegExp(r"[^a-z0-9]+"), ' ').trim()} ';
}

/// District named or implied by a free-text location ("Grand Baie",
/// "Quatre-Bornes", "Rose Hill, Plaines Wilhems"), or null.
/// Longer names are tried first, so "Beau Bassin" or "Grande Riviere Sud Est"
/// match as a whole before any shorter name inside them.
String? districtFromText(String? text) {
  if (text == null || text.trim().isEmpty) return null;
  final norm = _normalise(text);
  for (final place in _placesByLength) {
    if (norm.contains(' $place ')) return _places[place];
  }
  return null;
}

/// Place names that are also ordinary words or pet names ("Olivia is 2"),
/// trusted in running text only after a word like "in" or "dans".
const Set<String> _ambiguousPlaces = {
  'olivia', 'alma', 'phoenix', 'providence', 'cottage', 'palma', 'verdun',
  'albion', 'melrose', 'arsenal', 'britannia', 'highlands', 'helvetia',
  'amaury', 'ferney', 'cluny', 'surinam',
};

final RegExp _placeLeadIn = RegExp(
    r'(?: in| at| near| around| to| dans| a| pres de| region| cote| location| lieu| kot| dan| laba)$');

const Set<String> _smallWords = {'du', 'de', 'des', 'd', 'l', 'la', 'le', 'en', 'aux', 'au', 'sur'};

/// The first known town or village mentioned in a longer text such as a
/// social media post, with its district. A place introduced by "in", "at",
/// "dans"... wins over one mentioned in passing. Null when none is found.
({String name, String district})? placeInText(String? text) {
  if (text == null || text.trim().isEmpty) return null;
  final norm = _normalise(text);
  ({int at, String place})? introduced, passing;
  for (final place in _placesByLength) {
    var at = norm.indexOf(' $place ');
    while (at >= 0) {
      if (_placeLeadIn.hasMatch(norm.substring(0, at))) {
        if (introduced == null || at < introduced.at) introduced = (at: at, place: place);
      } else if (!_ambiguousPlaces.contains(place)) {
        if (passing == null || at < passing.at) passing = (at: at, place: place);
      }
      at = norm.indexOf(' $place ', at + 1);
    }
  }
  final found = introduced ?? passing;
  if (found == null) return null;
  final words = found.place.split(' ');
  final name = [
    for (var i = 0; i < words.length; i++)
      i > 0 && _smallWords.contains(words[i])
          ? words[i]
          : words[i][0].toUpperCase() + words[i].substring(1),
  ].join(' ');
  return (name: name, district: _places[found.place]!);
}

/// Nearest district centre to a map pin, or null for points far outside
/// Mauritius and Rodrigues (more than 60 km from every centre).
String? districtFromPoint(double? lat, double? lng) {
  if (lat == null || lng == null) return null;
  String? best;
  var bestKm = double.infinity;
  _centres.forEach((key, c) {
    final km = haversineKm(lat, lng, c.$1, c.$2);
    if (km < bestKm) {
      bestKm = km;
      best = key;
    }
  });
  return bestKm <= 60 ? best : null;
}

/// The district a post belongs to: the one stored on it, else the one its
/// location text names, else the nearest to its map pin.
String? effectiveDistrict(String? stored, String? location, {double? lat, double? lng}) {
  if (isDistrict(stored)) return stored;
  return districtFromText(location) ?? districtFromPoint(lat, lng);
}
