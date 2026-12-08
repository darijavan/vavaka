class Prayer {
  Prayer({
    required this.id,
    required this.title,
    required this.category,
    required this.author,
    required this.content,
    this.label,
    this.notes,
    this.transliteration,
    this.dropCap = true,
  });

  factory Prayer.fromJson(Map<String, dynamic> json) {
    final dropCap = json['dropCap'];
    if (dropCap != null && dropCap is! bool) {
      throw const FormatException('Expected "dropCap" to be a boolean.');
    }
    return Prayer(
      id: _requiredString(json, 'id'),
      title: _requiredString(json, 'title'),
      category: _requiredString(json, 'category'),
      author: _requiredString(json, 'author'),
      label: _optionalString(json, 'label'),
      notes: _optionalString(json, 'notes'),
      transliteration: _optionalString(json, 'transliteration'),
      content: PrayerContent.fromJson(json['content']),
      dropCap: dropCap as bool? ?? true,
    );
  }

  final String id;
  final String title;
  final String category;
  final String author;

  /// Short name shown before the title, such as "Vavaka fohy".
  final String? label;
  final String? notes;
  final String? transliteration;
  final PrayerContent content;
  final bool dropCap;

  List<String> get paragraphs => content.paragraphs;

  /// The title with its [label] in front, for places that show plain text.
  String get fullTitle => label == null ? title : '$label – $title';

  String get plainText => content.plainText;

  int get wordCount => plainText.trim().split(_whitespace).length;
}

final _whitespace = RegExp(r'\s+');

class PrayerContent {
  PrayerContent({
    required this.schema,
    required List<String> paragraphs,
    Set<int> instructions = const {},
  }) : paragraphs = List.unmodifiable(paragraphs),
       instructions = Set.unmodifiable(instructions);

  factory PrayerContent.fromJson(Object? json) {
    final content = _requiredMap(json, 'content');
    final schema = _requiredString(content, 'schema');
    if (schema != 'dast') {
      throw FormatException('Unsupported prayer content schema: $schema');
    }

    final document = _requiredMap(content['document'], 'content.document');
    if (document['type'] != 'root') {
      throw FormatException(
        'Expected content.document.type to be "root", got '
        '${document['type']}.',
      );
    }

    final children = _requiredList(
      document['children'],
      'content.document.children',
    );
    final paragraphs = <String>[];
    final instructions = <int>{};

    for (
      var paragraphIndex = 0;
      paragraphIndex < children.length;
      paragraphIndex++
    ) {
      final paragraph = _requiredMap(
        children[paragraphIndex],
        'content.document.children[$paragraphIndex]',
      );
      if (paragraph['type'] != 'paragraph') {
        throw FormatException(
          'Expected a paragraph at index $paragraphIndex, got '
          '${paragraph['type']}.',
        );
      }

      final spans = _requiredList(
        paragraph['children'],
        'content.document.children[$paragraphIndex].children',
      );
      final buffer = StringBuffer();
      var emphasised = spans.isNotEmpty;

      for (var spanIndex = 0; spanIndex < spans.length; spanIndex++) {
        final span = _requiredMap(
          spans[spanIndex],
          'content.document.children[$paragraphIndex].children[$spanIndex]',
        );
        if (span['type'] != 'span') {
          throw FormatException(
            'Expected a span at paragraph $paragraphIndex, index $spanIndex, '
            'got ${span['type']}.',
          );
        }
        buffer.write(_requiredString(span, 'value'));
        final marks = span['marks'] ?? const <Object?>[];
        if (marks is! List<dynamic>) {
          throw FormatException(
            'Expected the marks of paragraph $paragraphIndex, span '
            '$spanIndex to be an array.',
          );
        }
        emphasised &= marks.contains('emphasis');
      }

      final paragraphText = buffer.toString();
      if (paragraphText.isEmpty) {
        throw FormatException('Prayer paragraph $paragraphIndex is empty.');
      }
      if (emphasised) instructions.add(paragraphs.length);
      paragraphs.add(paragraphText);
    }

    if (paragraphs.isEmpty) {
      throw const FormatException('Prayer content must contain a paragraph.');
    }

    return PrayerContent(
      schema: schema,
      paragraphs: paragraphs,
      instructions: instructions,
    );
  }

  final String schema;
  final List<String> paragraphs;

  /// Indexes of [paragraphs] that are instructions or footnotes rather than
  /// prayer text: every span in them carries the DAST `emphasis` mark.
  final Set<int> instructions;

  String get plainText => paragraphs.join('\n\n');
}

Map<String, dynamic> _requiredMap(Object? value, String path) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Expected $path to be a JSON object.');
  }
  return value;
}

List<dynamic> _requiredList(Object? value, String path) {
  if (value is! List<dynamic>) {
    throw FormatException('Expected $path to be a JSON array.');
  }
  return value;
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Expected "$key" to be a non-empty string.');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Expected "$key" to be a string or null.');
  }
  return value;
}
