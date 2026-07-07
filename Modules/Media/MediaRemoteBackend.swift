import AppKit
import Foundation
import os.log

final class MediaRemoteBackend: NSObject, NowPlayingBackend {
    var onChange: ((NowPlayingInfo?) -> Void)?

    private typealias GetNowPlayingInfo = @convention(c) (DispatchQueue, @escaping (CFDictionary?) -> Void) -> Void
    private typealias GetApplicationIsPlaying = @convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void
    private typealias GetApplicationDisplayID = @convention(c) (DispatchQueue, @escaping (CFString?) -> Void) -> Void
    private typealias RegisterNotifications = @convention(c) (DispatchQueue) -> Void
    private typealias UnregisterNotifications = @convention(c) (DispatchQueue) -> Void
    private typealias SendCommand = @convention(c) (UInt32, CFDictionary?) -> Void
    private typealias SetElapsedTime = @convention(c) (Double) -> Void

    private enum Command: UInt32 {
        case play = 0
        case pause = 1
        case togglePlayPause = 2
        case stop = 3
        case nextTrack = 4
        case previousTrack = 5
        case toggleShuffle = 6
        case toggleRepeat = 7
        case startForwardSeek = 8
        case endForwardSeek = 9
        case startBackwardSeek = 10
        case endBackwardSeek = 11
    }

    private let callbackQueue = DispatchQueue(label: "ai.underhang.mediaremote.callback")
    private var handle: UnsafeMutableRawPointer?
    private var getNowPlayingInfo: GetNowPlayingInfo?
    private var getApplicationIsPlaying: GetApplicationIsPlaying?
    private var getApplicationDisplayID: GetApplicationDisplayID?
    private var registerNotifications: RegisterNotifications?
    private var unregisterNotifications: UnregisterNotifications?
    private var sendCommand: SendCommand?
    private var setElapsedTime: SetElapsedTime?
    private var isStarted = false

    override init() {
        super.init()
        loadFunctions()
    }

    deinit {
        stop()
        if let handle {
            dlclose(handle)
        }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        guard functionsAvailable else {
            publish(nil)
            return
        }
        registerNotifications?(callbackQueue)
        installNotificationObservers()
        refresh()
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false
        unregisterObservers()
        unregisterNotifications?(callbackQueue)
    }

    func playPause() {
        sendCommand?(Command.togglePlayPause.rawValue, nil)
    }

    func next() {
        sendCommand?(Command.nextTrack.rawValue, nil)
    }

    func previous() {
        sendCommand?(Command.previousTrack.rawValue, nil)
    }

    func seek(to time: TimeInterval) {
        setElapsedTime?(time)
    }

    func toggleShuffle() {
        sendCommand?(Command.toggleShuffle.rawValue, nil)
    }

    func toggleRepeat() {
        sendCommand?(Command.toggleRepeat.rawValue, nil)
    }

    private var functionsAvailable: Bool {
        getNowPlayingInfo != nil &&
        getApplicationIsPlaying != nil &&
        getApplicationDisplayID != nil &&
        registerNotifications != nil &&
        unregisterNotifications != nil &&
        sendCommand != nil &&
        setElapsedTime != nil
    }

    private func loadFunctions() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        handle = dlopen(path, RTLD_NOW)
        guard let handle else {
            os_log("UnderHang: MediaRemote framework unavailable", type: .error)
            return
        }
        getNowPlayingInfo = loadFunction(handle, name: "MRMediaRemoteGetNowPlayingInfo")
        getApplicationIsPlaying = loadFunction(handle, name: "MRMediaRemoteGetNowPlayingApplicationIsPlaying")
        getApplicationDisplayID = loadFunction(handle, name: "MRMediaRemoteGetNowPlayingApplicationDisplayID")
        registerNotifications = loadFunction(handle, name: "MRMediaRemoteRegisterForNowPlayingNotifications")
        unregisterNotifications = loadFunction(handle, name: "MRMediaRemoteUnregisterForNowPlayingNotifications")
        sendCommand = loadFunction(handle, name: "MRMediaRemoteSendCommand")
        setElapsedTime = loadFunction(handle, name: "MRMediaRemoteSetElapsedTime")
    }

    private func loadFunction<T>(_ handle: UnsafeMutableRawPointer, name: String) -> T? {
        guard let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: T.self)
    }

    private func installNotificationObservers() {
        let center = CFNotificationCenterGetLocalCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let backend = Unmanaged<MediaRemoteBackend>.fromOpaque(observer).takeUnretainedValue()
                backend.refresh()
            },
            "kMRMediaRemoteNowPlayingInfoDidChangeNotification" as CFString,
            nil,
            .deliverImmediately
        )
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let backend = Unmanaged<MediaRemoteBackend>.fromOpaque(observer).takeUnretainedValue()
                backend.refresh()
            },
            "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification" as CFString,
            nil,
            .deliverImmediately
        )
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let backend = Unmanaged<MediaRemoteBackend>.fromOpaque(observer).takeUnretainedValue()
                backend.refresh()
            },
            "kMRMediaRemoteNowPlayingApplicationDidChangeNotification" as CFString,
            nil,
            .deliverImmediately
        )
    }

    private func unregisterObservers() {
        let center = CFNotificationCenterGetLocalCenter()
        CFNotificationCenterRemoveEveryObserver(center, Unmanaged.passUnretained(self).toOpaque())
    }

    private func refresh() {
        guard let getNowPlayingInfo, let getApplicationIsPlaying, let getApplicationDisplayID else {
            publish(nil)
            return
        }

        let group = DispatchGroup()
        var infoDictionary: [String: Any]?
        var playing = false
        var displayID: String?

        group.enter()
        getNowPlayingInfo(callbackQueue) { dictionary in
            infoDictionary = dictionary as? [String: Any]
            group.leave()
        }

        group.enter()
        getApplicationIsPlaying(callbackQueue) { isPlaying in
            playing = isPlaying
            group.leave()
        }

        group.enter()
        getApplicationDisplayID(callbackQueue) { value in
            displayID = value as String?
            group.leave()
        }

        group.notify(queue: callbackQueue) { [weak self] in
            guard let self else { return }
            guard let dictionary = infoDictionary, let title = self.stringValue(dictionary["kMRMediaRemoteNowPlayingInfoTitle"]) else {
                self.publish(nil)
                return
            }

            let elapsed = self.doubleValue(dictionary["kMRMediaRemoteNowPlayingInfoElapsedTime"]) ?? 0
            let duration = self.doubleValue(dictionary["kMRMediaRemoteNowPlayingInfoDuration"]) ?? 0
            let playbackRate = self.doubleValue(dictionary["kMRMediaRemoteNowPlayingInfoPlaybackRate"]) ?? (playing ? 1 : 0)
            let isPlaying = playbackRate > 0 || playing

            let info = NowPlayingInfo(
                title: title,
                artist: self.stringValue(dictionary["kMRMediaRemoteNowPlayingInfoArtist"]),
                album: self.stringValue(dictionary["kMRMediaRemoteNowPlayingInfoAlbum"]),
                artwork: self.dataValue(dictionary["kMRMediaRemoteNowPlayingInfoArtworkData"]),
                elapsed: elapsed,
                duration: duration,
                isPlaying: isPlaying,
                appBundleID: displayID,
                trackNumber: self.intValue(dictionary["kMRMediaRemoteNowPlayingInfoTrackNumber"]),
                totalTrackCount: self.intValue(dictionary["kMRMediaRemoteNowPlayingInfoTotalTrackCount"])
            )
            self.publish(info)
        }
    }

    private func publish(_ info: NowPlayingInfo?) {
        DispatchQueue.main.async { [weak self] in
            self?.onChange?(info)
        }
    }

    private func stringValue(_ value: Any?) -> String? {
        switch value {
        case let string as String:
            return string.isEmpty ? nil : string
        case let nsString as NSString:
            let string = nsString as String
            return string.isEmpty ? nil : string
        default:
            return nil
        }
    }

    private func dataValue(_ value: Any?) -> Data? {
        switch value {
        case let data as Data:
            return data
        case let nsData as NSData:
            return nsData as Data
        case let string as String:
            return Data(base64Encoded: string)
        case let nsString as NSString:
            return Data(base64Encoded: nsString as String)
        default:
            return nil
        }
    }

    private func doubleValue(_ value: Any?) -> TimeInterval? {
        switch value {
        case let number as NSNumber:
            return number.doubleValue
        case let string as String:
            return Double(string)
        default:
            return nil
        }
    }

    private func intValue(_ value: Any?) -> Int? {
        switch value {
        case let number as NSNumber:
            return number.intValue
        case let string as String:
            return Int(string)
        default:
            return nil
        }
    }
}
