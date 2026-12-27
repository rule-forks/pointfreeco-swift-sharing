import Dependencies
import Foundation
import IssueReporting
public import PerceptionCore

#if canImport(Combine)
    public import Combine
#endif

@_spi(References)
public protocol Reference<Value>:
    AnyObject,
    CustomStringConvertible,
    Sendable,
    Perceptible
{
    associatedtype Value

    var id: ObjectIdentifier { get }
    var isLoading: Bool { get }
    var loadError: (any Swift.Error)? { get }
    var wrappedValue: Value { get }
    func load() async throws
    func touch()
    #if canImport(Combine)
        var publisher: any Publisher<Value, Never> { get }
    #endif
}

@_spi(References)
public protocol MutableReference<Value>: Reference, Equatable {
    var saveError: (any Swift.Error)? { get }
    var snapshot: Value? { get }
    func withLock<R>(_ body: (inout Value) throws -> R) rethrows -> R
    func takeSnapshot(
        _ value: Value,
        fileID: StaticString,
        filePath: StaticString,
        line: UInt,
        column: UInt
    )
    func save() async throws
}
