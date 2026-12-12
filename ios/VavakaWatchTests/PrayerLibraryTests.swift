import XCTest
@testable import VavakaWatch

final class PrayerLibraryTests: XCTestCase {
  func testLoadsEveryBundledPrayer() throws {
    let categories = try PrayerLibrary.load()
    let prayers = categories.flatMap(\.prayers)

    XCTAssertEqual(categories.count, 31)
    XCTAssertEqual(categories.first?.slug, "andro-manelanelana")
    XCTAssertEqual(Set(prayers.map(\.id)).count, prayers.count, "prayer ids are unique")
    XCTAssertTrue(prayers.allSatisfy { !$0.paragraphs.isEmpty })

    let morning = try XCTUnwrap(prayers.first { $0.id == "maraina-01" })
    XCTAssertEqual(morning.author, "Bahá'u'lláh")
    XCTAssertTrue(morning.paragraphs[0].hasPrefix("Nifoha aho anio maraina"))
    XCTAssertFalse(prayers.allSatisfy { $0.instructions.isEmpty }, "emphasised paragraphs are found")
  }

  func testMissingDataThrows() {
    XCTAssertThrowsError(try PrayerLibrary.load(from: Bundle(for: Self.self))) { error in
      XCTAssertEqual(error as? PrayerLibraryError, .missingFile("data/index.json"))
    }
  }
}
