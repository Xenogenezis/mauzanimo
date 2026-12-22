import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:stray_pets_mu/utils/districts.dart';
import 'package:stray_pets_mu/utils/shared_post.dart';

OcrLine _l(String text, double top, {double left = 0.05, double h = 0.02}) =>
    OcrLine(text, Rect.fromLTWH(left, top, 0.4, h));

void main() {
  group('parseSharedPost', () {
    test('English post', () {
      final p = parseSharedPost(
          'Meet Bella! She is a 3 months old puppy looking for a home in Grand Baie. '
          'Vaccinated and dewormed, not sterilised yet. Call +230 5712 3456\n'
          'https://www.facebook.com/groups/123/posts/456/?fbclid=abc&mibextid=x');
      expect(p.name, 'Bella');
      expect(p.type, 'dogs');
      expect(p.gender, 'Female');
      expect(p.age, '3 months');
      expect(p.location, 'Grand Baie');
      expect(p.district, 'riviere_du_rempart');
      expect(p.contact, '57123456');
      expect(p.vaccinated, isTrue);
      expect(p.dewormed, isTrue);
      expect(p.sterilized, isFalse);
      expect(p.sourceUrl, 'https://www.facebook.com/groups/123/posts/456/');
      expect(p.description, isNot(contains('http')));
      expect(p.isLinkOnly, isFalse);
    });

    test('French post', () {
      final p = parseSharedPost(
          'Chaton mâle de 2 mois à adopter, il s’appelle Félix. Vacciné et vermifugé, pas stérilisé. '
          'Quatre-Bornes. Tél: 5 987 65 43');
      expect(p.name, 'Félix');
      expect(p.type, 'cats');
      expect(p.gender, 'Male');
      expect(p.age, '2 mois');
      expect(p.location, 'Quatre Bornes');
      expect(p.district, 'plaines_wilhems');
      expect(p.contact, '59876543');
      expect(p.vaccinated, isTrue);
      expect(p.dewormed, isTrue);
      expect(p.sterilized, isFalse);
    });

    test('Kreol post', () {
      final p = parseSharedPost('Enn ti lisien femel 4 mwa pe rod enn lakaz dan Mahebourg. Vaksine. 58001122');
      expect(p.type, 'dogs');
      expect(p.gender, 'Female');
      expect(p.age, '4 mwa');
      expect(p.district, 'grand_port');
      expect(p.vaccinated, isTrue);
      expect(p.contact, '58001122');
    });

    test('leaves unclear things empty', () {
      final p = parseSharedPost('Adoption day this Saturday, chat with us for details!');
      expect([p.name, p.type, p.gender, p.age, p.contact, p.location, p.sourceUrl], everyElement(isNull));
      expect(parseSharedPost('A male and a female kitten').gender, isNull);
      expect(parseSharedPost('One dog and one cat').type, isNull);
      expect(parseSharedPost(null).description, '');
    });

    test('a time in the past is not an age', () {
      expect(parseSharedPost('Found 2 weeks ago, about 1 year old').age, '1 year');
      expect(parseSharedPost('Trouvé il y a 3 semaines').age, isNull);
    });

    test('conditions for the adopter are not treatments', () {
      final p = parseSharedPost('Adopter must sterilise the dog. It needs to be vaccinated. Vermifugé: non');
      expect(p.sterilized, isFalse);
      expect(p.vaccinated, isFalse);
      expect(p.dewormed, isFalse);
    });

    test('only a link', () {
      final p = parseSharedPost('https://www.facebook.com/share/p/1AbC/?mibextid=wwXIfr');
      expect(p.isLinkOnly, isTrue);
      expect(p.sourceUrl, 'https://www.facebook.com/share/p/1AbC/');
    });

    test('a very long post is shortened', () {
      final p = parseSharedPost('🐶 word ' * 1000);
      expect(p.description.length, lessThanOrEqualTo(kMaxSharedDescription + 1));
    });
  });

  group('cleanSourceUrl', () {
    test('keeps the parameters that identify the post', () {
      expect(cleanSourceUrl('http://m.facebook.com/story.php?story_fbid=1&id=2&fbclid=z'),
          'https://m.facebook.com/story.php?story_fbid=1&id=2');
    });
    test('refuses other sites and lookalikes', () {
      for (final u in [
        'https://example.com/facebook.com',
        'https://facebook.com.evil.com/x',
        'https://notfacebook.com/x',
        'https://facebook.com@evil.com/x',
        'https://user@facebook.com/x',
        'javascript:alert(1)',
        'mauzanimo://verified',
      ]) {
        expect(cleanSourceUrl(u), isNull, reason: u);
      }
    });
  });

  group('phoneInText', () {
    test('formats', () {
      for (final s in ['57123456', '5712 3456', '+230 5712 3456', '00230-5712-3456', '(230) 57123456']) {
        expect(phoneInText('Call $s now'), '57123456', reason: s);
      }
      expect(phoneInText('Tel 263 1234'), '2631234');
      expect(phoneInText('263 1234 / 5712 3456'), '57123456');
    });
    test('ignores other numbers', () {
      expect(phoneInText('Posted 12/12/2026, fee Rs 1500, id 123456789012345'), isNull);
    });
  });

  group('placeInText', () {
    test('a name that is also a place needs "in"', () {
      expect(placeInText('Olivia is a sweet dog'), isNull);
      expect(placeInText('Olivia is a sweet dog in Curepipe')?.name, 'Curepipe');
      expect(placeInText('Dog to adopt in Olivia')?.district, 'flacq');
    });
    test('keeps the whole name', () {
      expect(placeInText('Pick up at Riviere du Rempart')?.name, 'Riviere du Rempart');
      expect(placeInText('Flic-en-Flac')?.name, 'Flic en Flac');
    });
  });

  group('screenshots', () {
    final shot = [
      _l('09:41', 0.01),
      _l('85%', 0.01, left: 0.55),
      _l('Adopt a Pet Mauritius', 0.06),
      _l('Jane Example', 0.09),
      _l('3h ·', 0.115),
      _l('Lovely kitten looking for a', 0.15),
      _l('home in Moka. Call 5712 3456', 0.175),
      // the photo: 0.2 - 0.8
      _l('24', 0.8),
      _l('7 comments', 0.8, left: 0.55),
      _l('Like', 0.85),
      _l('Comment', 0.85, left: 0.4),
      _l('Share', 0.85, left: 0.7),
      _l('John Commenter', 0.9),
      _l('Interested, call me 5999 9999', 0.93),
    ];

    test('keeps the post, not the names or comments around it', () {
      final text = postTextFromScreenshot(shot.reversed.toList());
      expect(text, 'Lovely kitten looking for a home in Moka. Call 5712 3456');
    });

    test('finds the photo between the text and the buttons', () {
      final r = suggestPhotoArea(shot)!;
      expect(r.top, closeTo(0.205, 0.01));
      expect(r.bottom, closeTo(0.79, 0.01));
      expect(r.left, 0);
      expect(r.right, 1);
    });

    test('an ordinary photo is left whole', () {
      expect(suggestPhotoArea(const []), isNull);
      expect(suggestPhotoArea([_l('REX', 0.5)]), isNull);
    });

    test('a page full of text has no photo', () {
      expect(suggestPhotoArea([for (var i = 0; i < 10; i++) _l('text', i / 10)]), isNull);
    });
  });
}
