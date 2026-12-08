import SwiftUI

final class PostureModel: ObservableObject {
    @Published var message: String = ""
    @Published var glow: Bool = false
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
                .shadow(color: Self.dot.opacity(0.85), radius: 5)
            Text(model.message)
                .font(.system(size: 14, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .glassEffect(.regular, in: .capsule)
        .overlay {
            // A slow breath of light on the rim: enough to notice sideways,
            // quiet enough to ignore. Never moves the pill itself.
            if !reduceMotion {
                Capsule()
                    .strokeBorder(Color.white.opacity(model.glow ? 0.55 : 0.10), lineWidth: 1.5)
                    .blur(radius: 3)
                    .scaleEffect(model.glow ? 1.016 : 1.0)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true), value: model.glow)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
