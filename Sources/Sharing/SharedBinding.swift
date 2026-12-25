#if canImport(SwiftUI)
    import Observation
    public import SwiftUI

    extension Binding {
        @MainActor
        public init(_ base: Shared<Value>) {
            func open(_ reference: some MutableReference & Observable) -> Binding<Value>? {
                @SwiftUI.Bindable var reference = reference
                return $reference._wrappedValue as? Binding<Value>
            }
            let reference = base.reference
            if let observable = reference as? any MutableReference & Observable, let binding = open(observable) {
                self = binding
            } else {
                self.init(
                    get: { reference._wrappedValue },
                    set: { reference._wrappedValue = $0 }
                )
            }
        }
    }

    extension MutableReference {
        @_spi(References)
        public var _wrappedValue: Value {
            get { wrappedValue }
            set { withLock { $0 = newValue } }
        }
    }
#endif
