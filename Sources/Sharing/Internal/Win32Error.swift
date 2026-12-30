#if os(Windows)
    internal import WinSDK

    struct Win32Error: Swift.Error {
        let code: DWORD
    }
#endif
