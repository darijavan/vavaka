import SwiftUI
import WatchKit

/// The bundled prayers by id, with their category name, in dataset order.
struct PrayerIndex {
  struct Entry: Hashable {
    let prayer: Prayer
    let category: String

    static func == (a: Entry, b: Entry) -> Bool { a.prayer.id == b.prayer.id }
    func hash(into hasher: inout Hasher) { hasher.combine(prayer.id) }
  }

  private let entries: [String: Entry]
  private let order: [String]

  init(_ categories: [PrayerCategory]) {
    var entries: [String: Entry] = [:]
    var order: [String] = []
    for category in categories {
      for prayer in category.prayers {
        entries[prayer.id] = Entry(prayer: prayer, category: category.name)
        order.append(prayer.id)
      }
    }
    self.entries = entries
    self.order = order
  }

  /// Saved prayers in dataset order, like the iPhone's Tiana tab.
  func saved(_ ids: [String]) -> [Entry] {
    let saved = Set(ids)
    return order.filter(saved.contains).compactMap { entries[$0] }
  }

  /// Prayers in the order given, skipping ids this bundle doesn't have.
  func entries(_ ids: [String]) -> [Entry] { ids.compactMap { entries[$0] } }
}

/// W02 · Tiana, and recent prayers: rows that open the reader, or W06 when
/// there are none.
struct PrayerListView: View {
  let title: String
  let entries: [PrayerIndex.Entry]
  let emptyIcon: String
  let emptyText: String

  var body: some View {
    Group {
      if entries.isEmpty {
        VStack(spacing: 12) {
          Image(systemName: emptyIcon)
            .font(.title)
            .foregroundStyle(VavakaColor.accent)
            .accessibilityHidden(true)
          Text(emptyText)
            .font(.footnote)
            .multilineTextAlignment(.center)
            .foregroundStyle(VavakaColor.textSecondary)
        }
        .padding(.horizontal)
      } else {
        List(entries, id: \.prayer.id) { entry in
          // By value, so removing the open prayer from Tiana doesn't close it.
          NavigationLink(value: entry) {
            VStack(alignment: .leading, spacing: 4) {
              Text(entry.prayer.title)
                .font(.system(.headline, design: .serif))
                .lineLimit(2)
              Text(entry.category)
                .font(.caption)
                .foregroundStyle(VavakaColor.textSecondary)
            }
            .padding(.vertical, 6)
          }
        }
      }
    }
    .navigationTitle(title)
    .navigationDestination(for: PrayerIndex.Entry.self) { ReaderView(entry: $0) }
  }
}

/// W03 · Reader: the prayer text, its instructions in italics, the author,
/// and W04's Tahirizo button, which also saves it on the phone.
struct ReaderView: View {
  let entry: PrayerIndex.Entry
  @ObservedObject var phone = PhoneSync.shared

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        ForEach(Array(entry.prayer.paragraphs.enumerated()), id: \.offset) { index, paragraph in
          if entry.prayer.instructions.contains(index) {
            Text(paragraph)
              .font(.system(.footnote, design: .serif).italic())
              .foregroundStyle(VavakaColor.textSecondary)
          } else {
            Text(paragraph)
              .font(.system(.body, design: .serif))
          }
        }
        Text("—\(entry.prayer.author)")
          .accessibilityLabel(entry.prayer.author)
          .font(.system(.footnote, design: .serif).italic())
          .foregroundStyle(VavakaColor.textSecondary)
          .frame(maxWidth: .infinity, alignment: .trailing)
        let saved = phone.isSaved(entry.prayer.id)
        Button {
          phone.setSaved(entry.prayer.id, !saved)
          WKInterfaceDevice.current().play(.click)
        } label: {
          // Draft copy: "Voatahiry" (saved).
          Label(saved ? "Voatahiry" : "Tahirizo", systemImage: saved ? "star.fill" : "star")
        }
        .accessibilityLabel("Tahirizo")
        .accessibilityAddTraits(saved ? .isSelected : [])
        .padding(.top, 6)
      }
      .foregroundStyle(VavakaColor.text)
      .scenePadding(.horizontal)
    }
    .navigationTitle(entry.category)
  }
}
