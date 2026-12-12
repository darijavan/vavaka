import Foundation

/// The prayer texts bundled with the watch app: the same `data/` files the
/// Flutter app ships, copied into the bundle by the "Copy prayer data" build
/// phase. Mirrors `lib/data/prayer_repository.dart`.
struct PrayerCategory: Identifiable {
  let slug: String
  let name: String
  let prayers: [Prayer]

  var id: String { slug }
}

struct Prayer: Identifiable {
  let id: String
  let title: String
  let category: String
  let author: String
  /// Short name shown before the title, such as "Vavaka fohy".
  let label: String?
  let notes: String?
  let paragraphs: [String]
  /// Indexes of `paragraphs` that are instructions or footnotes rather than
  /// prayer text: every span in them carries the DAST `emphasis` mark.
  let instructions: Set<Int>
}

enum PrayerLibraryError: Error, Equatable {
  case missingFile(String)
  case invalid(String)
}

enum PrayerLibrary {
  /// Loads every category in index order. Throws if a file is missing or does
  /// not match the index, like the Flutter app.
  static func load(from bundle: Bundle = .main) throws -> [PrayerCategory] {
    let index = try decode(IndexFile.self, "data/index.json", in: bundle)
    return try index.categories.enumerated().map { offset, entry in
      let path = String(format: "data/%02d-%@/prayers.json", offset + 1, entry.category)
      let prayers = try decode([PrayerFile].self, path, in: bundle).map { try $0.prayer() }
      guard prayers.map(\.id) == entry.prayers.map(\.id) else {
        throw PrayerLibraryError.invalid("\(path) does not match its index entry")
      }
      guard prayers.allSatisfy({ $0.category == entry.category }) else {
        throw PrayerLibraryError.invalid("\(path) holds a prayer of another category")
      }
      return PrayerCategory(slug: entry.category, name: entry.name, prayers: prayers)
    }
  }

  private static func decode<T: Decodable>(_ type: T.Type, _ path: String, in bundle: Bundle) throws -> T {
    guard let url = bundle.resourceURL?.appendingPathComponent(path),
          let data = try? Data(contentsOf: url) else {
      throw PrayerLibraryError.missingFile(path)
    }
    return try JSONDecoder().decode(T.self, from: data)
  }
}

private struct IndexFile: Decodable {
  struct Category: Decodable {
    struct Summary: Decodable { let id: String }
    let category: String
    let name: String
    let prayers: [Summary]
  }
  let categories: [Category]
}

private struct PrayerFile: Decodable {
  struct Content: Decodable {
    struct Node: Decodable {
      let type: String
      let value: String?
      let marks: [String]?
      let children: [Node]?
    }
    let schema: String
    let document: Node
  }
  let id: String
  let title: String
  let category: String
  let author: String
  let label: String?
  let notes: String?
  let content: Content

  func prayer() throws -> Prayer {
    guard content.schema == "dast", content.document.type == "root" else {
      throw PrayerLibraryError.invalid("\(id) has unsupported content")
    }
    var paragraphs: [String] = []
    var instructions = Set<Int>()
    for paragraph in content.document.children ?? [] {
      let spans = paragraph.children ?? []
      guard paragraph.type == "paragraph", spans.allSatisfy({ $0.type == "span" }) else {
        throw PrayerLibraryError.invalid("\(id) has a node that is not a paragraph of spans")
      }
      let text = spans.compactMap(\.value).joined()
      guard !text.isEmpty else { throw PrayerLibraryError.invalid("\(id) has an empty paragraph") }
      if !spans.isEmpty, spans.allSatisfy({ $0.marks?.contains("emphasis") == true }) {
        instructions.insert(paragraphs.count)
      }
      paragraphs.append(text)
    }
    guard !paragraphs.isEmpty else { throw PrayerLibraryError.invalid("\(id) has no paragraphs") }
    return Prayer(id: id, title: title, category: category, author: author, label: label,
                  notes: notes, paragraphs: paragraphs, instructions: instructions)
  }
}
