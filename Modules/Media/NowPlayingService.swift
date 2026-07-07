import SwiftUI

@MainActor
final class NowPlayingService: ObservableObject {
    static let shared = NowPlayingService()

    @Published private(set) var nowPlaying: NowPlayingInfo?
    @Published private(set) var accentColor: Color = .surfaceElevated

    private let backend: NowPlayingBackend

    private init() {
        backend = NowPlayingBackendFactory.make()
        backend.onChange = { [weak self] info in
            Task { @MainActor in
                self?.apply(info)
            }
        }
        backend.start()
    }

    deinit {
        backend.stop()
    }

    func playPause() {
        backend.playPause()
    }

    func next() {
        backend.next()
    }

    func previous() {
        backend.previous()
    }

    func seek(to time: TimeInterval) {
        backend.seek(to: time)
    }

    func toggleShuffle() {
        backend.toggleShuffle()
    }

    func toggleRepeat() {
        backend.toggleRepeat()
    }

    private func apply(_ info: NowPlayingInfo?) {
        nowPlaying = info
        accentColor = DominantColorExtractor.color(from: info?.artwork)
    }
}
