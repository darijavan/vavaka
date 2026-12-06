import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vavaka/data/prayer_repository.dart';

/// A [PrayerRepository] over stand-in prayer data held in memory, in the
/// same JSON shape as `data/`. Browser tests (`--platform chrome`) can't
/// load the bundled data, so tests that only need some prayers use this.
PrayerRepository fakePrayerRepository() =>
    PrayerRepository(assetBundle: _FakePrayerBundle());

/// The real categories (slug, name, prayer count), so lists keep their
/// length and labels.
const fakeCategories = [
  ("andro-manelanelana", "Andro manelanelana", 1),
  ("ankizy", "Ankizy", 5),
  ("antenimiera-am-panahy", "Antenimiera am-panahy", 2),
  ("fahafatesana", "Fahafatesana", 4),
  ("fahamarinana", "Fahamarinana", 1),
  ("fahasitranana", "Fahasitranana", 5),
  (
    "famaranana-ny-fivoarian-ny-antenimiera-am-panahy",
    "Famaranana ny fivoarian'ny Antenimiera am-panahy",
    1,
  ),
  ("famelan-keloka", "Famelan-keloka", 3),
  ("fampianarana", "Fampianarana", 8),
  ("fanambadiana", "Fanambadiana", 3),
  ("fanampiana-sy-fanatrehana", "Fanampiana sy fanatrehana", 7),
  ("fiarovana", "Fiarovana", 6),
  ("fiderana-sy-fisaorana", "Fiderana sy fisaorana", 6),
  ("fifadian-kanina", "Fifadian-kanina", 1),
  ("firaisankina", "Firaisankina", 3),
  ("fivahinianana-masina", "Fivahinianana masina", 1),
  ("fivoriana", "Fivoriana", 1),
  ("hariva", "Hariva", 4),
  ("mangiran-dratsy", "Mangiran-dratsy", 1),
  ("maraina", "Maraina", 3),
  ("martiora", "Martiora", 3),
  ("naw-ruz", "Naw-Rúz", 1),
  ("sedra-sy-fahasahiranana", "Sedra sy fahasahiranana", 6),
  ("takelak-i-ahmad", "Takelak'i Ahmad", 1),
  ("takela-pahatsiarovana", "Takela pahatsiarovana", 2),
  ("toetra-ara-panahy", "Toetra ara-panahy", 14),
  ("vavaka-fahasitranana-lava", "Vavaka fahasitranana lava", 1),
  ("vavaka-ho-an-ny-firenen-drehetra", "Vavaka ho an'ny firenena drehetra", 1),
];

/// Every prayer's author, except [longPrayerId]'s.
const fakeAuthor = "'Abdu'l-Bahá";

/// A prayer long enough to scroll on a phone, by Bahá'u'lláh.
const longPrayerId = 'fiarovana-01';

String fakePrayerTitle(String id) => 'Vavaka fitsapana $id';

/// Text unique to paragraph [n] of prayer [id]. Paragraph 1 may carry the
/// drop cap, which splits it across widgets; find later ones.
String fakeParagraph(String id, int n) => 'Andininy $n amin’ny vavaka $id.';

Map<String, Object?> _prayer(String category, String id) {
  final long = id == longPrayerId;
  return {
    'id': id,
    'title': fakePrayerTitle(id),
    'category': category,
    'author': long ? "Bahá'u'lláh" : fakeAuthor,
    'content': {
      'schema': 'dast',
      'document': {
        'type': 'root',
        'children': [
          for (var i = 1; i <= (long ? 12 : 3); i++)
            {
              'type': 'paragraph',
              'children': [
                {
                  'type': 'span',
                  'value':
                      '${fakeParagraph(id, i)} Vavaka fitsapana, '
                      'lava ampy hamenoana andalana maromaro eo amin’ny '
                      'efijery kely sy ny efijery lehibe.',
                },
              ],
            },
        ],
      },
    },
  };
}

class _FakePrayerBundle extends CachingAssetBundle {
  _FakePrayerBundle() {
    final index = <Object?>[];
    for (final (number, (slug, name, count)) in fakeCategories.indexed) {
      final prayers = [
        for (var i = 1; i <= count; i++)
          _prayer(slug, '$slug-${i.toString().padLeft(2, '0')}'),
      ];
      index.add({
        'category': slug,
        'name': name,
        'prayers': [
          for (final p in prayers)
            {'id': p['id'], 'title': p['title'], 'author': p['author']},
        ],
      });
      final folder = '${(number + 1).toString().padLeft(2, '0')}-$slug';
      _assets['data/$folder/prayers.json'] = jsonEncode(prayers);
    }
    _assets[PrayerRepository.indexAssetPath] = jsonEncode({
      'categories': index,
    });
  }

  final _assets = <String, String>{};

  @override
  Future<ByteData> load(String key) async {
    final asset = _assets[key];
    if (asset == null) throw FlutterError('No stand-in asset $key');
    return ByteData.sublistView(utf8.encode(asset));
  }
}
