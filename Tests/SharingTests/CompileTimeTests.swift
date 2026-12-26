import Foundation
import Sharing

#if IdentifiedCollections
  import IdentifiedCollections
#endif

private struct Item: Identifiable {
  let id = UUID()
}

#if IdentifiedCollections
  extension SharedReaderKey where Self == InMemoryKey<IdentifiedArrayOf<Item>>.Default {
    fileprivate static var items: Self {
      Self[.inMemory("items"), default: []]
    }
  }

  func testIdentifiedDefaultValue() {
    do {
      @Shared(.items) var items = []
    }
    do {
      @SharedReader(.items) var items = []
    }
  }
#endif

#if canImport(AppKit) || canImport(UIKit) || canImport(WatchKit)
func testSharedReaderInitializerOverload() async throws {
  _ = SharedReader(wrappedValue: 42, .count)
}

func testSharedReaderLoadOverload() async throws {
  let shared = SharedReader(wrappedValue: 42, .count)
  try await shared.load(.count)
}

func testSharedReaderKeyWithDefault() {
  @SharedReader(.count)
  var count1
  @Shared(.count) var count2
}
#endif

extension SharedKey where Self == InMemoryKey<Int> {
  fileprivate static var count: Self {
    .inMemory("count")
  }
}

#if canImport(AppKit) || canImport(UIKit) || canImport(WatchKit)
extension SharedReaderKey where Self == AppStorageKey<Int?>.Default {
  static var count: Self {
    Self[.appStorage("count"), default: nil]
  }
}
#endif
