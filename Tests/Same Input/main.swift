import Foundation

// The file key tells of a change on the main queue, so the main thread serves it and the plans are played from another.
Thread.detachNewThread {
    #if canImport(AppKit) || canImport(UIKit) || canImport(WatchKit)
        let operations: [(name: String, run: (Plan) throws -> String)] = [
            ("play on a file", { try Playing.file($0) }),
            ("play in memory", { try Playing.memory($0) }),
        ]
    #else
        let operations: [(name: String, run: (Plan) throws -> String)] = [
            ("play in memory", { try Playing.memory($0) })
        ]
    #endif
    Same(make: Plan.init, show: \.text, causes: Plan.causes, operations: operations).run()
    exit(0)
}
dispatchMain()
