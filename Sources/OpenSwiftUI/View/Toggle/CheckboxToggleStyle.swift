//
//  CheckboxToggleStyle.swift
//  OpenSwiftUI
//

#if os(macOS)
import AppKit
import OpenSwiftUICore

/// A toggle style that displays a checkbox followed by its label.
@available(OpenSwiftUI_v1_0, *)
public struct CheckboxToggleStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.labelsVisibility) private var labelsVisibility

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            CheckboxToggleControl(state: configuration.stateBinding)
                .fixedSize()
            if labelsVisibility != .hidden {
                configuration.label
                    .onTapGesture {
                        if isEnabled {
                            configuration.stateBinding.wrappedValue.toggle()
                        }
                    }
            }
        }
    }
}

private struct CheckboxToggleControl: View {
    @Binding var state: ToggleState
    @Environment(\.isHostedByCALayer) private var isHostedByCALayer

    var body: some View {
        if isHostedByCALayer {
            LayerCheckboxControl(state: $state)
        } else {
            CheckboxControl(state: $state)
        }
    }
}

@available(*, unavailable)
extension CheckboxToggleStyle: Sendable {}

extension ToggleStyle where Self == CheckboxToggleStyle {
    @_alwaysEmitIntoClient
    @MainActor
    @preconcurrency
    public static var checkbox: CheckboxToggleStyle { .init() }
}

private struct LayerCheckboxControl: View {
    @Binding var state: ToggleState
    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.tintColor) private var tintColor

    private var side: CGFloat {
        switch controlSize {
        case .mini: 12
        case .small: 14
        case .large, .extraLarge: 18
        default: 16
        }
    }

    var body: some View {
        let active = state != .off
        let accent = tintColor ?? Color.accentColor
        let box = RoundedRectangle(cornerRadius: 3.5)
        ZStack {
            if active {
                box.fill(accent)
            } else {
                box.fill(Color.primary.opacity(0.06))
                box.stroke(Color.primary.opacity(0.35), lineWidth: 1)
            }
            if state == .on {
                CheckmarkShape()
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .padding(3)
            } else if state == .mixed {
                Rectangle()
                    .fill(Color.white)
                    .frame(width: side * 0.5, height: 2)
            }
        }
        .frame(width: side, height: side)
        .opacity(isEnabled ? 1 : 0.5)
        .contentShape(Rectangle())
        .onTapGesture {
            if isEnabled {
                state.toggle()
            }
        }
    }
}

private struct CheckmarkShape: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.minY + rect.height * 0.52))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.40, y: rect.minY + rect.height * 0.82))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.88, y: rect.minY + rect.height * 0.18))
        return p
    }
}

private struct CheckboxControl: NSViewRepresentable {
    @Binding var state: ToggleState

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(frame: .zero)
        button.setButtonType(.switch)
        button.title = ""
        button.allowsMixedState = true
        button.target = context.coordinator
        button.action = #selector(Coordinator.toggle(_:))
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.state = $state
        button.controlSize = NSControl.ControlSize(context.environment.controlSize)
        button.isEnabled = context.environment.isEnabled
        button.state = state.appKitState
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(state: $state)
    }

    final class Coordinator: PlatformViewCoordinator {
        var state: Binding<ToggleState>

        init(state: Binding<ToggleState>) {
            self.state = state
        }

        @objc func toggle(_ button: NSButton) {
            weakDispatchUpdate {
                state.wrappedValue.toggle()
            }
            button.state = state.wrappedValue.appKitState
        }
    }
}

private extension ToggleState {
    var appKitState: NSControl.StateValue {
        switch self {
        case .off: .off
        case .on: .on
        case .mixed: .mixed
        }
    }
}
#endif
