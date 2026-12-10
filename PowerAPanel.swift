import SwiftUI

enum PowerAPanelState: Equatable {
    case waiting, applying, fixed, permissionRequired, unconfirmed

    init(states: [PowerAConnection.State]) {
        if states.isEmpty {
            self = .waiting
        } else if states.contains(.applying) {
            self = .applying
        } else if states.contains(.permissionRequired) {
            self = .permissionRequired
        } else if states.contains(.unconfirmed) {
            self = .unconfirmed
        } else {
            self = .fixed
        }
    }

    var status: String {
        switch self {
        case .waiting: "Connect your controller via Bluetooth"
        case .applying: "Waiting for confirmation…"
        case .fixed: "Player 1 light confirmed"
        case .permissionRequired: "Input Monitoring permission required"
        case .unconfirmed: "The controller did not confirm the light"
        }
    }

    var action: (title: String, symbol: String) {
        switch self {
        case .waiting: ("Open Bluetooth Settings", "antenna.radiowaves.left.and.right")
        case .applying: ("Setting light…", "arrow.clockwise")
        case .fixed: ("Set Player 1 Light", "arrow.clockwise")
        case .permissionRequired: ("Open Input Monitoring Settings", "lock")
        case .unconfirmed: ("Retry", "arrow.clockwise")
        }
    }
}

@MainActor
final class PowerAPanelModel: ObservableObject {
    @Published var state = PowerAPanelState.waiting
}

struct PowerAPanel: View {
    static let width: CGFloat = 350

    @ObservedObject var model: PowerAPanelModel
    let onAction: () -> Void
    let onRetry: () -> Void
    let onQuit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveringAction = false

    private let lime = Color(red: 0.79, green: 0.97, blue: 0.47)
    private let primary = Color(red: 0.97, green: 0.95, blue: 1)
    private let secondary = Color(red: 0.74, green: 0.71, blue: 0.82)
    private let dark = Color(red: 0.09, green: 0.075, blue: 0.15)

    private var state: PowerAPanelState { model.state }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            indicators
            actionButton
            footer
        }
        .padding(18)
        .frame(width: Self.width)
        .background {
            RadialGradient(
                colors: [Color(red: 0.24, green: 0.18, blue: 0.39), dark],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 290
            )
        }
        .preferredColorScheme(.dark)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: state)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "gamecontroller")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(lime)
                .frame(width: 38, height: 38)
                .background(lime.opacity(0.1), in: RoundedRectangle(cornerRadius: 11))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("PowerA Utilities")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(primary)
                Text("PowerA GameCube")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(secondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 5) {
                Circle()
                    .fill(state == .waiting ? secondary : lime)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(state == .waiting ? "Disconnected" : "Connected")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(state == .waiting ? secondary : lime)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(.white.opacity(0.07), in: Capsule())
        }
    }

    private var indicators: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Controller LEDs")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(secondary)

            HStack(spacing: 8) {
                ForEach(1...4, id: \.self) { number in
                    let isLit = number == 1 && state == .fixed
                    let isPending = number == 1 && state == .applying
                    VStack(spacing: 8) {
                        Capsule()
                            .fill(isLit ? lime : isPending ? lime.opacity(0.36) : .white.opacity(0.14))
                            .frame(width: 24, height: 5)
                            .shadow(color: isLit ? lime.opacity(0.75) : .clear, radius: 7)
                        Text("\(number)")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(isLit ? lime : secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(isLit ? lime.opacity(0.1) : .black.opacity(0.16), in: RoundedRectangle(cornerRadius: 9))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9)
                            .strokeBorder(isLit ? lime.opacity(0.37) : .white.opacity(0.08))
                    }
                }
            }
            .accessibilityHidden(true)

            HStack(spacing: 7) {
                if state == .fixed {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(lime)
                        .accessibilityHidden(true)
                }
                Text(state.status)
                    .foregroundStyle(state == .fixed ? primary : secondary)
            }
            .font(.system(size: 12, weight: .medium))
            .frame(minHeight: 16)
        }
        .padding(14)
        .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.white.opacity(0.09))
        }
    }

    private var actionButton: some View {
        Button(action: onAction) {
            HStack(spacing: 8) {
                if state == .applying {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: state.action.symbol)
                        .accessibilityHidden(true)
                }
                Text(state.action.title)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(state == .applying ? secondary : dark)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(actionFill, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(PanelPressStyle())
        .disabled(state == .applying)
        .onHover { hoveringAction = $0 }
    }

    private var actionFill: Color {
        if state == .applying { return .white.opacity(0.08) }
        return hoveringAction ? Color(red: 0.88, green: 1, blue: 0.64) : lime
    }

    private var footer: some View {
        HStack {
            if state == .permissionRequired {
                Button("Retry after granting access", action: onRetry)
                    .buttonStyle(.plain)
                    .foregroundStyle(lime)
            } else {
                Text("Applies automatically while open")
                    .foregroundStyle(secondary)
            }
            Spacer(minLength: 8)
            Button("Quit", action: onQuit)
                .buttonStyle(.plain)
                .keyboardShortcut("q", modifiers: .command)
                .foregroundStyle(primary)
        }
        .font(.system(size: 11, weight: .medium))
        .frame(minHeight: 18)
    }
}

private struct PanelPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
