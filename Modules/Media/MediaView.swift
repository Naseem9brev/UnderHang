import AppKit
import SwiftUI

struct MediaView: View {
    @ObservedObject var service: NowPlayingService
    @AppStorage(AppPreferenceKeys.visualizerStyle) private var visualizerStyle = VisualizerStyle.bars.rawValue

    @State private var scrubValue: Double = 0
    @State private var isEditingScrub = false

    var body: some View {
        Group {
            if let info = service.nowPlaying {
                expandedContent(info)
            } else {
                emptyState
            }
        }
        .onChange(of: service.nowPlaying) { _, newValue in
            guard let newValue else {
                scrubValue = 0
                return
            }
            if !isEditingScrub {
                scrubValue = newValue.elapsed
            }
        }
        .onAppear {
            scrubValue = service.nowPlaying?.elapsed ?? 0
        }
    }

    @ViewBuilder
    private func expandedContent(_ info: NowPlayingInfo) -> some View {
        ZStack(alignment: .topLeading) {
            backgroundGradient

            VStack(alignment: .leading, spacing: 10) {
                header(info: info)
                bodyContent(info: info)
            }
            .padding(Metrics.outerPanelPadding)
        }
    }

    private func header(info: NowPlayingInfo) -> some View {
        HStack(alignment: .top, spacing: 12) {
            artwork(info: info)
                .frame(width: 68, height: 68)

            VStack(alignment: .leading, spacing: 4) {
                Text(info.title)
                    .font(Typography.moduleTitle)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(1)

                if let subtitle = subtitleText(info: info) {
                    Text(subtitle)
                        .font(Typography.sessionTitle)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            if let trackCounter = trackCounterText(info: info) {
                Text(trackCounter)
                    .font(Typography.snippet)
                    .foregroundStyle(.textSecondary)
            }
        }
    }

    private func bodyContent(info: NowPlayingInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            progressSection(info: info)
            visualizerSection(info: info)
        }
    }

    private func progressSection(info: NowPlayingInfo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if info.duration > 0 {
                Slider(
                    value: Binding(
                        get: { scrubValue },
                        set: { newValue in
                            scrubValue = newValue
                            if isEditingScrub {
                                service.seek(to: newValue)
                            }
                        }
                    ),
                    in: 0...max(info.duration, 1),
                    onEditingChanged: { editing in
                        isEditingScrub = editing
                        if !editing {
                            service.seek(to: scrubValue)
                        }
                    }
                )
                .tint(service.accentColor)
            }

            HStack {
                Text(format(time: info.elapsed))
                Spacer()
                Text(format(time: info.duration))
            }
            .font(Typography.snippet)
            .foregroundStyle(.textSecondary)
        }
    }

    private func visualizerSection(info: NowPlayingInfo) -> some View {
        ZStack {
            VisualizerView(
                style: visualizerStyle == VisualizerStyle.spectrum.rawValue ? .spectrum : .bars,
                tint: service.accentColor,
                isPlaying: info.isPlaying
            )
            .frame(height: 36)

            HStack(spacing: 18) {
                transportButton(symbol: "shuffle", action: service.toggleShuffle, isBig: false)
                transportButton(symbol: "backward.fill", action: service.previous, isBig: false)
                transportButton(symbol: info.isPlaying ? "pause.fill" : "play.fill", action: service.playPause, isBig: true)
                transportButton(symbol: "forward.fill", action: service.next, isBig: false)
                transportButton(symbol: "repeat", action: service.toggleRepeat, isBig: false)
            }
        }
        .frame(height: 48)
    }

    private func transportButton(symbol: String, action: @escaping () -> Void, isBig: Bool) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: isBig ? 16 : 12, weight: .semibold))
                .foregroundStyle(.textPrimary)
                .frame(width: isBig ? 28 : 20, height: isBig ? 28 : 20)
                .background(isBig ? Color.surfaceElevatedHover : Color.clear)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func artwork(info: NowPlayingInfo) -> some View {
        if let artworkData = info.artwork, let nsImage = NSImage(data: artworkData) {
            Image(nsImage: nsImage)
                .resizable()
                .scaledToFill()
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.artCornerRadius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: Metrics.artCornerRadius, style: .continuous)
                .fill(Color.surfaceElevated)
                .frame(width: 68, height: 68)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.textTertiary)
                )
        }
    }

    private var backgroundGradient: some View {
        LinearGradient(
            colors: [
                service.accentColor.opacity(0.35),
                Color.panelBase
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(Color.panelBase.opacity(0.35))
    }

    private func subtitleText(info: NowPlayingInfo) -> String? {
        switch (info.artist, info.album) {
        case let (artist?, album?):
            return "\(artist) · \(album)"
        case let (artist?, nil):
            return artist
        case let (nil, album?):
            return album
        default:
            return nil
        }
    }

    private func trackCounterText(info: NowPlayingInfo) -> String? {
        guard let trackNumber = info.trackNumber, let total = info.totalTrackCount, total > 0 else { return nil }
        return "\(trackNumber)/\(total)"
    }

    private func format(time: TimeInterval) -> String {
        guard time.isFinite, time > 0 else { return "0:00" }
        let totalSeconds = Int(time.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.textTertiary)
            Text("Nothing playing")
                .font(Typography.sessionTitle)
                .foregroundStyle(.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
