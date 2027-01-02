//
//  AppKitMenuItems.swift
//  OpenSwiftUI
//
//  Status: WIP
//
//  Reads the views of a menu as menu items. They are built in a hosting view
//  without a window, where they write what they are to a preference.

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
import OpenSwiftUICore

// MARK: - MenuEntry

enum MenuEntry {
    enum Action {
        case perform(() -> Void)
        /// Sent to nil, for the responder chain to answer.
        case send(Selector)
    }

    /// `state` is the check mark of a toggle or of a picker's option.
    case item(title: String, shortcut: KeyboardShortcut?, isEnabled: Bool, action: Action,
              state: NSControl.StateValue = .off)
    case submenu(title: String, isEnabled: Bool, entries: [MenuEntry])
    case separator
}

struct MenuEntriesKey: HostPreferenceKey {
    static var defaultValue: [MenuEntry] { [] }

    static func reduce(value: inout [MenuEntry], nextValue: () -> [MenuEntry]) {
        value.append(contentsOf: nextValue())
    }
}

// MARK: - MenuReader

/// The menu items of some content. The content keeps its state for as long as
/// the reader lives.
@preconcurrency
@MainActor
struct MenuReader {
    private let host = NSHostingView(rootView: AnyView(EmptyView()))
    /// While AppKit searches the menus for a key equivalent, the event it searches for.
    fileprivate(set) var searchedEvent: NSEvent?

    init() {
        host.viewGraph.addPreference(MenuEntriesKey.self)
    }

    /// `environment` is that of the view the menu belongs to; a command menu
    /// has none.
    func setContent(_ content: AnyView, environment: EnvironmentValues? = nil) {
        if let environment {
            host.inheritedEnvironment = environment
        }
        host.rootView = AnyView(
            _VariadicView.Tree(MenuItemList()) { content }
                .environment(\.collectsMenuItems, true)
                .modifier(MenuItemCollection())
        )
    }

    // A view without a window never updates itself.
    func entries() -> [MenuEntry] {
        Update.ensure {
            host.viewGraph.flushTransactions()
            host.updateGraph()
            return host.viewGraph.preferenceValue(MenuEntriesKey.self).trimmingSeparators()
        }
    }
}

extension [MenuEntry] {
    /// Without the separators that separate nothing, in the submenus too.
    fileprivate func trimmingSeparators() -> [MenuEntry] {
        var result: [MenuEntry] = []
        for entry in self {
            switch entry {
            case .separator:
                if case .separator? = result.last { continue }
                if result.isEmpty { continue }
                result.append(entry)
            case let .submenu(title, isEnabled, entries):
                result.append(.submenu(title: title, isEnabled: isEnabled, entries: entries.trimmingSeparators()))
            case .item:
                result.append(entry)
            }
        }
        if case .separator? = result.last {
            result.removeLast()
        }
        return result
    }
}

// MARK: - AppKitEntriesMenu

/// An NSMenu of some content. It builds its items again only when AppKit asks
/// before showing the menu or searching it for a key equivalent: AppKit
/// validates and walks a copy of the items, which must not change under it.
@preconcurrency
@MainActor
final class AppKitEntriesMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    let reader = MenuReader()
    private let willUpdate: (MenuReader) -> Void
    private var actions: [MenuEntry.Action] = []
    // Tags don't repeat: a chosen item of an earlier build can still send its action, which must then do nothing.
    private var firstTag = 0
    private var isEnabled: [Bool] = []

    /// `willUpdate` runs before a request of AppKit reads the content.
    /// With `autoenablesItems`, AppKit asks what enables an item, which `.send` needs.
    init(autoenablesItems: Bool = false, willUpdate: @escaping (MenuReader) -> Void) {
        self.willUpdate = willUpdate
        super.init()
        menu.delegate = self
        // Without it, rebuild() sets what is enabled.
        menu.autoenablesItems = autoenablesItems
    }

    /// Cuts the menu's unretained references to this object, which may still be
    /// on screen.
    func detach() {
        menu.delegate = nil
        // An item that is being tracked outlives its removal.
        removeTargets(menu)
        menu.removeAllItems()
    }

    func rebuild() {
        guard menu.delegate === self else {
            return
        }
        // Plus one: tag 0 stays with submenu parents and separators, which run nothing.
        firstTag += actions.count + 1
        actions.removeAll()
        isEnabled.removeAll()
        menu.removeAllItems()
        add(reader.entries(), to: menu)
    }

    private func add(_ entries: [MenuEntry], to menu: NSMenu) {
        for entry in entries {
            let item = makeMenuItem(entry, tag: firstTag + actions.count, target: self, action: #selector(performEntry(_:)))
            switch entry {
            case let .item(_, _, enabled, action, _):
                actions.append(action)
                isEnabled.append(enabled)
            case let .submenu(title, _, children):
                let submenu = NSMenu(title: title)
                submenu.autoenablesItems = false
                add(children, to: submenu)
                item.submenu = submenu
            case .separator:
                break
            }
            menu.addItem(item)
        }
    }

    private func removeTargets(_ menu: NSMenu) {
        for item in menu.items {
            item.target = nil
            item.submenu.map(removeTargets)
        }
    }

    @objc(menuNeedsUpdate:)
    func menuNeedsUpdate(_ menu: NSMenu) {
        willUpdate(reader)
        rebuild()
    }

    // Asked before a search for a key equivalent, which sends no
    // menuNeedsUpdate(_:). The search itself then finds the new items.
    @objc(menuHasKeyEquivalent:forEvent:target:action:)
    func menuHasKeyEquivalent(
        _ menu: NSMenu,
        for event: NSEvent,
        target: AutoreleasingUnsafeMutablePointer<AnyObject?>,
        action: UnsafeMutablePointer<Selector?>
    ) -> Bool {
        var reader = reader
        reader.searchedEvent = event
        willUpdate(reader)
        rebuild()
        return false
    }

    @objc
    func performEntry(_ sender: NSMenuItem) {
        let index = sender.tag - firstTag
        guard actions.indices.contains(index), case let .perform(perform) = actions[index] else {
            return
        }
        perform()
    }

    // Asked by a menu that enables its items itself, which would otherwise
    // enable every button: this object has its action. Darling declares the
    // method on NSObject and macOS in a protocol, see below.
    #if OPENSWIFTUI_DARLING
    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        let tag = menuItem.tag
        return MainActor.assumeIsolated { isEntryEnabled(tag) }
    }
    #endif

    fileprivate func isEntryEnabled(_ tag: Int) -> Bool {
        isEnabled.indices.contains(tag - firstTag) && isEnabled[tag - firstTag]
    }
}

#if !OPENSWIFTUI_DARLING
extension AppKitEntriesMenu: NSMenuItemValidation {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        isEntryEnabled(menuItem.tag)
    }
}
#endif

// MARK: - Inputs of the collected content

private struct CollectsMenuItemsKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    var collectsMenuItems: Bool {
        get { self[CollectsMenuItemsKey.self] }
        set { self[CollectsMenuItemsKey.self] = newValue }
    }
}

private struct MenuItemCollection: PrimitiveViewModifier, _GraphInputsModifier {
    static func _makeInputs(modifier: _GraphValue<Self>, inputs: inout _GraphInputs) {
        inputs.requestedDividerRepresentation = MenuDividerRepresentation.self
    }
}

// A view that writes no entry can't be a menu item. In a stack with a button the
// button's entry hides it.
struct MenuItemList: _VariadicView.MultiViewRoot {
    static var _viewListOptions: Int {
        _ViewListInputs.Options.requiresSections.rawValue
    }

    // Titles and separators make the number of views differ from that of the content.
    nonisolated static func _viewListCount(
        inputs _: _ViewListCountInputs,
        body _: (_ViewListCountInputs) -> Int?
    ) -> Int? {
        nil
    }

    // Sections are set apart by separators, under their header as a disabled item.
    func body(children: _VariadicView.Children) -> some View {
        ForEach(SectionCollection(children: children)) { section in
            Divider()
            ForEach(section.header) { header in
                header.modifier(MenuButtonModifier(label: header, isSectionTitle: true))
            }
            ForEach(section.content) { item($0) }
            ForEach(section.footer) { item($0) }
            Divider()
        }
    }

    private func item(_ view: some View) -> some View {
        view.transformPreference(MenuEntriesKey.self) { entries in
            if entries.isEmpty {
                Log.runtimeIssues("A view in a menu can't be a menu item, so it is left out")
            }
        }
    }
}

// MARK: - Submenu

/// A Menu inside a menu: its items are those of its content.
struct SubmenuItem<Label: View, Content: View>: View {
    var label: Label
    var content: Content

    var body: some View {
        // The stack makes one view of the content, so the title is added once.
        ZStack {
            _VariadicView.Tree(MenuItemList()) { content }
        }
        .modifier(SubmenuModifier(label: label))
    }
}

private struct SubmenuHostKeys: Rule {
    @Attribute var hostKeys: PreferenceKeys

    var value: PreferenceKeys {
        var keys = hostKeys
        keys.remove(MenuEntriesKey.self)
        return keys
    }
}

private struct SubmenuModifier<Label: View>: MultiViewModifier, PrimitiveViewModifier {
    var label: Label

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        // Request MenuEntriesKey directly and drop it from hostKeys so nested
        // MenuItemList transforms and writers do not run twice.
        var childInputs = inputs
        childInputs.preferences.add(MenuEntriesKey.self)
        childInputs.preferences.hostKeys = Attribute(SubmenuHostKeys(hostKeys: inputs.preferences.hostKeys))
        var outputs = body(_Graph(), childInputs)
        let list = Attribute(PlatformItemListGenerator(
            flags: TextPlatformItemListFlags.self,
            content: modifier.value[offset: { .of(&$0.label) }],
            inputs: inputs,
            inputsIncludeGeometry: true
        ))
        let items = OptionalAttribute(outputs[MenuEntriesKey.self])
        outputs[MenuEntriesKey.self] = nil
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: MenuEntriesKey.self,
            value: Attribute(SubmenuEntry(
                list: list,
                isEnabled: inputs.isEnabled,
                items: items
            ))
        )
        return outputs
    }
}

private struct SubmenuEntry: Rule {
    @Attribute var list: PlatformItemList
    @Attribute var isEnabled: Bool
    @OptionalAttribute var items: [MenuEntry]?

    var value: [MenuEntry] {
        guard let title = list.items.lazy.compactMap({ $0.text?.string }).first, !title.isEmpty else {
            return []
        }
        return [.submenu(title: title, isEnabled: isEnabled, entries: items ?? [])]
    }
}

// MARK: - Button

struct MenuButtonModifier<Label: View>: MultiViewModifier, PrimitiveViewModifier {
    var label: Label
    /// nil for a Menu, whose items are those of the view this modifies.
    var action: (() -> Void)?
    var state: NSControl.StateValue = .off
    /// The header of a section, which is shown but not chosen.
    var isSectionTitle = false
    /// A picker's option is disabled on its label, the view it is made of.
    var followsLabel = false

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        let list = Attribute(PlatformItemListGenerator(
            flags: TextPlatformItemListFlags.self,
            content: modifier.value[offset: { .of(&$0.label) }],
            inputs: inputs,
            inputsIncludeGeometry: true
        ))
        let items = OptionalAttribute(outputs[MenuEntriesKey.self])
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: MenuEntriesKey.self,
            value: Attribute(MenuButtonEntry(
                modifier: modifier.value,
                list: list,
                shortcut: inputs.base.keyboardShortcut,
                isEnabled: inputs.isEnabled,
                items: items
            ))
        )
        return outputs
    }
}

private struct MenuButtonEntry<Label: View>: Rule {
    @Attribute var modifier: MenuButtonModifier<Label>
    @Attribute var list: PlatformItemList
    @Attribute var shortcut: KeyboardShortcut?
    @Attribute var isEnabled: Bool
    @OptionalAttribute var items: [MenuEntry]?

    var value: [MenuEntry] {
        // A header that is a button or a menu stays one.
        if modifier.isSectionTitle, let items, !items.isEmpty {
            return items
        }
        guard let item = list.items.first(where: { $0.text != nil }),
              let title = item.text?.string, !title.isEmpty
        else {
            return []
        }
        if modifier.isSectionTitle {
            return [.item(title: title, shortcut: nil, isEnabled: false, action: .perform {})]
        }
        guard let action = modifier.action else {
            return [.submenu(title: title, isEnabled: isEnabled, entries: items ?? [])]
        }
        return [.item(title: title, shortcut: shortcut, isEnabled: isEnabled && (!modifier.followsLabel || item.isEnabled),
                      action: .perform(action), state: modifier.state)]
    }
}

// MARK: - Divider

private struct MenuDividerRepresentation: PlatformDividerRepresentable {
    static func shouldMakeRepresentation(inputs: _ViewInputs) -> Bool {
        true
    }

    static func makeRepresentation(inputs: _ViewInputs, outputs: inout _ViewOutputs) {
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: MenuEntriesKey.self,
            value: GraphHost.currentHost.intern([MenuEntry.separator], for: Self.self, id: .placeholder)
        )
    }
}
#endif
