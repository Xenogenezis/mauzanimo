import 'package:flutter_test/flutter_test.dart';
import 'package:stray_pets_mu/lang/app_strings.dart';
import 'package:stray_pets_mu/models/pet.dart';
import 'package:stray_pets_mu/models/pet_filters.dart';
import 'package:stray_pets_mu/repositories/push_token_repository.dart';
import 'package:stray_pets_mu/utils/account_data.dart';
import 'package:stray_pets_mu/utils/districts.dart';

Pet _pet(String id, String location, {String? district}) => Pet.fromMap(id, {
      'name': id,
      'type': 'dogs',
      'location': location,
      'description': '',
      'age': '2 years',
      'gender': 'Male',
      'status': 'available',
      if (district != null) 'district': district,
    });

void main() {
  group('districts', () {
    test('there are nine districts plus Rodrigues', () {
      expect(kDistricts, hasLength(10));
      expect(isDistrict('moka'), isTrue);
      expect(isDistrict('Moka'), isFalse);
      expect(isDistrict(null), isFalse);
    });

    test('every district has a name in all three languages', () {
      for (final d in kDistricts) {
        for (final lang in ['en', 'fr', 'mfe']) {
          final name = AppStrings.get('district_$d', lang);
          expect(name, isNot('district_$d'), reason: '$d/$lang');
        }
      }
    });

    test('town names map to their district', () {
      expect(districtFromText('Grand Baie'), 'riviere_du_rempart');
      expect(districtFromText('near Mahébourg waterfront'), 'grand_port');
      expect(districtFromText('Curepipe, Plaines Wilhems'), 'plaines_wilhems');
      expect(districtFromText('PORT-LOUIS'), 'port_louis');
      expect(districtFromText('somewhere'), isNull);
      expect(districtFromText(null), isNull);
    });

    test('a map pin picks the nearest district on the island', () {
      expect(districtFromPoint(-20.16, 57.50), 'port_louis');
      expect(districtFromPoint(-20.0, 30.0), isNull);
      expect(districtFromPoint(null, 57.5), isNull);
    });

    test('a stored district wins over the location text', () {
      expect(effectiveDistrict('moka', 'Grand Baie'), 'moka');
      expect(effectiveDistrict(null, 'Grand Baie'), 'riviere_du_rempart');
      expect(effectiveDistrict('bogus', 'Curepipe'), 'plaines_wilhems');
      expect(effectiveDistrict(null, '', lat: -20.16, lng: 57.50), 'port_louis');
    });
  });

  group('district filter', () {
    final pets = [
      _pet('a', 'Grand Baie'),
      _pet('b', 'Somewhere', district: 'moka'),
      _pet('c', 'Curepipe'),
    ];

    test('keeps pets in the chosen district, by stored value or location', () {
      const f = PetFilters(district: 'riviere_du_rempart');
      expect(pets.where(f.matches).map((p) => p.id), ['a']);
      expect(pets.where(const PetFilters(district: 'moka').matches).map((p) => p.id), ['b']);
      expect(pets.where(const PetFilters().matches), hasLength(3));
    });

    test('counts as an active filter and survives save/restore', () {
      const f = PetFilters(district: 'moka');
      expect(f.activeCount, const PetFilters().activeCount + 1);
      expect(PetFilters.fromJson(f.toJson()), f);
      expect(PetFilters.fromJson({...f.toJson(), 'district': 'atlantis'}).district, isNull);
      expect(f.copyWith(clearDistrict: true).district, isNull);
    });

    test('pets keep their district through toMap/fromMap', () {
      final p = _pet('x', 'Port Louis', district: 'port_louis');
      expect(p.district, 'port_louis');
      expect(Pet.fromMap('x', p.toMap()).district, 'port_louis');
      expect(_pet('y', 'Port Louis').toMap().containsKey('district'), isFalse);
    });
  });

  group('push tokens', () {
    test('document matches the rules shape', () {
      final doc = buildPushTokenDoc(tokens: ['t1'], lang: 'fr', updatedAt: 'now');
      expect(doc.keys, unorderedEquals(['tokens', 'lang', 'updatedAt']));
      expect(doc['lang'], 'fr');
      expect(buildPushTokenDoc(tokens: ['t1'], lang: 'de', updatedAt: 'now')['lang'], 'en');
    });

    test('are deleted with the account and included in the export', () {
      final del = accountDeletionPlan.firstWhere((p) => p.collection == 'push_tokens');
      expect(del.keyedByUid, isTrue);
      expect(del.action, AccountDataAction.delete);
      expect(accountExportPlan.map((p) => p.collection), contains('push_tokens'));
    });
  });
}
