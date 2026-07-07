import SwiftUI

struct MediaPlaceholderView: View {
    var body: some View {
        Text("Nothing playing")
            .font(Typography.sessionTitle)
            .foregroundStyle(.textSecondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
