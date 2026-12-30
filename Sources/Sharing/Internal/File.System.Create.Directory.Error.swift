internal import File
internal import File_System
internal import Kernel

#if os(Windows)
    internal import WinSDK

    extension File.System.Create.Directory.Error {
        var number: DWORD? {
            switch self {
            case .mkdir(.notFound): DWORD(ERROR_PATH_NOT_FOUND)
            case .mkdir(.permission): DWORD(ERROR_ACCESS_DENIED)
            case .mkdir(.exists): DWORD(ERROR_ALREADY_EXISTS)
            case .mkdir(.notDirectory): DWORD(ERROR_DIRECTORY)
            case .mkdir(.readOnly): DWORD(ERROR_WRITE_PROTECT)
            case .mkdir(.noSpace): DWORD(ERROR_DISK_FULL)
            case .mkdir(.loop): DWORD(ERROR_CANT_RESOLVE_FILENAME)
            case .mkdir(.nameTooLong): DWORD(ERROR_FILENAME_EXCED_RANGE)
            case .mkdir(.platform(let error)): error.code.number
            }
        }

        var isThroughFile: Bool { self == .mkdir(.notDirectory) }

        var numberThroughFile: DWORD? { DWORD(ERROR_ALREADY_EXISTS) }
    }
#else
    extension File.System.Create.Directory.Error {
        var number: Int32? { code.number }

        var isThroughFile: Bool { code == .ENOTDIR }

        var numberThroughFile: Int32? { number }
    }
#endif
