#if canImport(AppKit) || canImport(UIKit) || canImport(WatchKit)
    import Combine
    public import ConcurrencyExtras
    public import Dependencies
    @preconcurrency import Dispatch

    #if canImport(Foundation)
        public import Foundation
    #endif

    #if canImport(AppKit)
        import AppKit
    #endif
    #if canImport(UIKit)
        import UIKit
    #endif
    #if canImport(WatchKit)
        import WatchKit
    #endif

    extension SharedReaderKey {
        public static func fileStorage<Value: Codable>(
            _ url: URL,
            decoder: JSONDecoder? = nil,
            encoder: JSONEncoder? = nil
        ) -> Self
        where Self == FileStorageKey<Value> {
            let decoder = decoder ?? JSONDecoder()
            let encoder = encoder ?? _defaultEncoder
            return fileStorage(
                url,
                decode: { try decoder.decode(Value.self, from: $0) },
                encode: { try encoder.encode($0) }
            )
        }

        public static func fileStorage<Value>(
            _ url: URL,
            decode: @escaping @Sendable (Data) throws -> Value,
            encode: @escaping @Sendable (Value) throws -> Data
        ) -> Self
        where Self == FileStorageKey<Value> {
            FileStorageKey(url: url, decode: decode, encode: encode)
        }
    }

    public final class FileStorageKey<Value: Sendable>: SharedKey {
        private let storage: FileStorage
        private let url: URL
        private let decode: @Sendable (Data) throws -> Value
        private let encode: @Sendable (Value) throws -> Data
        fileprivate let state = LockIsolated(State())

        fileprivate init(
            url: URL,
            decode: @escaping @Sendable (Data) throws -> Value,
            encode: @escaping @Sendable (Value) throws -> Data
        ) {
            @Dependency(\.defaultFileStorage) var storage
            self.storage = storage
            self.url = url
            self.decode = decode
            self.encode = encode
        }
    }

    extension FileStorageKey: CustomStringConvertible {
        public var description: String {
            ".fileStorage(\(String(reflecting: url)))"
        }
    }

    public struct FileStorageKeyID: Hashable {
        fileprivate let url: URL
        fileprivate let storage: FileStorage
    }

    private enum FileStorageDependencyKey: DependencyKey {
    }

    extension DependencyValues {
        public var defaultFileStorage: FileStorage {
            get { self[FileStorageDependencyKey.self] }
            set { self[FileStorageDependencyKey.self] = newValue }
        }
    }

    public struct FileStorage: Hashable, Sendable {
        let id: AnyHashableSendable
        let async: @Sendable (DispatchWorkItem) -> Void
        let asyncAfter: @Sendable (DispatchTimeInterval, DispatchWorkItem) -> Void
        let attributesOfItemAtPath: @Sendable (String) throws -> [FileAttributeKey: Any]
        let createDirectory: @Sendable (URL, Bool) throws -> Void
        let fileExists: @Sendable (URL) -> Bool
        let fileSystemSource:
            @Sendable (URL, DispatchSource.FileSystemEvent, @escaping @Sendable () -> Void) throws ->
                SharedSubscription
        let load: @Sendable (URL) throws -> Data
        @_spi(Internals) public let save: @Sendable (Data, URL) throws -> Void
    }

    private let _defaultEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        #if DEBUG
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        #endif
        return encoder
    }()

    extension FileStorageKey {

        fileprivate struct State {
            var continuations: [SaveContinuation] = []
            var modificationDates: [Date] = []
            var value: Value?
            var workItem: DispatchWorkItem?
        }

        public var id: FileStorageKeyID {
            FileStorageKeyID(url: url, storage: storage)
        }

        public func load(context _: LoadContext<Value>, continuation: LoadContinuation<Value>) {
            guard
                let data = try? storage.load(url),
                !data.isEmpty
            else {
                continuation.resumeReturningInitialValue()
                return
            }
            continuation.resume(with: Result { try decode(data) })
        }

        public func subscribe(
            context _: LoadContext<Value>,
            subscriber: SharedSubscriber<Value>
        ) -> SharedSubscription {
            let cancellable = Mutex<SharedSubscription?>(nil)
            @Sendable func setUpSources() {
                cancellable.withLock { [weak self] in
                    $0?.cancel()
                    guard let self else { return }
                    do {
                        if !storage.fileExists(url) {
                            try storage.createDirectory(url.deletingLastPathComponent(), true)
                            try storage.save(Data(), url)
                        }
                        let externalCancellable = try storage.fileSystemSource(url, [.write, .rename]) {
                            [weak self] in
                            guard let self else { return }
                            let fileExists = storage.fileExists(url)
                            defer {
                                if !fileExists {
                                    setUpSources()
                                }
                            }
                            if state.withValue({ $0.workItem == nil }) {
                                if fileExists {
                                    subscriber.yield(with: Result { try self.decode(self.storage.load(self.url)) })
                                } else {
                                    subscriber.yieldReturningInitialValue()
                                }
                            }
                        }
                        let internalCancellable = try storage.fileSystemSource(url, [.delete]) {
                            [weak self] in
                            guard let self else { return }
                            let fileExists = storage.fileExists(url)
                            defer { setUpSources() }
                            let modificationDate =
                                fileExists
                                ? (try? storage.attributesOfItemAtPath(url.path)[.modificationDate]
                                    as? Date)
                                : nil
                            let shouldYield = state.withValue { state in
                                guard fileExists
                                else {
                                    state.cancelWorkItem()
                                    return true
                                }
                                let modificationDate = modificationDate ?? .distantPast
                                guard
                                    !state.modificationDates.contains(modificationDate)
                                else {
                                    state.modificationDates.removeAll(where: { $0 <= modificationDate })
                                    return false
                                }
                                return state.workItem == nil
                            }
                            if shouldYield {
                                if fileExists {
                                    subscriber.yield(with: Result { try self.decode(self.storage.load(self.url)) })
                                } else {
                                    subscriber.yieldReturningInitialValue()
                                }
                            }
                        }
                        $0 = SharedSubscription {
                            externalCancellable.cancel()
                            internalCancellable.cancel()
                        }
                    } catch {
                        subscriber.yield(throwing: error)
                    }
                }
            }
            setUpSources()
            return SharedSubscription {
                cancellable.withLock { $0?.cancel() }
            }
        }

        private func save(data: Data, url: URL, modificationDates: inout [Date]) throws {
            try storage.save(data, url)
            if let modificationDate = try storage.attributesOfItemAtPath(url.path)[.modificationDate]
                as? Date
            {
                modificationDates.append(modificationDate)
            }
        }

        public func save(_ value: Value, context: SaveContext, continuation: SaveContinuation) {
            do {
                let workItem: DispatchWorkItem? = try state.withValue { state in
                    let data = try encode(value)
                    switch context {
                    case .didSet:
                        guard state.workItem == nil
                        else {
                            state.value = value
                            state.continuations.append(continuation)
                            return nil
                        }
                        try save(data: data, url: url, modificationDates: &state.modificationDates)
                        continuation.resume()
                        let workItem = DispatchWorkItem { [weak self] in
                            guard let self else { return }
                            self.state.withValue { state in
                                defer {
                                    state.value = nil
                                    state.workItem = nil
                                }
                                guard
                                    let value = state.value,
                                    let data = try? self.encode(value)
                                else { return }
                                let result = Result {
                                    try self.save(
                                        data: data,
                                        url: self.url,
                                        modificationDates: &state.modificationDates
                                    )
                                }
                                for continuation in state.continuations {
                                    continuation.resume(with: result)
                                }
                                state.continuations.removeAll()
                            }
                        }
                        state.workItem = workItem
                        return workItem

                    case .userInitiated:
                        state.cancelWorkItem()
                        try storage.save(data, url)
                        continuation.resume()
                        return nil
                    }
                }
                if let workItem {
                    storage.asyncAfter(.seconds(1), workItem)
                }
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    extension FileStorageDependencyKey {
        static var liveValue: FileStorage {
            .fileSystem
        }
        static var previewValue: FileStorage {
            .inMemory
        }
        static var testValue: FileStorage {
            .inMemory
        }
    }

    extension FileStorage {

        public static let fileSystem = Self(
            id: AnyHashableSendable(DispatchQueue.main),
            async: { DispatchQueue.main.async(execute: $0) },
            asyncAfter: { DispatchQueue.main.asyncAfter(deadline: .now() + $0, execute: $1) },
            attributesOfItemAtPath: {
                try [.modificationDate: Files.modification(at: URL(fileURLWithPath: $0))]
            },
            createDirectory: {
                try Files.create(folder: $0, intermediates: $1)
            },
            fileExists: { Files.exists(at: $0) },
            fileSystemSource: {
                let fileDescriptor = open($0.path, O_EVTONLY)
                guard fileDescriptor != -1 else {
                    struct FileDescriptorError: Swift.Error {}
                    throw FileDescriptorError()
                }
                let source = DispatchSource.makeFileSystemObjectSource(
                    fileDescriptor: fileDescriptor,
                    eventMask: $1,
                    queue: DispatchQueue.main
                )
                source.setEventHandler(handler: $2)
                source.setCancelHandler {
                    close(source.handle)
                }
                source.resume()
                return SharedSubscription {
                    source.cancel()
                }
            },
            load: { url in
                var data = try Files.read(at: url)
                if data == .stub {
                    data = Data()
                    try Files.write(data, to: url)
                }
                return data
            },
            save: { data, url in
                try Files.write(data, to: url)
            }
        )

        public static var inMemory: Self {
            inMemory(fileSystem: LockIsolated([:]))
        }

        @_spi(Internals) public static func inMemory(
            fileSystem: LockIsolated<[URL: Data]>,
            async: @escaping @Sendable (DispatchWorkItem) -> Void = { $0.perform() },
            asyncAfter: @escaping @Sendable (DispatchTimeInterval, DispatchWorkItem) -> Void = {
                _,
                workItem in workItem.perform()
            }
        ) -> Self {
            return Self(
                id: AnyHashableSendable(ObjectIdentifier(fileSystem)),
                async: async,
                asyncAfter: asyncAfter,
                attributesOfItemAtPath: { _ in [:] },
                createDirectory: { _, _ in },
                fileExists: { fileSystem.keys.contains($0) },
                fileSystemSource: { _, event, _ in
                    guard event.contains(.write)
                    else { return SharedSubscription {} }
                    return SharedSubscription {}
                },
                load: {
                    guard let data = fileSystem[$0]
                    else {
                        struct LoadError: Swift.Error {}
                        throw LoadError()
                    }
                    return data
                },
                save: { data, url in
                    fileSystem.withValue { $0[url] = data }
                }
            )
        }

        public static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.id == rhs.id
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }
    }

    extension FileStorageKey.State {
        mutating func cancelWorkItem() {
            value = nil
            workItem?.cancel()
            workItem = nil
        }
    }
#endif
