internal import Kernel

#if os(Windows)
    internal import WinSDK

    extension Path.Resolution.Error {
        var number: DWORD {
            switch self {
            case .notFound: DWORD(ERROR_FILE_NOT_FOUND)
            case .exists: DWORD(ERROR_ALREADY_EXISTS)
            case .isDirectory, .notDirectory: DWORD(ERROR_DIRECTORY)
            case .notEmpty: DWORD(ERROR_DIR_NOT_EMPTY)
            case .loop: DWORD(ERROR_CANT_RESOLVE_FILENAME)
            case .crossDevice: DWORD(ERROR_NOT_SAME_DEVICE)
            case .nameTooLong: DWORD(ERROR_FILENAME_EXCED_RANGE)
            }
        }
    }
#endif
