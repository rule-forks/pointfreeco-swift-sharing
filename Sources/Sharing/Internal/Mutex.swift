internal import Lock

package struct Mutex<Value: ~Copyable>: ~Copyable {
    // SAFETY: Sharing keeps callbacks and storage behind a lock because its synchronous API reads them from any thread, where an actor would make it async.
    private let lock: Lock<Value>

    package init(_ initialValue: consuming sending Value) {
        lock = Lock(initialValue)
    }
}

extension Mutex: Sendable where Value: ~Copyable {}

extension Mutex where Value: ~Copyable {

    package borrowing func withLock<Result: ~Copyable, Failure: Swift.Error>(
        _ body: (inout sending Value) throws(Failure) -> sending Result
    ) throws(Failure) -> sending Result {
        try lock.withLock(body)
    }
}
