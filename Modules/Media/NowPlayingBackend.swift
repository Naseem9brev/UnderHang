import Foundation

protocol NowPlayingBackend: AnyObject {
    var onChange: ((NowPlayingInfo?) -> Void)? { get set }

    func start()
    func stop()
    func playPause()
    func next()
    func previous()
    func seek(to time: TimeInterval)
    func toggleShuffle()
    func toggleRepeat()
}

enum NowPlayingBackendFactory {
    static func make() -> NowPlayingBackend {
        if ProcessInfo.processInfo.isAtLeastMacOS15Point4 {
            return AdapterBackend()
        }
        return MediaRemoteBackend()
    }
}

private extension ProcessInfo {
    var isAtLeastMacOS15Point4: Bool {
        let v = operatingSystemVersion
        if v.majorVersion > 15 { return true }
        if v.majorVersion < 15 { return false }
        return v.minorVersion >= 4
    }
}
