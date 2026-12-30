import Foundation
import Testing

import Sharing

@Suite struct `Files Tests` {

    static let data = Data("new".utf8)

    struct Outcome: Equatable {
        var given: Data?
        var kind: Int?
        var cause: Int?
        var path: String?
        var message: String?

        init(in folder: URL, _ work: () throws -> Data?) {
            switch Result(catching: work) {
            case .success(let data): given = data
            case .failure(let error):
                let error = error as NSError
                kind = error.code
                cause = (error.userInfo[NSUnderlyingErrorKey] as? any Error).map { ($0 as NSError).code }
                // On macOS the message names the folder, which has another name in each run.
                message = error.localizedDescription.replacingOccurrences(of: folder.lastPathComponent, with: "folder")
                // The long name is shortened so that a difference stays readable in a log.
                path = (error.userInfo[NSFilePathErrorKey] as? String)?
                    .replacingOccurrences(of: folder.path, with: "")
                    .replacingOccurrences(of: State.longName, with: "long")
            }
        }
    }

    // What stands at the path before the call: each entry makes it in a folder of its own.
    enum State: CaseIterable {
        static let longName = String(repeating: "n", count: 300)

        case missing, empty, plain, folder, link, dangling, hard, executable, closed, below, deep, orphan, long

        func prepare(in folder: URL) throws -> URL {
            let files = FileManager.default
            let target = folder.appendingPathComponent("target")
            let other = folder.appendingPathComponent("other")
            let old = Data("old".utf8)
            switch self {
            case .missing: break
            case .empty: try Data().write(to: target)
            case .plain: try old.write(to: target)
            case .folder: try files.createDirectory(at: target, withIntermediateDirectories: true)

            case .link:
                try old.write(to: other)
                try files.createSymbolicLink(at: target, withDestinationURL: other)

            case .dangling: try files.createSymbolicLink(at: target, withDestinationURL: other)

            case .hard:
                try old.write(to: other)
                try files.linkItem(at: other, to: target)

            case .executable, .closed:
                try old.write(to: target)
                try files.setAttributes([.posixPermissions: self == .closed ? 0o600 : 0o755], ofItemAtPath: target.path)

            case .below:
                try old.write(to: target)
                return target.appendingPathComponent("file")

            case .deep:
                try old.write(to: target)
                return target.appendingPathComponent("a").appendingPathComponent("b")

            case .orphan: return folder.appendingPathComponent("absent").appendingPathComponent("file")
            case .long: return folder.appendingPathComponent(Self.longName)
            }
            return target
        }
    }

    static func listing(of folder: URL) throws -> [String] {
        try FileManager.default.subpathsOfDirectory(atPath: folder.path).sorted().map { name in
            let path = folder.appendingPathComponent(name).path
            let attributes = try FileManager.default.attributesOfItem(atPath: path)
            let isFile = attributes[.type] as? FileAttributeType == .typeRegular
            let text = isFile ? try String(contentsOfFile: path, encoding: .utf8) : "-"
            return "\(name) \(attributes[.type]!) \(attributes[.posixPermissions]!) \(attributes[.referenceCount]!) \(text)"
        }
    }

    static func same(
        _ state: State,
        ours: @escaping (URL) throws -> Data?,
        theirs: @escaping (URL) throws -> Data?
    ) throws {
        var outcomes: [Outcome] = []
        var listings: [[String]] = []
        for work in [ours, theirs] {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let url = try state.prepare(in: folder)
            outcomes.append(Outcome(in: folder) { try work(url) })
            listings.append(try listing(of: folder))
        }
        #expect(outcomes[0] == outcomes[1], "\(state): ours \(outcomes[0]), Foundation's \(outcomes[1])")
        #expect(listings[0] == listings[1])
    }

    @Test(arguments: State.allCases)
    func `reading gives what Foundation gives`(_ state: State) throws {
        try Self.same(state, ours: { try Files.read(at: $0) }, theirs: { try Data(contentsOf: $0) })
    }

    #if canImport(Darwin)
        static let isDarwin = true
    #else
        static let isDarwin = false
    #endif

    // A link is left out: Foundation gives the file that replaces it the link's own mode, open to everybody on Linux.
    // So is a folder on Apple's platforms, where Foundation says that it does not exist.
    @Test(arguments: State.allCases.filter { $0 != .link && $0 != .dangling && !(isDarwin && $0 == .folder) })
    func `writing leaves what Foundation leaves`(_ state: State) throws {
        try Self.same(
            state,
            ours: { url in
                try Files.write(Self.data, to: url)
                return nil
            },
            theirs: { url in
                try Self.data.write(to: url, options: .atomic)
                return nil
            }
        )
    }

    // What the two failures below give. Windows denies a write over a folder, and its underlying error is a system code.
    #if os(Windows)
        static let overFolder = (kind: CocoaError.Code.fileWriteNoPermission, cause: "Win32Error(code: 5)")
        static let overLink = "Win32Error(code: 183)"

        typealias Cause = String

        static func cause(of error: any Error) -> Cause? { "\(error)" }
    #else
        static let overFolder = (kind: CocoaError.Code.fileWriteUnknown, cause: POSIXErrorCode.EISDIR)
        static let overLink = POSIXErrorCode.EEXIST

        typealias Cause = POSIXErrorCode

        static func cause(of error: any Error) -> Cause? { (error as? POSIXError)?.code }
    #endif

    @Test func `writing over a folder says that it is one`() throws {
        try Self.fails(.folder, with: Self.overFolder.kind, Self.overFolder.cause) { try Files.write(Self.data, to: $0) }
    }

    @Test func `creating a folder over a link to nothing says that something is there`() throws {
        try Self.fails(.dangling, with: .fileWriteFileExists, Self.overLink) { try Files.create(folder: $0, intermediates: true) }
    }

    static func fails(
        _ state: State,
        with kind: CocoaError.Code,
        _ cause: Cause,
        _ work: (URL) throws -> Void
    ) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = try state.prepare(in: folder)
        let before = try listing(of: folder)
        let error = #expect(throws: CocoaError.self) { try work(url) }
        #expect(error?.code == kind)
        let underlying = error?.userInfo[NSUnderlyingErrorKey] as? any Error
        #expect(underlying.flatMap(Self.cause) == cause)
        #expect(try listing(of: folder) == before)
    }

    // A link to nothing is left out on Apple's platforms, where Foundation calls it an input/output error.
    @Test(
        arguments: State.allCases.flatMap { state in [(state, true), (state, false)] }
            .filter { !(isDarwin && $0 == (.dangling, true)) }
    )
    func `creating a folder leaves what Foundation leaves`(_ state: State, _ intermediates: Bool) throws {
        try Self.same(
            state,
            ours: { url in
                try Files.create(folder: url, intermediates: intermediates)
                return nil
            },
            theirs: { url in
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: intermediates)
                return nil
            }
        )
    }

    @Test(arguments: State.allCases)
    func `a file is there where Foundation sees one`(_ state: State) throws {
        try Self.same(
            state,
            ours: { Data("\(Files.exists(at: $0))".utf8) },
            theirs: { Data("\(FileManager.default.fileExists(atPath: $0.path))".utf8) }
        )
    }

    @Test(arguments: [State.empty, .plain, .folder, .link, .dangling, .hard])
    func `the date of a file is the one Foundation gives`(_ state: State) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = try state.prepare(in: folder)
        let theirs = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)
        #expect(abs(try Files.modification(at: url).timeIntervalSince(theirs)) < 0.000_01)
    }
}
