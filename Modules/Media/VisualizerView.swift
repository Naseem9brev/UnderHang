import SwiftUI

struct VisualizerView: View {
    let style: VisualizerStyle
    let tint: Color
    let isPlaying: Bool

    private let barCount: Int = 18

    var body: some View {
        Group {
            if isPlaying {
                TimelineView(.animation) { context in
                    visualizer(time: context.date.timeIntervalSinceReferenceDate)
                }
            } else {
                visualizer(time: 0)
            }
        }
    }

    private func visualizer(time: TimeInterval) -> some View {
        HStack(alignment: .bottom, spacing: style == .bars ? 2 : 1) {
            ForEach(0..<barCount, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(tint.opacity(isPlaying ? 0.95 : 0.45))
                    .frame(width: style == .bars ? 2 : 1.5, height: barHeight(for: index, time: time))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func barHeight(for index: Int, time: TimeInterval) -> CGFloat {
        let base = style == .bars ? 5.0 : 3.5
        guard isPlaying else { return CGFloat(base) }

        let phase = time * 2.7 + Double(index) * 0.45
        let amplitude = (sin(phase) + 1) * 0.5
        let stagger = Double((index % 5) + 1) / 5.0
        let maxHeight = style == .bars ? 22.0 : 18.0
        return CGFloat(base + (amplitude * maxHeight * stagger))
    }
}
