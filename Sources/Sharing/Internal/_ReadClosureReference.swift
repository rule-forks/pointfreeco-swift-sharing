import Dependencies
import Foundation
import IssueReporting
import PerceptionCore

#if canImport(Combine)
    import Combine
#endif

final class _ReadClosureReference<Base: Reference, Value>:
    Reference,
    Observable
{
    private let base: Base
    private let body: @Sendable (Base.Value) -> Value

    init(base: Base, body: @escaping @Sendable (Base.Value) -> Value) {
        self.base = base
        self.body = body
    }

    #if canImport(Combine)
        var publisher: any Publisher<Value, Never> {
            func open(_ publisher: some Publisher<Base.Value, Never>) -> any Publisher<Value, Never> {
                publisher.map(body)
            }
            return open(base.publisher)
        }
    #endif
}

extension _ReadClosureReference {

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
        body(base.wrappedValue)
    }

    func load() async throws {
        try await base.load()
    }

    func touch() {
        base.touch()
    }

    var description: String {
        ".map(\(base.description), as: \(Value.self).self)"
    }
}
