#if os(macOS)
import AppKit
#endif
import OpenSwiftUICore

public struct TextField<Label>: View where Label: View {
    @Binding private var text: String
    @Environment(\.submitAction) private var submitAction
    private var label: Label
    private var onEditingChanged: (Bool) -> Void
    private var onCommit: () -> Void

    private init(
        text: Binding<String>,
        label: Label,
        onEditingChanged: @escaping (Bool) -> Void,
        onCommit: @escaping () -> Void
    ) {
        self._text = text
        self.label = label
        self.onEditingChanged = onEditingChanged
        self.onCommit = onCommit
    }

    public var body: some View {
        #if os(macOS)
        AppKitTextField(
            text: $text,
            onEditingChanged: onEditingChanged,
            onCommit: onCommit,
            onSubmit: submitAction?.triggers.contains(.text) == true ? submitAction?.action : nil
        )
        #else
        label
        #endif
    }
}

extension TextField where Label == Text {
    public init(
        _ titleKey: LocalizedStringKey,
        text: Binding<String>,
        onEditingChanged: @escaping (Bool) -> Void = { _ in },
        onCommit: @escaping () -> Void = {}
    ) {
        self.init(
            text: text,
            label: Text(titleKey),
            onEditingChanged: onEditingChanged,
            onCommit: onCommit
        )
    }
}

#if os(macOS)
private struct AppKitTextField: NSViewRepresentable {
    @Binding var text: String
    var onEditingChanged: (Bool) -> Void
    var onCommit: () -> Void
    var onSubmit: (() -> Void)?

    func makeNSView(context: Context) -> FocusTextField {
        let view = FocusTextField()
        context.coordinator.focus = view.focus
        view.setDelegate(context.coordinator)
        return view
    }

    func updateNSView(_ view: FocusTextField, context: Context) {
        view.focus.configure(
            context.environment.focusRequest,
            exitAction: context.environment.isEnabled ? context.environment.appKitExitAction : nil
        )
        context.coordinator.text = $text
        context.coordinator.onEditingChanged = onEditingChanged
        context.coordinator.onCommit = onCommit
        context.coordinator.onSubmit = onSubmit
        if view.stringValue != text {
            view.stringValue = text
        }
    }

    static func dismantleNSView(_ view: FocusTextField, coordinator: Coordinator) {
        view.focus.configure(nil)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onEditingChanged: onEditingChanged, onCommit: onCommit, onSubmit: onSubmit)
    }

    final class FocusTextField: NSTextField {
        lazy var focus = AppKitFocusBinding(view: self)

        override func doCommand(by selector: Selector) {
            if !focus.handleExitCommand(selector) {
                super.doCommand(by: selector)
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            focus.scheduleUpdate()
        }

        override func becomeFirstResponder() -> Bool {
            guard super.becomeFirstResponder() else { return false }
            focus.reportFocus(true)
            return true
        }

        override func resignFirstResponder() -> Bool {
            guard super.resignFirstResponder() else { return false }
            focus.reportFocus(false)
            return true
        }
    }

    final class Coordinator: PlatformViewCoordinator {
        var text: Binding<String>
        var onEditingChanged: (Bool) -> Void
        var onCommit: () -> Void
        var onSubmit: (() -> Void)?
        weak var focus: AppKitFocusBinding?

        init(
            text: Binding<String>,
            onEditingChanged: @escaping (Bool) -> Void,
            onCommit: @escaping () -> Void,
            onSubmit: (() -> Void)?
        ) {
            self.text = text
            self.onEditingChanged = onEditingChanged
            self.onCommit = onCommit
            self.onSubmit = onSubmit
        }

        @objc override func controlTextDidBeginEditing(_ notification: Notification) {
            onEditingChanged(true)
        }

        @objc override func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text.wrappedValue = field.stringValue
        }

        @objc override func controlTextDidEndEditing(_ notification: Notification) {
            focus?.reportFocus(false)
            onEditingChanged(false)
            // AppKit uses 0x10 for Return; losing focus or pressing Tab is not a submit.
            if (notification.userInfo?["NSTextMovement"] as? Int) == 0x10 {
                onCommit()
                onSubmit?()
            }
        }
    }
}
#endif
