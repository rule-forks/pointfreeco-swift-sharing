import Dependencies
import Foundation
import IssueReporting
import PerceptionCore

#if canImport(Combine)
    import Combine
#endif

// SAFETY: every mutable stored property is read and written under `lock`, and the registrar is
// thread-safe.
final class _PersistentReference<Key: SharedReaderKey>:
    Reference, Observable, Perceptible, @unchecked Sendable
{
    private let _$perceptionRegistrar = PerceptionRegistrar(isPerceptionCheckingEnabled: false)
    private let key: Key
    private let lock = NSRecursiveLock()

    #if canImport(Combine)
        private var value: Key.Value {
            willSet {
                @Dependency(\.snapshots) var snapshots
                if !snapshots.isAsserting {
                    subject.send(newValue)
                }
            }
        }
        private let subject = PassthroughRelay<Value>()

        var publisher: any Publisher<Key.Value, Never> {
            SharedPublisherLocals.isLoading ? subject : subject.prepend(lock.withLock { value })
        }
    #else
        private var value: Key.Value {
            willSet {}
        }
    #endif

    private var _isLoading = false
    private var _loadError: (any Swift.Error)?
    private var _saveError: (any Swift.Error)?
    private var subscription: SharedSubscription?
    internal var onDeinit: (() -> Void)?

    init(key: Key, value initialValue: Key.Value, skipInitialLoad: Bool) {
        self.key = key
        self.value = initialValue
        let callback: @Sendable (Result<Value?, any Swift.Error>) -> Void = { [weak self] result in
            guard let self else { return }
            isLoading = false
            switch result {
            case .failure(let error):
                loadError = error

            case .success(let newValue):
                if _loadError != nil { loadError = nil }
                wrappedValue = newValue ?? initialValue
            }
        }
        if !skipInitialLoad {
            isLoading = true
            key.load(
                context: .initialValue(initialValue),
                continuation: LoadContinuation("\(key)", callback: callback)
            )
        }
        let context: LoadContext<Key.Value> =
            skipInitialLoad
            ? .userInitiated
            : .initialValue(initialValue)
        self.subscription = key.subscribe(
            context: context,
            subscriber: SharedSubscriber(
                callback: callback,
                onLoading: { [weak self] in self?.isLoading = $0 }
            )
        )
    }

    deinit {
        onDeinit?()
    }
}

extension _PersistentReference: MutableReference, Equatable where Key: SharedKey {
    var saveError: (any Swift.Error)? {
        get {
            access(keyPath: \._saveError)
            return lock.withLock { _saveError }
        }
        set {
            withMutation(keyPath: \._saveError) {
                lock.withLock { _saveError = newValue }
            }
            #if DEBUG
                if !isTesting, let newValue {
                    reportIssue(newValue)
                }
            #endif
        }
    }

    var snapshot: Key.Value? {
        @Dependency(\.snapshots) var snapshots
        return snapshots[self]
    }

    func takeSnapshot(
        _ value: Key.Value,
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

    func withLock<R>(_ body: (inout Key.Value) throws -> R) rethrows -> R {
        try withMutation(keyPath: \.value) {
            let (result, modifiedValue) = try lock.withLock {
                let result = try body(&value)
                return (result, value)
            }
            let key = key
            key.save(
                modifiedValue,
                context: .didSet,
                continuation: SaveContinuation("\(key)") { [weak self] result in
                    guard let self else { return }
                    switch result {
                    case .success:
                        if _loadError != nil { loadError = nil }
                        if _saveError != nil { saveError = nil }

                    case .failure(let error):
                        saveError = error
                    }
                }
            )
            return result
        }
    }

    func save() async throws {
        if _saveError != nil { saveError = nil }
        do {
            _ = try await withUnsafeThrowingContinuation { continuation in
                let key = key
                key.save(
                    lock.withLock { value },
                    context: .userInitiated,
                    continuation: SaveContinuation("\(key)") { result in
                        continuation.resume(with: result)
                    }
                )
            }
        } catch {
            saveError = error
            throw error
        }
        if _loadError != nil { loadError = nil }
    }

    static func == (lhs: _PersistentReference, rhs: _PersistentReference) -> Bool {
        lhs === rhs
    }
}

extension _PersistentReference {

    var id: ObjectIdentifier { ObjectIdentifier(self) }

    var isLoading: Bool {
        get {
            access(keyPath: \._isLoading)
            return lock.withLock { _isLoading }
        }
        set {
            withMutation(keyPath: \._isLoading) {
                lock.withLock { _isLoading = newValue }
            }
        }
    }

    var loadError: (any Swift.Error)? {
        get {
            access(keyPath: \._loadError)
            return lock.withLock { _loadError }
        }
        set {
            withMutation(keyPath: \._loadError) {
                lock.withLock { _loadError = newValue }
            }
            #if DEBUG
                if !isTesting, let newValue {
                    reportIssue(newValue)
                }
            #endif
        }
    }

    var wrappedValue: Key.Value {
        get {
            access(keyPath: \.value)
            return lock.withLock { value }
        }
        set {
            withMutation(keyPath: \.value) {
                lock.withLock { value = newValue }
            }
        }
    }

    func load() async throws {
        isLoading = true
        defer { isLoading = false }
        do {
            try await withUnsafeThrowingContinuation { continuation in
                let key = key
                key.load(
                    context: .userInitiated,
                    continuation: LoadContinuation("\(key)") { result in
                        switch result {
                        case .success(.some(let newValue)):
                            self.wrappedValue = newValue
                            continuation.resume()

                        case .success(.none):
                            continuation.resume()

                        case .failure(let error):
                            continuation.resume(throwing: error)
                        }
                    }
                )
            }
            if _loadError != nil { loadError = nil }
        } catch {
            loadError = error
            throw error
        }
    }

    func touch() {
        withMutation(keyPath: \.value) {}
    }

    func access<Member>(
        keyPath: KeyPath<_PersistentReference, Member>,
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
        keyPath: _SendableKeyPath<_PersistentReference, Member>,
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
        String(reflecting: key)
    }
}
