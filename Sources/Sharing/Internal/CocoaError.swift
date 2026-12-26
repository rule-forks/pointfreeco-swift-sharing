internal import Foundation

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
        self.init(kind, at: url, cause: cause)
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
        self.init(kind, at: url, cause: cause, isFolder: isFolder)
    }

    init(_ kind: Code, at url: URL, cause: POSIXErrorCode? = nil, isFolder: Bool = false) {
        var info: [String: Any] = [NSFilePathErrorKey: url.path, NSURLErrorKey: url]
        info[NSUnderlyingErrorKey] = cause.map { POSIXError($0) }
        info["NSUserStringVariant"] = isFolder ? ["Folder"] : nil
        self.init(kind, userInfo: info)
    }
}
