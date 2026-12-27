#if !os(WASI)
    import Dispatch

    #if canImport(Darwin)
        import Foundation

        extension DispatchQueue {
            static var isMain: Bool { Thread.isMainThread }
        }
    #else
        extension DispatchQueue {
            private static let mainKey: DispatchSpecificKey<Bool> = {
                let key = DispatchSpecificKey<Bool>()
                DispatchQueue.main.setSpecific(key: key, value: true)
                return key
            }()

            static var isMain: Bool { getSpecific(key: mainKey) != nil }
        }
    #endif
#endif
