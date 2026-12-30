import SwiftUI

/// A single motion policy for all game effects, including system accessibility preferences.
struct GameMotion<Value: Equatable>: ViewModifier {
    let value: Value
    var animation: Animation = .easeInOut(duration: 0.2)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("animationsEnabled") private var animationsEnabled = true

    func body(content: Content) -> some View {
        content.animation(animationsEnabled && !reduceMotion ? animation : nil, value: value)
    }
}

struct NumberKeyStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("animationsEnabled") private var animationsEnabled = true
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
            .background {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.accentColor.opacity(configuration.isPressed ? 0.2 : hovered ? 0.12 : 0.065))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.accentColor.opacity(hovered && isEnabled ? 0.5 : 0.15))
            }
            .scaleEffect(animationsEnabled && !reduceMotion && configuration.isPressed ? 0.94 : 1)
            .shadow(color: .black.opacity(hovered && isEnabled ? 0.06 : 0), radius: 5, y: 2)
            .modifier(GameMotion(value: configuration.isPressed, animation: .smooth(duration: 0.16)))
            .modifier(GameMotion(value: hovered, animation: .easeOut(duration: 0.16)))
            .onHover { hovered = $0 }
    }
}

struct VictoryEmblem: View {
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("animationsEnabled") private var animationsEnabled = true

    private var motion: Bool { animationsEnabled && !reduceMotion }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.accentColor.opacity(0.1))
                .frame(width: 108, height: 108)
            ForEach(0..<8) { index in
                Image(systemName: "sparkle")
                    .font(.system(size: index.isMultiple(of: 2) ? 12 : 7))
                    .foregroundStyle(.tint)
                    .offset(y: appeared ? -65 : -35)
                    .rotationEffect(.degrees(Double(index) * 45))
                    .opacity(appeared ? 0.7 : 0)
            }
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 54))
                .foregroundStyle(.tint)
                .scaleEffect(appeared || !motion ? 1 : 0.65)
        }
        .frame(height: 136)
        .modifier(GameMotion(value: appeared, animation: .spring(duration: 0.6, bounce: 0.25)))
        .onAppear { appeared = true }
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 16) {
        VictoryEmblem()
        Text("Судоку решено!").font(.largeTitle.bold())
        Text("05:42 · Подсказок: 2").foregroundStyle(.secondary)
        Button("Ещё одна партия") { }
            .buttonStyle(.borderedProminent).controlSize(.large)
    }
    .frame(width: 360, height: 360)
    .background(.regularMaterial)
    .tint(.indigo)
}
