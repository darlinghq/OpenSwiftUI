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
            CheckboxControl(state: configuration.stateBinding)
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

@available(*, unavailable)
extension CheckboxToggleStyle: Sendable {}

extension ToggleStyle where Self == CheckboxToggleStyle {
    @_alwaysEmitIntoClient
    @MainActor
    @preconcurrency
    public static var checkbox: CheckboxToggleStyle { .init() }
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

extension ToggleState {
    var appKitState: NSControl.StateValue {
        switch self {
        case .off: .off
        case .on: .on
        case .mixed: .mixed
        }
    }
}
#endif
