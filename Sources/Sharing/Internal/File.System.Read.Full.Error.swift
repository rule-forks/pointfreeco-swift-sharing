internal import File
internal import File_System
internal import Kernel

#if os(Windows)
    internal import WinSDK

    extension File.System.Read.Full.Error {
        var number: DWORD? {
            switch self {
            case .open(.path(let error)): error.number
            case .open(.handle(let error)): error.code.number
            case .open(.platform(let error)): error.code.number
            case .stat(.handle(let error)): error.code.number
            case .stat(.platform(let error)): error.code.number
            case .read(let error): error.code.number
            case .isDirectory: DWORD(ERROR_ACCESS_DENIED)
            }
        }
    }
#else
    extension File.System.Read.Full.Error {
        var number: Int32? { code.number }
    }
#endif
