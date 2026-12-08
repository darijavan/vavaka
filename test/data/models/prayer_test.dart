import 'package:flutter_test/flutter_test.dart';
import 'package:vavaka/data/models/prayer.dart';

void main() {
  group('Prayer', () {
    test('parses DAST paragraphs without losing boundaries', () {
      final json = {
        'id': 'ankizy-01',
        'title': 'Ry Andriamanitro!',
        'category': 'ankizy',
        'author': "'Abdu'l-Bahá",
        'notes': null,
        'transliteration': null,
        'content': {
          'schema': 'dast',
          'document': {
            'type': 'root',
            'children': [
              {
                'type': 'paragraph',
                'children': [
                  {'type': 'span', 'value': 'Andalana voalohany.'},
                ],
              },
              {
                'type': 'paragraph',
                'children': [
                  {'type': 'span', 'value': 'Andalana faharoa.'},
                ],
              },
            ],
          },
        },
      };
      final prayer = Prayer.fromJson(json);

      expect(prayer.paragraphs, ['Andalana voalohany.', 'Andalana faharoa.']);
      expect(prayer.plainText, 'Andalana voalohany.\n\nAndalana faharoa.');
      expect(prayer.dropCap, isTrue);
      expect(Prayer.fromJson({...json, 'dropCap': false}).dropCap, isFalse);
      expect(
        () => Prayer.fromJson({...json, 'dropCap': 'false'}),
        throwsFormatException,
      );
    });

    test('reads instruction paragraphs and the title label', () {
      Map<String, Object> paragraph(String value, [List<String>? marks]) => {
        'type': 'paragraph',
        'children': [
          {'type': 'span', 'value': value, 'marks': ?marks},
        ],
      };
      final prayer = Prayer.fromJson({
        'id': 'vavaka-tsy-maintsy-atao-01',
        'label': 'Vavaka fohy',
        'title': 'Vavolombelona aho…',
        'category': 'vavaka-tsy-maintsy-atao',
        'author': "Bahá'u'lláh",
        'content': {
          'schema': 'dast',
          'document': {
            'type': 'root',
            'children': [
              paragraph('Aoka hiteny hoe:', ['emphasis']),
              paragraph('Vavolombelona aho.'),
              paragraph('Teny matanjaka.', ['strong']),
            ],
          },
        },
      });

      expect(prayer.content.instructions, {0});
      expect(prayer.fullTitle, 'Vavaka fohy – Vavolombelona aho…');
      expect(
        () => PrayerContent.fromJson({
          'schema': 'dast',
          'document': {
            'type': 'root',
            'children': [
              {
                'type': 'paragraph',
                'children': [
                  {'type': 'span', 'value': 'x', 'marks': 'emphasis'},
                ],
              },
            ],
          },
        }),
        throwsFormatException,
      );
    });

    test('rejects unsupported content schemas', () {
      expect(
        () => PrayerContent.fromJson({
          'schema': 'html',
          'document': {'type': 'root', 'children': <Object>[]},
        }),
        throwsFormatException,
      );
    });
  });
}
