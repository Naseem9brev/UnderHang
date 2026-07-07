import SwiftUI

struct NowPlayingInfo: Equatable {
    var title: String
    var artist: String?
    var album: String?
    var artwork: Data?
    var elapsed: TimeInterval
    var duration: TimeInterval
    var isPlaying: Bool
    var appBundleID: String?
    var trackNumber: Int?
    var totalTrackCount: Int?
}
