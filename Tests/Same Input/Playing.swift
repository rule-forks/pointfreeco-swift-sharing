import Foundation
import Sharing

/// One plan played on one key. What it gives is the value and both errors after each step, and on a file also what then
/// stands in the folder.
enum Playing {
    struct Broken: Error {}

    static func memory(_ plan: Plan) throws -> String {
        try waited { @MainActor in
            let name = UUID().uuidString
            let shared = Shared(wrappedValue: plan.initial, .inMemory(name))
            var rows = [row(shared, in: name)]
            for step in plan.steps {
                switch step {
                case .set(let word): shared.withLock { $0 = word }
                case .load: try? await shared.load()
                case .save: try? await shared.save()
                case .write(let word): Shared(wrappedValue: "", .inMemory(name)).withLock { $0 = word }
                }
                rows.append(row(shared, in: name))
            }
            return rows.joined(separator: "\n")
        }
    }

    @MainActor
    static func row(_ shared: Shared<String>, in folder: String) -> String {
        let value = shared.wrappedValue
        return "\(value.prefix(20)) \(value.utf8.count); load \(told(shared.loadError, in: folder)); save \(told(shared.saveError, in: folder))"
    }

    /// The domain, the code, the path, the message and the system's error beneath it, without the folder's name, which is
    /// another one in each run.
    static func told(_ error: (any Error)?, in folder: String) -> String {
        guard let error else { return "-" }
        guard let error = error as? CocoaError else { return "\(type(of: error))" }
        let cause = (error.userInfo[NSUnderlyingErrorKey] as? any Error).map { "\(($0 as NSError).domain) \(($0 as NSError).code)" } ?? "-"
        let path = error.userInfo[NSFilePathErrorKey] as? String ?? "-"
        return "\(error.code.rawValue) \(path) \(error.localizedDescription) \(cause)"
            .replacingOccurrences(of: folder, with: "")
            .replacingOccurrences(of: URL(fileURLWithPath: folder).lastPathComponent, with: "folder")
    }
}

#if canImport(AppKit) || canImport(UIKit) || canImport(WatchKit)
    extension Playing {
        static func file(_ plan: Plan) throws -> String {
            try waited { @MainActor in
                let files = FileManager.default
                let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
                defer {
                    try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
                    try? files.removeItem(at: folder)
                }
                let url = try plan.prepare(in: folder)
                return await rows(plan, at: url, in: folder).joined(separator: "\n")
            }
        }

        @MainActor
        private static func rows(_ plan: Plan, at url: URL, in folder: URL) async -> [String] {
            let shared = Shared(
                wrappedValue: plan.initial,
                .fileStorage(
                    url,
                    decode: { data in
                        guard data != Data("broken".utf8) else { throw Broken() }
                        return String(decoding: data, as: UTF8.self)
                    },
                    encode: { Data($0.utf8) }
                )
            )
            var rows = [row(shared, in: folder.path), listing(of: folder)]
            for step in plan.steps {
                switch step {
                case .set(let word):
                    shared.withLock { $0 = word }
                    rows.append(row(shared, in: folder.path))
                    // This also ends the second in which the key holds back the next save, so no plan waits for a clock.
                    await save(shared, &rows)
                case .load:
                    do { try await shared.load() } catch { rows.append("load threw \(told(error, in: folder.path))") }
                case .save: await save(shared, &rows)
                case .write(let word):
                    // From outside, and read at once: when the watch tells of it is the system's choice.
                    try? Data(word.utf8).write(to: url)
                    do { try await shared.load() } catch { rows.append("load threw \(told(error, in: folder.path))") }
                }
                rows.append(row(shared, in: folder.path))
                rows.append(listing(of: folder))
            }
            return rows

            func save(_ shared: Shared<String>, _ rows: inout [String]) async {
                do { try await shared.save() } catch { rows.append("save threw \(told(error, in: folder.path))") }
            }
        }

        private static func listing(of folder: URL) -> String {
            let files = FileManager.default
            return ((try? files.subpathsOfDirectory(atPath: folder.path)) ?? []).sorted().map { name in
                let path = folder.appendingPathComponent(name).path
                guard let found = try? files.attributesOfItem(atPath: path) else { return "\(name) ?" }
                let bytes = found[.type] as? FileAttributeType == .typeRegular ? files.contents(atPath: path) : nil
                let text = bytes.map { "\($0.count) \(String(decoding: $0.prefix(20), as: UTF8.self))" } ?? "-"
                return "\(name) \(found[.type]!) \(found[.posixPermissions]!) \(found[.referenceCount]!) \(text)"
            }
            .joined(separator: "; ")
        }
    }

    extension Plan {
        func prepare(in folder: URL) throws -> URL {
            let files = FileManager.default
            let target = folder.appendingPathComponent("target")
            let other = folder.appendingPathComponent("other")
            let data = Data(content.utf8)
            func made(_ mode: Int) throws {
                try data.write(to: target)
                try files.setAttributes([.posixPermissions: mode], ofItemAtPath: target.path)
            }
            switch start {
            case .missing: break
            case .empty: try Data().write(to: target)
            case .stub: try Data("co.pointfree.Sharing.FileStorage.stub".utf8).write(to: target)
            case .text: try data.write(to: target)
            case .broken: try Data("broken".utf8).write(to: target)
            case .folder: try files.createDirectory(at: target, withIntermediateDirectories: true)
            case .link:
                try data.write(to: other)
                try files.createSymbolicLink(at: target, withDestinationURL: other)
            case .dangling: try files.createSymbolicLink(at: target, withDestinationURL: other)
            case .hard:
                try data.write(to: other)
                try files.linkItem(at: other, to: target)
            case .private_: try made(0o600)
            case .executable: try made(0o755)
            case .readOnly: try made(0o444)
            case .unreadable: try made(0o000)
            case .orphan: return folder.appendingPathComponent("a").appendingPathComponent("b").appendingPathComponent("file")
            case .below:
                try data.write(to: target)
                return target.appendingPathComponent("file")
            case .astray:
                try files.createSymbolicLink(at: target, withDestinationURL: other)
                return target.appendingPathComponent("file")
            case .closed:
                try data.write(to: target)
                try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
            case .long: return folder.appendingPathComponent(String(repeating: "n", count: 300))
            case .spaced: return folder.appendingPathComponent("a name with é, 語 and %20")
            }
            return target
        }
    }
#endif
