import XCTest
@testable import VavakaWatch

@MainActor
final class CounterStoreTests: XCTestCase {
  private var defaults: UserDefaults!
  private var date = Date(timeIntervalSince1970: 1_800_000_000)

  override func setUp() {
    defaults = UserDefaults(suiteName: UUID().uuidString)
  }

  private func makeStore() -> CounterStore {
    CounterStore(defaults: defaults, now: { [unowned self] in self.date })
  }

  func testCountsRoundsAndFinishesAt95() {
    let store = makeStore()
    var events: [CounterEvent?] = []
    for _ in 0..<96 { events.append(store.increment()) }

    XCTAssertEqual(store.count, 95)
    XCTAssertEqual(events[0], .count)
    XCTAssertEqual(events[18], .round, "the 19th count ends a round")
    XCTAssertEqual(events[37], .round)
    XCTAssertEqual(events[93], .count)
    XCTAssertEqual(events[94], .finish)
    XCTAssertNil(events[95], "nothing counts past 95")
    XCTAssertEqual(events.filter { $0 == .round }.count, 4)
  }

  func testUndoStopsAtZero() {
    let store = makeStore()
    store.increment()
    XCTAssertTrue(store.undo())
    XCTAssertFalse(store.undo())
    XCTAssertEqual(store.count, 0)
  }

  func testKeepsTheCountForTheDayAndResetsTheNext() {
    let store = makeStore()
    for _ in 0..<42 { store.increment() }
    XCTAssertEqual(makeStore().count, 42, "a relaunch the same day keeps the count")

    date = date.addingTimeInterval(24 * 60 * 60)
    store.refreshDay()
    XCTAssertEqual(store.count, 0)
    XCTAssertEqual(makeStore().count, 0)
  }
}
