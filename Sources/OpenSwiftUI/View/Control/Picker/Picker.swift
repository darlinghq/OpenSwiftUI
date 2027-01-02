// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
private protocol AnyViewBox {
    @MainActor func erased() -> AnyView
}

@available(OpenSwiftUI_v1_0, *)
private struct ViewBox<V: View>: AnyViewBox {
    let view: V

    @MainActor
    func erased() -> AnyView {
        AnyView(view)
    }
}

/// A control that selects one value from a collection of tagged options.
@available(OpenSwiftUI_v1_0, *)
public struct Picker<Label: View, SelectionValue: Hashable, Content: View> {
    #if os(macOS)
    @Environment(\.collectsMenuItems) private var collectsMenuItems
    #endif
    private let selection: Binding<SelectionValue>
    private let content: Content
    private let label: Label
    private let currentValueLabelBox: (any AnyViewBox)?

    var hasCurrentValueLabel: Bool {
        currentValueLabelBox != nil
    }

    var resolvedLabel: Label {
        label
    }

    @MainActor
    func makeCurrentValueLabel() -> AnyView? {
        currentValueLabelBox?.erased()
    }

    nonisolated public init(
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.selection = selection
        self.content = content()
        self.label = label()
        self.currentValueLabelBox = nil
    }

    /// Creates a picker from a custom label value and its options.
    @available(*, deprecated, message: "Use init(selection:content:label:) instead.")
    nonisolated public init(
        selection: Binding<SelectionValue>,
        label: Label,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { label }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension Picker {
    /// Creates a picker with a custom label and a custom current-value label.
    nonisolated public init<CurrentValueLabel: View>(
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.selection = selection
        self.content = content()
        self.label = label()
        self.currentValueLabelBox = ViewBox(view: currentValueLabel())
    }

    nonisolated public init<C: PickerContent, F: View>(
        selection: Binding<SelectionValue>,
        @PickerBuilder<SelectionValue> content: () -> C,
        @ViewBuilder label: () -> Label,
        @ViewBuilder footer: () -> F
    ) where Content == PickerBuilder<SelectionValue>.ContentWithFooter<C, F> {
        self.selection = selection
        self.content = PickerBuilder.ContentWithFooter(content: content(), footer: footer())
        self.label = label()
        self.currentValueLabelBox = nil
    }
}

@available(OpenSwiftUI_v1_0, *)
extension Picker: View {
    public var body: some View {
        #if os(macOS)
        if collectsMenuItems {
            _VariadicView.Tree(MenuPickerOptions(selection: selection, label: label)) { content }
        } else {
            options
        }
        #else
        options
        #endif
    }

    private var options: some View {
        _VariadicView.Tree(
            PickerOptions(selection: selection, label: label, currentValueLabelBox: currentValueLabelBox)
        ) {
            content
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
extension Picker where Label == Text {
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { Text(title) }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension Picker where Label == Text {
    /// Creates a picker with a localized title and a custom current-value label.
    nonisolated public init<CurrentValueLabel: View>(
        _ titleKey: LocalizedStringKey,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(selection: selection, content: content, label: { Text(titleKey) }, currentValueLabel: currentValueLabel)
    }

    /// Creates a picker with a string title and a custom current-value label.
    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, CurrentValueLabel: View>(
        _ title: S,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> CurrentValueLabel
    ) {
        self.init(selection: selection, content: content, label: { Text(title) }, currentValueLabel: currentValueLabel)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct PickerOptions<Label: View, Selection: Hashable>: _VariadicView.UnaryViewRoot {
    var selection: Binding<Selection>
    var label: Label
    var currentValueLabelBox: (any AnyViewBox)?

    func body(children: _VariadicView.Children) -> some View {
        ResolvedPicker(
            selection: selection,
            label: label,
            currentValueLabelBox: currentValueLabelBox,
            children: children
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ResolvedPicker<Label: View, Selection: Hashable> {
    @Environment(\.pickerStyle) private var style
    var selection: Binding<Selection>
    var label: Label
    var currentValueLabelBox: (any AnyViewBox)?
    var children: _VariadicView.Children

    nonisolated init(
        selection: Binding<Selection>,
        label: Label,
        currentValueLabelBox: (any AnyViewBox)?,
        children: _VariadicView.Children
    ) {
        self.selection = selection
        self.label = label
        self.currentValueLabelBox = currentValueLabelBox
        self.children = children
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ResolvedPicker: View {
    var body: some View {
        (style ?? MenuPickerStyle()).makePicker(
            selection: selection,
            label: AnyView(label),
            currentValueLabel: currentValueLabelBox?.erased(),
            children: children
        )
    }
}

@available(OpenSwiftUI_v6_0, *)
extension PickerBuilder {
    /// The options of a picker followed by a footer.
    public struct ContentWithFooter<Content: PickerContent, Footer: View>: View {
        private let content: Content
        private let footer: Footer

        nonisolated init(content: Content, footer: Footer) {
            self.content = content
            self.footer = footer
        }

        public var body: some View {
            content._identifiedView
            footer._trait(PickerFooterTraitKey.self, true)
        }
    }
}

struct PickerFooterTraitKey: _ViewTraitKey {
    static var defaultValue: Bool { false }
}

#if os(macOS)
// MARK: - Picker in a menu

private struct MenuPickerOptions<Label: View, Selection: Hashable>: _VariadicView.UnaryViewRoot {
    static var _viewListOptions: Int {
        _ViewListInputs.Options.requiresSections.rawValue
    }

    var selection: Binding<Selection>
    var label: Label

    func body(children: _VariadicView.Children) -> some View {
        MenuPickerItems(selection: selection, label: label, sections: SectionCollection(children: children))
    }
}

/// A `.menu` style makes a submenu of the options, any other style shows them inline.
private struct MenuPickerItems<Label: View, Selection: Hashable>: View {
    @Environment(\.pickerStyle) private var style
    var selection: Binding<Selection>
    var label: Label
    var sections: SectionCollection

    var body: some View {
        if style is MenuPickerStyle {
            SubmenuItem(label: label, content: items)
        } else {
            items
        }
    }

    private var items: some View {
        // A picker without sections of its own is not set apart.
        let isSectioned = sections.count > 1 || sections.contains { !$0.header.isEmpty }
        return ForEach(sections) { section in
            if isSectioned {
                Divider()
            }
            ForEach(section.header) { header in
                header.modifier(MenuButtonModifier(label: header, isSectionTitle: true))
            }
            ForEach(section.content.children.pickerOptions(of: Selection.self)) { option in
                Color.clear.modifier(MenuButtonModifier(
                    label: option.view,
                    action: { selection.wrappedValue = option.value },
                    state: selection.wrappedValue == option.value ? .on : .off,
                    followsLabel: true
                ))
                // The option's own shortcut, not one that is set on the picker.
                .environment(\.keyboardShortcut, option.view[KeyboardShortcutPickerOptionTraitKey.self])
            }
            PickerFooter(children: section.content.children)
            ForEach(section.footer) { $0 }
            if isSectioned {
                Divider()
            }
        }
    }
}
#endif
