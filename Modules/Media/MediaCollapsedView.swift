import AppKit
import SwiftUI

struct MediaCollapsedView: View {
    @ObservedObject var service: NowPlayingService
    @AppStorage(AppPreferenceKeys.hoverRevealTransportEnabled) private var hoverRevealTransportEnabled = true

    @State private var isHovering = false

    var body: some View {
        Group {
            if service.nowPlaying != nil {
                HStack(spacing: 10) {
                    artwork
                    Spacer(minLength: 0)
                    VisualizerView(
                        style: .bars,
                        tint: service.accentColor,
                        isPlaying: service.nowPlaying?.isPlaying == true
                    )
                    .frame(width: 72, height: 18)

                    if shouldRevealTransport {
                        HStack(spacing: 8) {
                            transportButton(symbol: "backward.fill", action: service.previous)
                            transportButton(symbol: service.nowPlaying?.isPlaying == true ? "pause.fill" : "play.fill", action: service.playPause)
                            transportButton(symbol: "forward.fill", action: service.next)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }
                }
            }
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.18)) {
                isHovering = hovering
            }
        }
    }

    private var shouldRevealTransport: Bool {
        hoverRevealTransportEnabled && isHovering && service.nowPlaying != nil
    }

    @ViewBuilder
    private var artwork: some View {
        if let artworkData = service.nowPlaying?.artwork, let nsImage = NSImage(data: artworkData) {
            Image(nsImage: nsImage)
                .resizable()
                .scaledToFill()
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.artCornerRadius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: Metrics.artCornerRadius, style: .continuous)
                .fill(Color.surfaceElevated)
                .frame(width: 20, height: 20)
        }
    }

    private func transportButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(Color.surfaceElevated)
                .frame(width: 18, height: 18)
                .overlay(
                    Image(systemName: symbol)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.textPrimary)
                )
        }
        .buttonStyle(.plain)
    }
}
