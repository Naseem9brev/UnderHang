import Foundation

enum AppPreferenceKeys {
    static let mediaEnabled = "underhang.media.enabled"
    static let aiCodingEnabled = "underhang.aiCoding.enabled"
    static let hoverRevealTransportEnabled = "underhang.hoverRevealTransport.enabled"
    static let visualizerStyle = "underhang.visualizerStyle"
    static let launchAtLogin = "underhang.launchAtLogin"
}

enum VisualizerStyle: String, CaseIterable, Identifiable {
    case bars
    case spectrum

    var id: String { rawValue }
}
