internal import Foundation

#if os(Windows)
    internal import WinSDK

    extension CocoaError {

        init(reading url: URL, code: DWORD?) {
            let kind: Code =
                switch code ?? 0 {
                case DWORD(ERROR_FILE_NOT_FOUND), DWORD(ERROR_PATH_NOT_FOUND), DWORD(ERROR_INVALID_DRIVE):
                    .fileReadNoSuchFile

                case DWORD(ERROR_ACCESS_DENIED), DWORD(ERROR_INVALID_ACCESS), DWORD(ERROR_SHARING_VIOLATION):
                    .fileReadNoPermission

                case DWORD(ERROR_INVALID_NAME), DWORD(ERROR_LABEL_TOO_LONG), DWORD(ERROR_BAD_PATHNAME),
                    DWORD(ERROR_FILENAME_EXCED_RANGE), DWORD(ERROR_DIRECTORY):
                    .fileReadInvalidFileName

                default: .fileReadUnknown
                }
            self.init(kind, at: url, cause: Self.cause(code))
        }

        init(writing url: URL, code: DWORD?, isFolder: Bool = false) {
            let kind: Code =
                switch code ?? 0 {
                case DWORD(ERROR_FILE_NOT_FOUND), DWORD(ERROR_PATH_NOT_FOUND), DWORD(ERROR_INVALID_DRIVE):
                    .fileNoSuchFile

                case DWORD(ERROR_ACCESS_DENIED), DWORD(ERROR_INVALID_ACCESS), DWORD(ERROR_SHARING_VIOLATION):
                    .fileWriteNoPermission

                case DWORD(ERROR_INVALID_NAME), DWORD(ERROR_LABEL_TOO_LONG), DWORD(ERROR_BAD_PATHNAME),
                    DWORD(ERROR_FILENAME_EXCED_RANGE), DWORD(ERROR_DIRECTORY):
                    .fileWriteInvalidFileName

                case DWORD(ERROR_DISK_FULL), DWORD(ERROR_DISK_RESOURCES_EXHAUSTED): .fileWriteOutOfSpace
                case DWORD(ERROR_WRITE_FAULT): .fileWriteVolumeReadOnly
                case DWORD(ERROR_FILE_EXISTS), DWORD(ERROR_ALREADY_EXISTS): .fileWriteFileExists
                default: .fileWriteUnknown
                }
            let cause = isFolder ? Self.posixCause(code) : Self.cause(code)
            self.init(kind, at: url, cause: cause, isFolder: isFolder)
        }

        private static func cause(_ code: DWORD?) -> (any Swift.Error)? {
            code.map { Win32Error(code: $0) }
        }

        private static func posixCause(_ code: DWORD?) -> (any Swift.Error)? {
            switch code ?? 0 {
            case DWORD(ERROR_FILE_NOT_FOUND), DWORD(ERROR_PATH_NOT_FOUND), DWORD(ERROR_INVALID_DRIVE):
                POSIXError(.ENOENT)

            case DWORD(ERROR_ACCESS_DENIED), DWORD(ERROR_INVALID_ACCESS), DWORD(ERROR_SHARING_VIOLATION):
                POSIXError(.EACCES)

            default: Self.cause(code)
            }
        }
    }
#else
    extension CocoaError {

        init(reading url: URL, code: Int32?) {
            let cause = code.flatMap(POSIXErrorCode.init(rawValue:))
            let kind: Code =
                switch cause {
                case .ENOENT: .fileReadNoSuchFile
                case .EACCES, .EPERM: .fileReadNoPermission
                case .ENAMETOOLONG: .fileReadInvalidFileName
                case .EFBIG: .fileReadTooLarge
                default: .fileReadUnknown
                }
            self.init(kind, at: url, cause: cause.map { POSIXError($0) })
        }

        init(writing url: URL, code: Int32?, isFolder: Bool = false) {
            let cause = code.flatMap(POSIXErrorCode.init(rawValue:))
            let kind: Code =
                switch cause {
                case .ENOENT: .fileNoSuchFile
                case .EACCES, .EPERM: .fileWriteNoPermission
                case .ENAMETOOLONG: .fileWriteInvalidFileName
                case .ENOSPC, .EDQUOT: .fileWriteOutOfSpace
                case .EROFS: .fileWriteVolumeReadOnly
                case .EEXIST: .fileWriteFileExists
                default: .fileWriteUnknown
                }
            self.init(kind, at: url, cause: cause.map { POSIXError($0) }, isFolder: isFolder)
        }
    }
#endif

extension CocoaError {

    init(_ kind: Code, at url: URL, cause: (any Swift.Error)? = nil, isFolder: Bool = false) {
        var info: [String: Any] = [NSFilePathErrorKey: url.path, NSURLErrorKey: url]
        info[NSUnderlyingErrorKey] = cause
        info["NSUserStringVariant"] = isFolder ? ["Folder"] : nil
        self.init(kind, userInfo: info)
    }
}
