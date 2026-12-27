import Dependencies
import Foundation
import IssueReporting
import PerceptionCore

#if canImport(Combine)
    import Combine
#endif

// SAFETY: every mutable stored property is read and written under `lock`, and the registrar is
// thread-safe.
final class _OptionalReference<Base: Reference<Value?>, Value>:
    Reference,
    Observable,
    @unchecked Sendable
{
    private let base: Base
    private var cachedValue: Value
    private let lock = NSRecursiveLock()

    init(base: Base, initialValue: Value) {
        self.base = base
        self.cachedValue = initialValue
    }

    #if canImport(Combine)
        var publisher: any Publisher<Value, Never> {
            func open(_ publisher: some Publisher<Value?, Never>) -> any Publisher<Value, Never> {
                publisher.compactMap { $0 }
            }
            return open(base.publisher)
        }
    #endif
}

extension _OptionalReference: MutableReference, Equatable where Base: MutableReference {
    var saveError: (any Swift.Error)? {
        base.saveError
    }

    var snapshot: Value? {
        base.snapshot ?? nil
    }

    func takeSnapshot(
        _ value: Value,
        fileID: StaticString,
        filePath: StaticString,
        line: UInt,
        column: UInt
    ) {
        guard base.wrappedValue != nil else { return }
        base.takeSnapshot(value, fileID: fileID, filePath: filePath, line: line, column: column)
    }

    func withLock<R>(_ body: (inout Value) throws -> R) rethrows -> R {
        try base.withLock { value in
            guard var unwrapped = value else { return try lock.withLock { try body(&cachedValue) } }
            defer {
                value = unwrapped
                lock.withLock { cachedValue = unwrapped }
            }
            return try body(&unwrapped)
        }
    }

    func save() async throws {
        try await base.save()
    }

    static func == (lhs: _OptionalReference, rhs: _OptionalReference) -> Bool {
        lhs.base == rhs.base
    }
}

extension _OptionalReference {

    var id: ObjectIdentifier {
        base.id
    }

    var isLoading: Bool {
        base.isLoading
    }

    var loadError: (any Swift.Error)? {
        base.loadError
    }

    var wrappedValue: Value {
        guard let wrappedValue = base.wrappedValue else { return lock.withLock { cachedValue } }
        lock.withLock { cachedValue = wrappedValue }
        return wrappedValue
    }

    func load() async throws {
        try await base.load()
    }

    func touch() {
        base.touch()
    }

    var description: String {
        "\(base.description)!"
    }
}
