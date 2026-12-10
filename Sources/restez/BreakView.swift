import SwiftUI
import RestezCore

// MARK: - Break card model

final class BreakModel: ObservableObject {
    @Published var secondsLeft: Int = 60
    @Published var fraction: Double = 1
    @Published var totalSeconds: Int = 60
    @Published var nextBreakMinutes: Int = 20
    @Published var isDone: Bool = false
    @Published var appeared: Bool = false
    @Published var tip: String = Lines.breakTips[0]
    var onBack: (() -> Void)?
}

// MARK: - Break card

struct BreakView: View {
    @ObservedObject var model: BreakModel

    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var fraction: Double {
        min(1, max(0, model.fraction))
    }

    var body: some View {
        ZStack(alignment: .leading) {
            if model.isDone {
                doneBody
            } else {
                restingBody
            }
        }
        .frame(width: 360, alignment: .leading)
        .padding(26)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .scaleEffect(model.appeared || reduceMotion ? 1 : 0.965)
        .opacity(model.appeared || reduceMotion ? 1 : 0)
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: model.appeared)
        .animation(.easeInOut(duration: 0.28), value: model.isDone)
    }

    // MARK: Resting

    private var restingBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                glyph("eye")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rest your eyes")
                        .font(.system(size: 15.5, weight: .semibold))
                    Text("Break · \(ClockText.length(seconds: model.totalSeconds))")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Text(model.tip)
                .font(.system(size: 14.5))
                .foregroundStyle(.primary.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)

            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(ClockText.countdown(TimeInterval(model.secondsLeft)))
                    .font(.system(size: 40, weight: .light))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                Text("left")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 18)
            .animation(.smooth(duration: 0.28), value: model.secondsLeft)

            progressBar
                .padding(.top, 14)
        }
    }

    private var progressBar: some View {
        Capsule()
            .fill(.primary.opacity(0.16))
            .frame(height: 3)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(.primary.opacity(0.65))
                        .frame(width: max(0, geo.size.width * fraction))
                }
            }
            .animation(.linear(duration: 1), value: fraction)
    }

    // MARK: Done

    private var doneBody: some View {
        VStack(spacing: 0) {
            glyph("checkmark")
                .frame(maxWidth: .infinity)

            Text("Break's over")
                .font(.system(size: 15.5, weight: .semibold))
                .padding(.top, 14)

            Text("Next break in \(ClockText.length(model.nextBreakMinutes))")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .padding(.top, 3)

            Text("Eyes rested, shoulders back. Pick up where you left off.")
                .font(.system(size: 14.5))
                .foregroundStyle(.primary.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)

            Button(action: { model.onBack?() }) {
                HStack(spacing: 7) {
                    Text("Back to it")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.black.opacity(0.9))
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.white.opacity(0.92)))
                .contentShape(Capsule())
            }
            .buttonStyle(PressScaleButtonStyle())
            .padding(.top, 22)
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    // MARK: Pieces

    private func glyph(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.primary.opacity(0.85))
            .frame(width: 36, height: 36)
            .background(Circle().fill(.primary.opacity(0.10)))
            .overlay(Circle().strokeBorder(.primary.opacity(0.10), lineWidth: 0.5))
    }
}

/// Responds on press-down, not on release. Small thing, reads as alive.
struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
