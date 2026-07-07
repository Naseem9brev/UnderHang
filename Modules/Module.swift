import SwiftUI

enum Module: String, CaseIterable, Identifiable {
    case media
    case aiCoding

    var id: String { rawValue }

    var title: String {
        switch self {
        case .media:
            return "Media"
        case .aiCoding:
            return "AI Coding"
        }
    }

    var symbolName: String {
        switch self {
        case .media:
            return "music.note"
        case .aiCoding:
            return "cpu"
        }
    }
}

struct CombinedEmptyShellView: View {
    var body: some View {
        Text("Nothing playing · Add your Devin key in Settings.")
            .font(Typography.snippet)
            .foregroundStyle(.textTertiary)
            .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
