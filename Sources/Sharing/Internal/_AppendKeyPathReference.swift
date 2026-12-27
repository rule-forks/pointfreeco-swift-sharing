import Dependencies
import Foundation
import IssueReporting
import PerceptionCore

#if canImport(Combine)
    import Combine
#endif

final class _AppendKeyPathReference<
    Base: Reference,
    Value,
    Path: KeyPath<Base.Value, Value> & Sendable
>: Reference, Observable {
    private let base: Base
    private let keyPath: Path

    init(base: Base, keyPath: Path) {
        self.base = base
        self.keyPath = keyPath
    }

    #if canImport(Combine)
        var publisher: any Publisher<Value, Never> {
            func open(_ publisher: some Publisher<Base.Value, Never>) -> any Publisher<Value, Never> {
                publisher.map(keyPath)
            }
            return open(base.publisher)
        }
    #endif
}

extension _AppendKeyPathReference: MutableReference, Equatable
where Base: MutableReference, Path: WritableKeyPath<Base.Value, Value> {
    var saveError: (any Swift.Error)? {
        base.saveError
    }

    var snapshot: Value? {
        base.snapshot?[keyPath: keyPath]
    }

    func takeSnapshot(
        _ value: Value,
        fileID: StaticString,
        filePath: StaticString,
        line: UInt,
        column: UInt
    ) {
        var snapshot = base.snapshot ?? base.wrappedValue
        snapshot[keyPath: keyPath as WritableKeyPath] = value
        base.takeSnapshot(snapshot, fileID: fileID, filePath: filePath, line: line, column: column)
    }

    func withLock<R>(_ body: (inout Value) throws -> R) rethrows -> R {
        try base.withLock { try body(&$0[keyPath: keyPath as WritableKeyPath]) }
    }

    func save() async throws {
        try await base.save()
    }

    static func == (lhs: _AppendKeyPathReference, rhs: _AppendKeyPathReference) -> Bool {
        lhs.base == rhs.base && lhs.keyPath == rhs.keyPath
    }
}

extension _AppendKeyPathReference {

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
        base.wrappedValue[keyPath: keyPath]
    }

    func load() async throws {
        try await base.load()
    }

    func touch() {
        base.touch()
    }

    var description: String {
        "\(base.description)[dynamicMember: \(keyPath)]"
    }
}
