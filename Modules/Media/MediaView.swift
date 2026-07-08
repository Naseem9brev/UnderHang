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
            .padding(.top, 8)
        }
    }

    private func header(info: NowPlayingInfo) -> some View {
        HStack(alignment: .top, spacing: 12) {
            artwork(info: info)
                .frame(width: 68, height: 68)

            VStack(alignment: .leading, spacing: 4) {
                VStack(alignment: .leading, spacing: 2) {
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
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.panelBase.opacity(0.24))
                )
            }

            Spacer(minLength: 0)

            if let trackCounter = trackCounterText(info: info) {
                Text(trackCounter)
                    .font(Typography.snippet)
                    .foregroundStyle(.textSecondary)
                    .padding(.top, 4)
            }
        }
    }

    private func bodyContent(info: NowPlayingInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            progressSection(info: info)
            visualizerStrip(info: info)
            transportRow(info: info)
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

    private func visualizerStrip(info: NowPlayingInfo) -> some View {
        VisualizerView(
            style: visualizerStyle == VisualizerStyle.spectrum.rawValue ? .spectrum : .bars,
            tint: service.accentColor,
            isPlaying: info.isPlaying
        )
        .frame(maxWidth: .infinity)
        .frame(height: 16)
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous)
                .fill(Color.surfaceElevated.opacity(0.24))
        )
    }

    private func transportRow(info: NowPlayingInfo) -> some View {
        HStack(spacing: 10) {
            TransportButton(symbol: "shuffle", isProminent: false, tint: service.accentColor, action: service.toggleShuffle)
            TransportButton(symbol: "backward.fill", isProminent: false, tint: service.accentColor, action: service.previous)
            TransportButton(symbol: info.isPlaying ? "pause.fill" : "play.fill", isProminent: true, tint: service.accentColor, action: service.playPause)
            TransportButton(symbol: "forward.fill", isProminent: false, tint: service.accentColor, action: service.next)
            TransportButton(symbol: "repeat", isProminent: false, tint: service.accentColor, action: service.toggleRepeat)
        }
        .frame(maxWidth: .infinity, alignment: .center)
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
                service.accentColor.opacity(0.24),
                Color.panelBase
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            LinearGradient(
                colors: [
                    Color.panelBase.opacity(0.30),
                    Color.panelBase.opacity(0.08),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(Color.panelBase.opacity(0.18))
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

private struct TransportButton: View {
    let symbol: String
    let isProminent: Bool
    let tint: Color
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: isProminent ? 15 : 12, weight: .semibold))
                .foregroundStyle(isProminent ? .white : .textPrimary)
                .frame(width: 30, height: 30)
                .background(backgroundFill)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(isHovering ? 0.14 : 0.08), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.18)) {
                isHovering = hovering
            }
        }
    }

    private var backgroundFill: some View {
        Circle()
            .fill(isProminent ? tint.opacity(isHovering ? 1.0 : 0.92) : (isHovering ? Color.surfaceElevatedHover : Color.surfaceElevated))
    }
}
