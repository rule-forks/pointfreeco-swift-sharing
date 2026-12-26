import Foundation
import Testing

import Sharing

@Suite struct Probe {
    static func shown(_ folder: URL, _ work: () throws -> Data?) -> String {
        func told(_ error: any Error) -> String {
            let e = error as NSError
            let info = e.userInfo.map { "\($0.key)=\(($0.value as? NSError).map { told($0) } ?? "\($0.value)")" }.sorted().joined(separator: ",")
            return "\(e.domain)#\(e.code)[\(info)] msg=\(e.localizedDescription)"
        }
        switch Result(catching: work) {
        case .success(let data): return "ok \(data?.count ?? -1)"
        case .failure(let error): return told(error).replacingOccurrences(of: folder.path, with: "F").replacingOccurrences(of: folder.lastPathComponent, with: "L")
        }
    }

    @Test func probe() throws {
        let files = FileManager.default
        typealias Work = (URL) throws -> Data?
        typealias Prepare = (URL) throws -> URL
        let new = Data("new".utf8)
        let works: [(String, Work, Work)] = [
            ("read", { try Files.read(at: $0) }, { try Data(contentsOf: $0) }),
            ("write", { try Files.write(new, to: $0); return nil }, { try new.write(to: $0, options: .atomic); return nil }),
            ("mkdir", { try Files.create(folder: $0, intermediates: false); return nil }, { try files.createDirectory(at: $0, withIntermediateDirectories: false); return nil }),
            ("mkdirs", { try Files.create(folder: $0, intermediates: true); return nil }, { try files.createDirectory(at: $0, withIntermediateDirectories: true); return nil }),
            ("date", { _ = try Files.modification(at: $0); return nil }, { _ = try files.attributesOfItem(atPath: $0.path); return nil }),
        ]
        var states: [(String, Prepare)] = []
        for state in `Files Tests`.State.allCases { states.append(("\(state)", { try state.prepare(in: $0) })) }
        states.append(("full", { folder in
            let url = folder.appendingPathComponent("target")
            try files.createDirectory(at: url.appendingPathComponent("in"), withIntermediateDirectories: true)
            return url
        }))
        states.append(("sealed", { folder in
            let url = folder.appendingPathComponent("target")
            try new.write(to: url)
            try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
            return url
        }))
        states.append(("sealedMissing", { folder in
            try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
            return folder.appendingPathComponent("target")
        }))
        states.append(("sealedDeep", { folder in
            try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
            return folder.appendingPathComponent("a").appendingPathComponent("target")
        }))
        states.append(("unreadable", { folder in
            let url = folder.appendingPathComponent("target")
            try new.write(to: url)
            try files.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
            return url
        }))
        states.append(("belowDeep", { folder in
            try new.write(to: folder.appendingPathComponent("target"))
            return folder.appendingPathComponent("target/a/b")
        }))
        for (name, ours, theirs) in works {
            for (state, prepare) in states {
                let told = try [ours, theirs].map { work in
                    let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                    try files.createDirectory(at: folder, withIntermediateDirectories: true)
                    defer {
                        try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
                        try? files.removeItem(at: folder)
                    }
                    let url = try prepare(folder)
                    return Self.shown(folder) { try work(url) }
                }
                if told[0] != told[1] { print("PROBE \(name) \(state)\nPROBE   ours   \(told[0])\nPROBE   theirs \(told[1])") }
            }
        }
        print("PROBE end \(ProcessInfo.processInfo.operatingSystemVersionString)")
        #expect(Bool(false), "end of the probe")
    }
}
