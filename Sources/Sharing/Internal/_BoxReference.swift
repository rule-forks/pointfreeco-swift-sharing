import Dependencies
import Foundation
import IssueReporting
import PerceptionCore

#if canImport(Combine)
    import Combine
#endif

// SAFETY: every mutable stored property is read and written under `lock`, and the registrar is
// thread-safe.
final class _BoxReference<Value>: MutableReference, Observable, Perceptible, @unchecked Sendable {
    private let _$perceptionRegistrar = PerceptionRegistrar(isPerceptionCheckingEnabled: false)
    private let lock = NSRecursiveLock()

    #if canImport(Combine)
        private var value: Value {
            willSet {
                @Dependency(\.snapshots) var snapshots
                if !snapshots.isAsserting {
                    subject.send(newValue)
                }
            }
        }
        let subject = PassthroughRelay<Value>()

        var publisher: any Publisher<Value, Never> {
            subject.prepend(lock.withLock { value })
        }
    #else
        private var value: Value {
            willSet {}
        }
    #endif

    init(wrappedValue: Value) {
        self.value = wrappedValue
    }
}

extension _BoxReference {

    var id: ObjectIdentifier { ObjectIdentifier(self) }

    var isLoading: Bool {
        false
    }

    var loadError: (any Swift.Error)? {
        nil
    }

    var saveError: (any Swift.Error)? {
        nil
    }

    var wrappedValue: Value {
        access(keyPath: \.value)
        return lock.withLock { value }
    }

    var snapshot: Value? {
        @Dependency(\.snapshots) var snapshots
        return snapshots[self]
    }

    func takeSnapshot(
        _ value: Value,
        fileID: StaticString,
        filePath: StaticString,
        line: UInt,
        column: UInt
    ) {
        @Dependency(\.snapshots) var snapshots
        snapshots.save(
            key: self,
            value: value,
            fileID: fileID,
            filePath: filePath,
            line: line,
            column: column
        )
    }

    func load() {}

    func touch() {
        withMutation(keyPath: \.value) {}
    }

    func withLock<R>(_ body: (inout Value) throws -> R) rethrows -> R {
        try withMutation(keyPath: \.value) {
            try lock.withLock { try body(&value) }
        }
    }

    func save() {}

    static func == (lhs: _BoxReference, rhs: _BoxReference) -> Bool {
        lhs === rhs
    }

    func access<Member>(
        keyPath: KeyPath<_BoxReference, Member>,
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
    ) {
        _$perceptionRegistrar.access(
            self,
            keyPath: keyPath,
            fileID: fileID,
            filePath: filePath,
            line: line,
            column: column
        )
    }

    func withMutation<Member, MutationResult>(
        keyPath: _SendableKeyPath<_BoxReference, Member>,
        _ mutation: () throws -> MutationResult
    ) rethrows -> MutationResult {
        #if os(WASI)
            return try _$perceptionRegistrar.withMutation(of: self, keyPath: keyPath, mutation)
        #else
            guard DispatchQueue.isMain else {
                DispatchQueue.main.async {
                    self._$perceptionRegistrar.withMutation(of: self, keyPath: keyPath) {}
                }
                return try mutation()
            }
            return try _$perceptionRegistrar.withMutation(of: self, keyPath: keyPath, mutation)
        #endif
    }

    var description: String {
        "value: \(String(reflecting: wrappedValue))"
    }
}
