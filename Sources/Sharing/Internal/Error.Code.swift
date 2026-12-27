internal import Kernel

#if os(Windows)
    internal import WinSDK

    extension Error::Error.Code {
        var number: DWORD? { win32 }
    }
#else
    extension Error::Error.Code {
        var number: Int32? { posix }
    }
#endif
