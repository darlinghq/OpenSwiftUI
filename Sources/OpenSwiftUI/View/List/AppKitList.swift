// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// A scrolling column of rows with optional multiple selection.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct List<SelectionValue: Hashable, Content: View>: View {
    private let selection: Binding<Set<SelectionValue>>?
    private let content: Content

    public init(selection: Binding<Set<SelectionValue>>?, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }

    @MainActor
    public var body: some View {
        ScrollView {
            _VariadicView.Tree(ListRoot(selection: selection)) { content }
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ListRoot<Value: Hashable>: _VariadicView.UnaryViewRoot {
    let selection: Binding<Set<Value>>?

    func body(children: _VariadicView.Children) -> some View {
        ListRows(selection: selection, children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ListRows<Value: Hashable> {
    @Environment(\.defaultMinListRowHeight) private var minimumRowHeight
    @Environment(\.listAlternatesRows) private var alternatesRows
    @Environment(\.isEnabled) private var isEnabled
    @State private var anchor: Value?
    let selection: Binding<Set<Value>>?
    let children: _VariadicView.Children

    nonisolated init(selection: Binding<Set<Value>>?, children: _VariadicView.Children) {
        self.selection = selection
        self.children = children
    }

    private struct Row: Identifiable {
        let content: _VariadicView.Children.Element
        let selectionValue: Value?
        let index: Int
        var id: AnyHashable { content.id }
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ListRows: View {
    var body: some View {
        let rows = children.enumerated().map { index, child in
            let value: Value?
            switch child[TagValueTraitKey<Value>.self] {
            case let .tagged(tag): value = tag
            case .untagged: value = child.id(as: Value.self)
            }
            return Row(content: child, selectionValue: value, index: index)
        }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { row in
                let selected = row.selectionValue.map { selection?.wrappedValue.contains($0) ?? false } ?? false
                let view = row.content
                    .frame(maxWidth: .infinity, minHeight: max(0, minimumRowHeight), alignment: .leading)
                    .background(background(selected: selected, index: row.index), alignment: .center)
                if let value = row.selectionValue, let selection, isEnabled {
                    view.contentShape(Rectangle()).gesture(
                        SingleTapGesture<MouseEvent>()
                            .repeatCount(1)
                            .category(.select)
                            .requiredTapCount(1)
                            .onEnded { event in
                                let result = ListSelectionUpdate.apply(
                                    value, rows: rows.compactMap(\.selectionValue), selection: selection.wrappedValue,
                                    anchor: anchor, extending: event.modifiers.contains(.shift),
                                    toggling: event.modifiers.contains(.command)
                                )
                                anchor = result.anchor
                                selection.wrappedValue = result.selection
                            }
                    )
                } else {
                    view
                }
            }
        }
    }

    private func background(selected: Bool, index: Int) -> Color {
        if selected {
            return Color(NSColor.selectedContentBackgroundColor)
        }
        if alternatesRows == true {
            let palette: [NSColor]? = NSColor.alternatingContentBackgroundColors
            if let colors = palette, !colors.isEmpty {
                return Color(colors[index % colors.count])
            }
        }
        return .clear
    }
}
#endif
