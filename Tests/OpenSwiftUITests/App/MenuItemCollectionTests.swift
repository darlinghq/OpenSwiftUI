//
//  MenuItemCollectionTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private struct MenuTitleKey: EnvironmentKey {
    static var defaultValue: String { "" }
}

extension EnvironmentValues {
    fileprivate var menuTitle: String {
        get { self[MenuTitleKey.self] }
        set { self[MenuTitleKey.self] = newValue }
    }
}

@MainActor
@Suite(.tags(.aigc))
struct MenuItemCollectionTests {
    private func entries(_ content: some View) -> [MenuEntry] {
        let reader = MenuReader()
        reader.setContent(AnyView(content))
        return reader.entries()
    }

    // A separator reads as "-".
    private func titles(_ entries: [MenuEntry]) -> [String] {
        entries.map { entry in
            switch entry {
            case let .item(title, _, _, _, _): title
            case let .submenu(title, _, _): title
            case .separator: "-"
            }
        }
    }

    // The menu can be built again between the choice of an item and its action.
    @Test
    func anItemOfAnEarlierBuildRunsNothing() throws {
        var ran: [String] = []
        var name = "old"
        let menu = AppKitEntriesMenu { reader in
            let title = name
            reader.setContent(AnyView(Button(title) { ran.append(title) }))
        }
        menu.menuNeedsUpdate(menu.menu)
        let chosen = try #require(menu.menu.items.first)
        name = "new"
        menu.menuNeedsUpdate(menu.menu)
        menu.performEntry(chosen)
        #expect(ran == [])
        #expect(!menu.validateMenuItem(chosen))
        let current = try #require(menu.menu.items.first)
        #expect(menu.validateMenuItem(current))
        menu.performEntry(current)
        #expect(ran == ["new"])
    }

    private var editMenu: some View {
        Menu {
            Button("Copy") {}
            Divider()
            Menu {
                Button("Deep") {}
            } label: {
                Text("More")
            }
        } label: {
            Text("Edit")
        }
    }

    @Test
    func buttonsAndDividersKeepTheirOrder() {
        let menu = entries(Group {
            Button("Open") {}
            Divider()
            Button(action: {}) { Label("Close", systemImage: "xmark") }
        })
        #expect(titles(menu) == ["Open", "-", "Close"])
    }

    @Test
    func buttonCarriesItsStateShortcutAndAction() throws {
        var fired = 0
        let menu = entries(Group {
            Button("On") { fired += 1 }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Off") {}
                .disabled(true)
        })
        try #require(menu.count == 2)
        guard case let .item(_, shortcut, isEnabled, .perform(action), _) = menu[0],
              case let .item(_, noShortcut, disabled, _, _) = menu[1]
        else {
            Issue.record("expected two buttons")
            return
        }
        #expect(shortcut == KeyboardShortcut("k", modifiers: [.command, .shift]))
        #expect(isEnabled)
        #expect(noShortcut == nil)
        #expect(!disabled)
        action()
        #expect(fired == 1)
    }

    @Test
    func viewsThatCannotBeItemsAreLeftOut() {
        let menu = entries(Group {
            Button("First") {}
            Text("Heading")
            Image(systemName: "star")
            TextField("Name", text: .constant(""))
            Color.red
            Button(action: {}) { Color.red }
            Button("Last") {}
        })
        #expect(titles(menu) == ["First", "Last"])
    }

    @Test
    func menuIsASubmenuOfItsContent() throws {
        let menu = entries(editMenu)
        try #require(titles(menu) == ["Edit"])
        guard case let .submenu(_, isEnabled, children) = menu[0] else {
            Issue.record("expected a submenu")
            return
        }
        #expect(isEnabled)
        try #require(titles(children) == ["Copy", "-", "More"])
        guard case let .submenu(_, _, nested) = children[2] else {
            Issue.record("expected a nested submenu")
            return
        }
        #expect(titles(nested) == ["Deep"])
    }

    @Test
    func nestedSubmenuEntriesStayInsideTheirSubmenu() throws {
        let menu = entries(Group {
            Menu {
                Text("Ignored")
                ForEach(["A", "B"], id: \.self) { label in
                    Button(label) {}
                }
                Divider()
                Menu {
                } label: {
                    Text("Empty")
                }
                Menu {
                    Menu {
                        Button("Deep") {}
                    } label: {
                        Text("Leaf")
                    }
                } label: {
                    Text("Middle")
                }
            } label: {
                Text("Outer")
            }
            Menu {
                Button("Hidden") {}
            } label: {
                Color.red
            }
            Button("Sibling") {}
        })
        try #require(titles(menu) == ["Outer", "Sibling"])
        guard case let .submenu(_, _, outerChildren) = menu[0] else {
            Issue.record("expected outer submenu")
            return
        }
        try #require(titles(outerChildren) == ["A", "B", "-", "Empty", "Middle"])
        guard case let .submenu(_, _, emptyChildren) = outerChildren[3] else {
            Issue.record("expected empty submenu")
            return
        }
        #expect(emptyChildren.isEmpty)
        guard case let .submenu(_, _, middleChildren) = outerChildren[4] else {
            Issue.record("expected middle submenu")
            return
        }
        try #require(titles(middleChildren) == ["Leaf"])
        guard case let .submenu(_, _, leafChildren) = middleChildren[0] else {
            Issue.record("expected leaf submenu")
            return
        }
        #expect(titles(leafChildren) == ["Deep"])
    }

    private final class Model: ObservableObject {
        var chosen = 0
    }

    private struct Chooser: View {
        @EnvironmentObject var model: Model

        var body: some View {
            Button("Choose") { model.chosen += 1 }
        }
    }

    @Test
    func menuButtonItemsSeeItsEnvironmentAndRunTheirActions() throws {
        _ = NSApplication.shared
        let model = Model()
        var environment = EnvironmentValues()
        environment[keyPath: Model.environmentStore] = model
        let anchor = MenuAnchorView()
        anchor.environment = environment
        anchor.content = AnyView(Menu {
            Chooser()
        } label: {
            Text("Nested")
        })
        let menu = anchor.entriesMenu.menu
        menu.delegate?.menuNeedsUpdate?(menu)
        let submenu = try #require(menu.items.first?.submenu)
        #expect(submenu.items.map(\.title) == ["Choose"])
        submenu.performActionForItem(at: 0)
        #expect(model.chosen == 1)
    }

    private struct TitledButton: View {
        @Environment(\.menuTitle) private var title

        var body: some View {
            Button(title) {}
        }
    }

    // It has no value to change, so only the environment tells two apart.
    private struct TitledMenu: View {
        var body: some View {
            Menu {
                TitledButton()
            } label: {
                Text("Titled")
            }
        }
    }

    private func anchor(in view: NSView) -> MenuAnchorView? {
        view as? MenuAnchorView ?? view.subviews.lazy.compactMap { anchor(in: $0) }.first
    }

    @Test
    func menuSeesAChangeOfAnAncestorsEnvironment() throws {
        _ = NSApplication.shared
        let frame = NSRect(x: 0, y: 0, width: 200, height: 100)
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: TitledMenu().environment(\.menuTitle, "Before"))
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let menu = try #require(anchor(in: host)).entriesMenu.menu
        // Not opened before the change: reading the key would make the menu follow it anyway.
        host.rootView = TitledMenu().environment(\.menuTitle, "After")
        host.layoutSubtreeIfNeeded()
        menu.delegate?.menuNeedsUpdate?(menu)
        #expect(menu.items.map(\.title) == ["After"])
    }

    @Test
    func pickerOptionsKeepTheirOwnShortcutAndState() throws {
        let menu = entries(Picker("Size", selection: .constant(1)) {
            Text("One").tag(1).keyboardShortcut("1")
            Text("Two").tag(2).disabled(true)
        }
        .keyboardShortcut("p"))
        try #require(titles(menu) == ["One", "Two"])
        guard case let .item(_, first, firstEnabled, _, _) = menu[0],
              case let .item(_, second, secondEnabled, _, _) = menu[1]
        else {
            Issue.record("expected two items")
            return
        }
        #expect(first == KeyboardShortcut("1"))
        #expect(second == nil)
        #expect(firstEnabled)
        #expect(!secondEnabled)
    }

    @Test
    func buttonWithADisabledTextStaysEnabled() throws {
        let menu = entries(Button {} label: { Text("Copy").disabled(true) })
        try #require(titles(menu) == ["Copy"])
        guard case let .item(_, _, isEnabled, _, _) = menu[0] else {
            Issue.record("expected an item")
            return
        }
        #expect(isEnabled)
    }

    @Test
    func pickerSectionsKeepTheirTitlesAndSeparation() throws {
        let menu = entries(Picker("Size", selection: .constant(1)) {
            Section("Small") {
                Text("One").tag(1)
            }
            Section("Large") {
                Text("Two").tag(2)
            }
        })
        try #require(titles(menu) == ["Small", "One", "-", "Large", "Two"])
        guard case let .item(_, _, isEnabled, _, _) = menu[0],
              case let .item(_, _, _, _, state) = menu[1]
        else {
            Issue.record("expected a title and an option")
            return
        }
        #expect(!isEnabled)
        #expect(state == .on)
    }

    @Test
    func menuStylePickerIsASubmenu() throws {
        let menu = entries(Picker("Size", selection: .constant(1)) {
            Text("One").tag(1)
        }
        .pickerStyle(.menu))
        try #require(titles(menu) == ["Size"])
        guard case let .submenu(_, _, options) = menu[0] else {
            Issue.record("expected a submenu")
            return
        }
        #expect(titles(options) == ["One"])
    }

    @Test
    func optionalSelectionChecksAndChoosesItsOption() throws {
        var size: Int? = 1
        let menu = entries(Picker("Size", selection: Binding(get: { size }, set: { size = $0 })) {
            Text("One").tag(1)
            Text("Two").tag(2)
        })
        try #require(titles(menu) == ["One", "Two"])
        guard case let .item(_, _, _, _, first) = menu[0],
              case let .item(_, _, _, .perform(choose), second) = menu[1]
        else {
            Issue.record("expected two items")
            return
        }
        #expect([first, second] == [.on, .off])
        choose()
        #expect(size == 2)
    }

    @Test
    func mixedToggleTurnsEverySourceOn() throws {
        var flags = [true, false]
        let sources = flags.indices.map { index in
            Binding(get: { flags[index] }, set: { flags[index] = $0 })
        }
        let menu = entries(Toggle(sources: sources, isOn: \.self) { Text("Flags") })
        try #require(titles(menu) == ["Flags"])
        guard case let .item(_, _, _, .perform(toggle), state) = menu[0] else {
            Issue.record("expected an item")
            return
        }
        #expect(state == .mixed)
        toggle()
        #expect(flags == [true, true])
    }

    private final class Choice {
        var flag = true
        var size = 1
    }

    @Test
    func togglesAndPickerOptionsAreCheckedItems() throws {
        let choice = Choice()
        let menu = entries(Group {
            Toggle("Flag", isOn: Binding(get: { choice.flag }, set: { choice.flag = $0 }))
            Picker("Size", selection: Binding(get: { choice.size }, set: { choice.size = $0 })) {
                Text("One").tag(1)
                Text("Two").tag(2)
            }
        })
        try #require(titles(menu) == ["Flag", "One", "Two"])
        guard case let .item(_, _, _, .perform(toggle), on) = menu[0],
              case let .item(_, _, _, _, first) = menu[1],
              case let .item(_, _, _, .perform(choose), second) = menu[2]
        else {
            Issue.record("expected three items")
            return
        }
        #expect([on, first, second] == [.on, .on, .off])
        toggle()
        choose()
        #expect(!choice.flag)
        #expect(choice.size == 2)
    }

    @Test
    func sectionsAreSeparatedUnderTheirTitles() throws {
        let menu = entries(Group {
            Button("Loose") {}
            Section("Title") {
                Button("Titled") {}
            }
            Section {
                Button("Untitled") {}
            }
        })
        try #require(titles(menu) == ["Loose", "-", "Title", "Titled", "-", "Untitled"])
        guard case let .item(_, _, isEnabled, _, _) = menu[2] else {
            Issue.record("expected the title")
            return
        }
        #expect(!isEnabled)
    }

    @Test
    func sectionKeepsItsButtons() {
        let menu = entries(Group {
            Section {
                Button("Inside") {}
            }
        })
        #expect(titles(menu) == ["Inside"])
    }
}
#endif
