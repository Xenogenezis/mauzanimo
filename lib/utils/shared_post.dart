import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'districts.dart';

/// Reads an adoption post shared from Facebook (its text, its link, or a
/// screenshot of it) into the fields of the "List your pet" form.
///
/// Everything here is a suggestion the user checks before posting, so a
/// field that is not clearly stated stays null instead of being guessed.
class SharedPost {
  final String? sourceUrl;
  final String description;
  final String? name;
  final String? type; // 'dogs', 'cats' or 'others', as in the upload form
  final String? gender; // 'Male' or 'Female'
  final String? age;
  final String? contact;
  final String? location;
  final String? district;
  final bool vaccinated;
  final bool sterilized;
  final bool dewormed;

  const SharedPost({
    this.sourceUrl,
    this.description = '',
    this.name,
    this.type,
    this.gender,
    this.age,
    this.contact,
    this.location,
    this.district,
    this.vaccinated = false,
    this.sterilized = false,
    this.dewormed = false,
  });

  /// Only a link came through, which is what Facebook's own Share sends.
  bool get isLinkOnly => sourceUrl != null && description.isEmpty;
}

/// Longest description taken from a post (firestore.rules allow 5000).
const int kMaxSharedDescription = 2000;

// --- links ---------------------------------------------------------------

/// Sites a listing may link back to. firestore.rules (sourceUrlOk) mirrors it.
const List<String> _sourceHosts = [
  'facebook.com', 'fb.com', 'fb.watch', 'fb.me', 'instagram.com',
];

final RegExp _url = RegExp(r'https?://[^\s<>"]+', caseSensitive: false);

/// [raw] as a clean https link to a Facebook or Instagram post, without
/// tracking parameters, or null when it points anywhere else.
String? cleanSourceUrl(String? raw) {
  if (raw == null) return null;
  final uri = Uri.tryParse(raw.trim().replaceFirst(RegExp(r'[.,;:!?)\]]+$'), ''));
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) return null;
  final host = uri.host.toLowerCase();
  if (uri.userInfo.isNotEmpty || uri.hasPort) return null;
  if (!_sourceHosts.any((h) => host == h || host.endsWith('.$h'))) return null;
  final query = {
    for (final e in uri.queryParametersAll.entries)
      if (!RegExp(r'^(fbclid|mibextid|rdid|igsh|igshid|share_url|utm_.*|__.*)$').hasMatch(e.key))
        e.key: e.value,
  };
  final clean = Uri(
    scheme: 'https',
    host: host,
    path: uri.path.isEmpty ? '/' : uri.path,
    queryParameters: query.isEmpty ? null : query,
  ).toString();
  return clean.length <= 500 ? clean : null;
}

// --- text ----------------------------------------------------------------

String _plain(String s) {
  const from = 'àâäáéèêëîïíôöóùûüúç’';
  const to = "aaaaeeeeiiiooouuuuc'";
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

int _count(String text, String pattern) => RegExp('\\b(?:$pattern)\\b').allMatches(text).length;

String? _typeOf(String t) {
  final scores = {
    'dogs': _count(
        t, r"dogs?|doggy|pupp(?:y|ies)|pups?|chiens?|chiennes?|chiots?|lisiens?|tisiens?|labradors?|rottweilers?"),
    // "chat" is also an English verb ("chat with me"), so it needs an article.
    'cats': _count(t,
        r"cats?|kittens?|kitt(?:y|ies)|chats|chattes?|chatons?|(?:un|le|ce|mon|petit|jeune|beau|du|notre|enn|ti) chat|(?:enn|ti|bann|mo) sat"),
    'others': _count(t,
        r"rabbits?|lapins?|birds?|oiseaux?|parrots?|perroquets?|hamsters?|tortoises?|turtles?|tortues?|torti|guinea pigs?|cochons? d'inde|zwazo"),
  };
  final best = scores.values.reduce(math.max);
  if (best == 0) return null;
  final top = scores.entries.where((e) => e.value == best).toList();
  return top.length == 1 ? top.first.key : null;
}

String? _genderOf(String t) {
  String? pick(int female, int male) =>
      female > 0 && male == 0 ? 'Female' : (male > 0 && female == 0 ? 'Male' : null);
  final f = _count(t, r'females?|femelles?|femel|girls?|chiennes?|chattes?');
  final m = _count(t, r'males?|boys?');
  if (f > 0 || m > 0) return pick(f, m);
  return pick(_count(t, 'she|her'), _count(t, 'he|him|his'));
}

final RegExp _age = RegExp(
  r'(?<![\d.,])(\d{1,2}(?:[.,]\d)?(?:\s?(?:-|–|to|a|à)\s?\d{1,2})?|one|two|three|four|five|six|deux|trois|quatre|cinq)'
  r'[\s-]?(years?|yrs?|months?|mths?|weeks?|ans?|mois|semaines?|mwa|semenn)\b',
  caseSensitive: false,
);

String? _ageOf(String text) {
  for (final m in _age.allMatches(text)) {
    final before = _plain(text.substring(math.max(0, m.start - 12), m.start));
    final after = _plain(text.substring(m.end, math.min(text.length, m.end + 5)));
    // "2 weeks ago" / "il y a 2 ans" say when, not how old.
    if (after.trimLeft().startsWith('ago') || RegExp(r'(?:il y a|depuis|since|for|pendant)\s*$').hasMatch(before)) {
      continue;
    }
    return m.group(0)!.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
  return null;
}

/// First Mauritian phone number in [text], mobiles before landlines, or null.
String? phoneInText(String text) {
  String? landline;
  for (final m in RegExp(r'(?<![\d/])(?:\+|00)?\d(?:[ .\-]?\d){6,12}(?![\d/])').allMatches(text)) {
    var digits = m.group(0)!.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00230')) {
      digits = digits.substring(5);
    } else if (digits.startsWith('230') && digits.length >= 10) {
      digits = digits.substring(3);
    }
    if (digits.length == 8 && digits.startsWith('5')) return digits;
    if (digits.length == 7 && RegExp('^[24678]').hasMatch(digits)) landline ??= digits;
  }
  return landline;
}

final RegExp _nameIntro = RegExp(
  r"(?:\b(?:[Mm]y name is|[Nn]amed|[Cc]alled|[Mm]eet|MEET|[Nn]ame ?:|[Nn]om ?:|[Nn]omme|[Jj]e m'appelle|[Ss]'appelle|[Aa]ppelle|[Aa]pel)"
  r"|[Nn]omm[ée]e?)\s+([A-ZÀ-Ý][A-Za-zÀ-ÿ'-]{1,19})",
);

String? _nameOf(String text) {
  const notNames = {'the', 'my', 'our', 'this', 'these', 'you', 'me', 'us', 'mo', 'li', 'le', 'la', 'un', 'une'};
  for (final m in _nameIntro.allMatches(text.replaceAll('’', "'"))) {
    final name = m.group(1)!;
    if (!notNames.contains(name.toLowerCase())) return name;
  }
  return null;
}

/// Whether [t] says the pet has had a treatment. "Not vaccinated", "must be
/// sterilised" and "sterilise: non" do not count.
bool _stated(String t, String pattern) {
  final word = RegExp('^(?:$pattern)\$');
  const blockers = {
    'not', 'non', 'no', 'pas', 'pa', 'never', 'jamais', 'must', 'should', 'to', 'need', 'needs',
    'will', 'doit', 'etre', 'pour', 'bizin', 'please', 'before', 'avant', 'isn\'t', 'unvaccinated',
  };
  for (final sentence in t.split(RegExp(r'[.,;!?\n]| but | mais | me '))) {
    final words = sentence.split(RegExp(r"[^a-z']+")).where((w) => w.isNotEmpty).toList();
    for (var i = 0; i < words.length; i++) {
      if (!word.hasMatch(words[i])) continue;
      final before = words.sublist(math.max(0, i - 3), i);
      final next = i + 1 < words.length ? words[i + 1] : '';
      if (!before.any(blockers.contains) && next != 'no' && next != 'non') return true;
    }
  }
  return false;
}

/// Suggests form values from the text of a post (English, French or Kreol).
SharedPost parseSharedPost(String? text) {
  final raw = (text ?? '').replaceAll('\r\n', '\n').trim();
  String? source;
  for (final m in _url.allMatches(raw)) {
    source ??= cleanSourceUrl(m.group(0));
  }
  final body = raw
      .replaceAll(_url, ' ')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r' *\n *'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  final t = _plain(body);
  final place = placeInText(body);
  return SharedPost(
    sourceUrl: source,
    description: body.length > kMaxSharedDescription
        ? '${String.fromCharCodes(body.runes.take(kMaxSharedDescription ~/ 2))}…'
        : body,
    name: _nameOf(body),
    type: _typeOf(t),
    gender: _genderOf(t),
    age: _ageOf(body),
    contact: phoneInText(body),
    location: place?.name,
    district: place?.district,
    vaccinated: _stated(t, r'vaccinated|vaccinee?s?|vaccines?|vaksine'),
    sterilized: _stated(t, r'sterili[sz]ed|sterilisee?s?|sterilize|neutered|spayed|castree?s?'),
    dewormed: _stated(t, r'dewormed|vermifugee?s?|vermifize'),
  );
}

// --- screenshots ----------------------------------------------------------

/// A line of text found in a screenshot. [box] is in fractions of the image
/// (0..1), so it does not depend on the image size.
class OcrLine {
  final String text;
  final Rect box;
  const OcrLine(this.text, this.box);
}

/// Buttons and counters around a post, compared after [_plain].
final RegExp _uiLine = RegExp(
  r'^(?:like|comment|share|send|follow|following|join|joined|reply|see more|see translation|'
  r"j'aime|commenter|partager|envoyer|suivre|suivi|rejoindre|repondre|voir plus|voir la traduction|"
  r'write a (?:public )?comment.*|ecrivez un commentaire.*|comment as .*|most relevant|all comments|les plus pertinents|'
  r'admin|moderator|author|auteur|top contributor|'
  r'[\d.,]+\s?[km]?|\d{1,3}\s?%|\d{1,2}:\d{2}(?:\s?[ap]m)?|'
  r'[\d.,]+\s?[km]?\s(?:comments?|shares?|likes?|commentaires?|partages?|reactions?)(?:.*)|.{0,2})$',
);

/// The bar under a post. Anything below it is other people's comments.
final RegExp _actionBar = RegExp(
    r"^(?:like|j'aime|(?:like|j'aime)\s+(?:comment|commenter).*)$");

/// "3h", "2 d ·", "Yesterday at 10:12", "12 December": the line that ends the
/// header with the group's and the author's name.
final RegExp _timeLine = RegExp(
  r'(?:^|[·•.]\s*)(?:\d{1,2}\s?(?:h|hrs?|m|mins?|min|d|j|w|sem|y)|just now|yesterday.*|hier.*|'
  r'\d{1,2}\s(?:jan|feb|fev|mar|apr|avr|may|mai|jun|juin|jul|juil|aug|aout|sep|oct|nov|dec)[a-z]*\.?.*)\s*(?:[·•.].*)?$',
);

List<OcrLine> _inReadingOrder(List<OcrLine> lines) => [...lines]..sort((a, b) {
    final rowGap = a.box.center.dy - b.box.center.dy;
    final sameRow = rowGap.abs() < math.min(a.box.height, b.box.height) / 2;
    return sameRow ? a.box.left.compareTo(b.box.left) : rowGap.compareTo(0);
  });

/// The text of the post itself: without the phone's status bar, the names
/// in the post's header, the buttons, or the comments underneath.
String postTextFromScreenshot(List<OcrLine> lines) {
  final ordered = _inReadingOrder(lines);
  final plain = [for (final l in ordered) _plain(l.text).trim()];

  var start = 0;
  for (var i = 0; i < math.min(10, ordered.length); i++) {
    if (_timeLine.hasMatch(plain[i])) start = i + 1;
  }
  var end = ordered.length;
  for (var i = start; i < ordered.length; i++) {
    if (_actionBar.hasMatch(plain[i])) {
      end = i;
      break;
    }
  }

  final out = StringBuffer();
  for (var i = start; i < end; i++) {
    if (_uiLine.hasMatch(plain[i])) continue;
    final line = ordered[i].text.trim();
    if (out.isNotEmpty) {
      // A line starting in lower case continues a wrapped sentence.
      out.write(RegExp(r'^[a-zà-ÿ]').hasMatch(line) ? ' ' : '\n');
    }
    out.write(line);
  }
  return out.toString();
}

/// Where the pet's photo most likely is in a screenshot of a post: the
/// tallest band without text. Null for an ordinary photo (little or no text)
/// or when no band is tall enough to be the photo.
Rect? suggestPhotoArea(List<OcrLine> lines) {
  if (lines.length < 3) return null;
  final sorted = [...lines]..sort((a, b) => a.box.top.compareTo(b.box.top));
  var bestTop = 0.0, bestBottom = 0.0, cursor = 0.0;
  void consider(double top, double bottom) {
    if (bottom - top > bestBottom - bestTop) {
      bestTop = top;
      bestBottom = bottom;
    }
  }

  for (final l in sorted) {
    consider(cursor, l.box.top);
    cursor = math.max(cursor, l.box.bottom);
  }
  consider(cursor, 1);
  if (bestBottom - bestTop < 0.25) return null;
  const margin = 0.01;
  return Rect.fromLTRB(0, bestTop == 0 ? 0 : bestTop + margin, 1, bestBottom == 1 ? 1 : bestBottom - margin);
}
