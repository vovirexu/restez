import SwiftUI

final class PostureModel: ObservableObject {
    let message: String
    @Published var glow: Bool = false

    init(message: String) {
        self.message = message
    }
}

struct PostureView: View {
    @ObservedObject var model: PostureModel

    /// #FF7A45 — orange leaning red. Warm enough to catch the eye, not an alarm.
    static let dot = Color(red: 1.0, green: 122.0 / 255.0, blue: 69.0 / 255.0)

    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var body: some View {
        HStack(spacing: 11) {
            Circle()
                .fill(Self.dot)
                .frame(width: 9, height: 9)
                .shadow(color: Self.dot.opacity(model.glow ? 0.95 : 0.45), radius: model.glow ? 6 : 3)
                .scaleEffect(model.glow ? 1.18 : 1.0)
                .brightness(model.glow ? 0.16 : 0)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 2.6).repeatForever(autoreverses: true),
                    value: model.glow
                )
            Text(model.message)
                .font(.system(size: 14, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}
