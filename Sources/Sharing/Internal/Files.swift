internal import Byte
internal import File
internal import File_System
package import Foundation
internal import Kernel
internal import Path_Foundation_Integration
internal import Time_Foundation_Integration

package enum Files {}

extension Files {

    package static func exists(at url: URL) -> Bool {
        do throws(File.Path.Error) {
            return File.System.Stat.exists(at: try File.Path(url))
        } catch {
            return false
        }
    }

    package static func modification(at url: URL) throws(CocoaError) -> Date {
        let path: File.Path
        do throws(File.Path.Error) { path = try File.Path(url) } catch { throw CocoaError(.fileReadInvalidFileName, at: url) }
        do throws(Kernel.File.Stats.Error) {
            return Date(try File.System.Stat.info(at: path, links: .unfollowed).times.modification)
        } catch {
            let code =
                switch error {
                case .handle(let error): error.code
                case .platform(let error): error.code
                }
            throw CocoaError(reading: url, code: code.number)
        }
    }

    package static func read(at url: URL) throws(CocoaError) -> Data {
        let path: File.Path
        do throws(File.Path.Error) { path = try File.Path(url) } catch { throw CocoaError(.fileReadInvalidFileName, at: url) }
        do throws(File.System.Read.Full.Error) {
            return try File.System.Read.Full.bytes(at: path).withUnsafeBytes { unsafe Data($0) }
        } catch {
            throw CocoaError(reading: url, code: error.number)
        }
    }

    package static func write(_ data: Data, to url: URL) throws(CocoaError) {
        let path: File.Path
        do throws(File.Path.Error) { path = try File.Path(url) } catch { throw CocoaError(.fileWriteInvalidFileName, at: url) }
        do throws(File.System.Write.Atomic.Error) {
            try data.span.bytes { (bytes: borrowing Span<Byte>) throws(File.System.Write.Atomic.Error) in
                try File.System.Write.Atomic.write(bytes, to: path, options: .init(durability: .dataOnly))
            }
        } catch {
            let isFolder =
                switch error {
                case .parentVerificationFailed, .tempFileCreationFailed: true
                default: false
                }
            throw CocoaError(writing: url, code: error.code?.number, isFolder: isFolder)
        }
    }

    package static func create(folder url: URL, intermediates: Bool) throws(CocoaError) {
        let path: File.Path
        do throws(File.Path.Error) { path = try File.Path(url) } catch { throw CocoaError(.fileWriteInvalidFileName, at: url) }
        do throws(File.System.Create.Directory.Error) {
            try File.System.Create.Directory.create(at: path, intermediates: intermediates ? .created : .required)
        } catch {
            guard intermediates && error.isThroughFile else { throw CocoaError(writing: url, code: error.number) }
            throw CocoaError(writing: nearest(to: url), code: error.numberThroughFile)
        }
    }

    private static func nearest(to url: URL) -> URL {
        var below = url
        var above = url.deletingLastPathComponent()
        while above.path.count > 1, !exists(at: above) {
            below = above
            above.deleteLastPathComponent()
        }
        #if canImport(Darwin) || os(Windows)
            return URL(fileURLWithPath: above.path, isDirectory: false)
        #else
            return URL(fileURLWithPath: below.path, isDirectory: false)
        #endif
    }
}
