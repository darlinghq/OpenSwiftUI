// Copyright (C) 2026 Lubos Dolezel

import OpenAttributeGraphShims

// MARK: - Subview

/// A view that is a child of the container the `subviews` transform of a `Group` is called for.
///
/// A subview is a view like the one it was made from; its container values (tag, and the values set with
/// `containerValue(_:_:)`) are readable through ``containerValues``.
@available(OpenSwiftUI_v6_0, *)
public struct Subview: View, Identifiable, PrimitiveView, UnaryView {
    /// The identity of a subview among its siblings.
    public struct ID: Hashable {
        let base: AnyHashable

        public static func == (a: Subview.ID, b: Subview.ID) -> Bool {
            a.base == b.base
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(base)
        }
    }

    var element: _VariadicView.Children.Element

    init(element: _VariadicView.Children.Element) {
        self.element = element
    }

    /// The identity of the subview.
    public var id: Subview.ID {
        ID(base: element.id)
    }

    /// The container values of the subview.
    public var containerValues: ContainerValues {
        ContainerValues(base: element.traits)
    }

    nonisolated public static func _makeView(view: _GraphValue<Subview>, inputs: _ViewInputs) -> _ViewOutputs {
        _VariadicView.Children.Element._makeView(view: view[\.element], inputs: inputs)
    }

    nonisolated public static func _makeViewList(view: _GraphValue<Subview>, inputs: _ViewListInputs) -> _ViewListOutputs {
        _ViewListOutputs.unaryViewList(view: view, inputs: inputs)
    }
}

@available(*, unavailable)
extension Subview: Sendable {}

@available(*, unavailable)
extension Subview.ID: Sendable {}

// MARK: - SubviewsCollection

/// The subviews of a container, as a random-access collection of ``Subview``.
@available(OpenSwiftUI_v6_0, *)
public struct SubviewsCollection: RandomAccessCollection {
    package var children: _VariadicView.Children

    init(children: _VariadicView.Children) {
        self.children = children
    }

    public var startIndex: Int { children.startIndex }

    public var endIndex: Int { children.endIndex }

    public func index(before i: Int) -> Int { i - 1 }

    public func index(after i: Int) -> Int { i + 1 }

    public subscript(index: Int) -> Subview {
        Subview(element: children[index])
    }

    public subscript(bounds: Range<Int>) -> SubviewsCollectionSlice {
        SubviewsCollectionSlice(children: children, bounds: bounds)
    }
}

@available(*, unavailable)
extension SubviewsCollection: Sendable {}

@available(OpenSwiftUI_v6_0, *)
extension SubviewsCollection: View, MultiView, PrimitiveView {
    nonisolated public static func _makeViewList(
        view: _GraphValue<SubviewsCollection>,
        inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        _VariadicView.Children._makeViewList(view: view[\.children], inputs: inputs)
    }

    nonisolated public static func _viewListCount(inputs: _ViewListCountInputs) -> Int? {
        nil
    }
}

// MARK: - SubviewsCollectionSlice

/// A contiguous part of a ``SubviewsCollection``.
@available(OpenSwiftUI_v6_0, *)
public struct SubviewsCollectionSlice: RandomAccessCollection {
    var children: _VariadicView.Children
    var bounds: Range<Int>

    init(children: _VariadicView.Children, bounds: Range<Int>) {
        self.children = children
        self.bounds = bounds
    }

    public var startIndex: Int { bounds.lowerBound }

    public var endIndex: Int { bounds.upperBound }

    public subscript(index: Int) -> Subview {
        Subview(element: children[index])
    }

    public subscript(bounds: Range<Int>) -> SubviewsCollectionSlice {
        SubviewsCollectionSlice(children: children, bounds: bounds)
    }
}

@available(*, unavailable)
extension SubviewsCollectionSlice: Sendable {}

@available(OpenSwiftUI_v6_0, *)
extension SubviewsCollectionSlice: View, MultiView, PrimitiveView {
    nonisolated public static func _makeViewList(
        view: _GraphValue<SubviewsCollectionSlice>,
        inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        _VariadicView.Children._makeViewList(view: view[\.children], inputs: inputs)
    }

    nonisolated public static func _viewListCount(inputs: _ViewListCountInputs) -> Int? {
        nil
    }
}

// MARK: - Group(subviews:transform:)

/// The content of a ``Group`` made with ``Group/init(subviews:transform:)``: the subviews of `Subviews`,
/// transformed by a closure into `Content`.
@available(OpenSwiftUI_v6_0, *)
public struct GroupElementsOfContent<Subviews, Content>: View where Subviews: View, Content: View {
    let subviews: Subviews
    let transform: (SubviewsCollection) -> Content

    init(subviews: Subviews, transform: @escaping (SubviewsCollection) -> Content) {
        self.subviews = subviews
        self.transform = transform
    }

    @MainActor
    public var body: some View {
        _VariadicView.Tree(SubviewsTransformRoot(transform: transform)) { subviews }
    }
}

@available(*, unavailable)
extension GroupElementsOfContent: Sendable {}

private struct SubviewsTransformRoot<Content: View>: _VariadicView.MultiViewRoot {
    let transform: (SubviewsCollection) -> Content

    func body(children: _VariadicView.Children) -> some View {
        transform(SubviewsCollection(children: children))
    }
}

@available(OpenSwiftUI_v6_0, *)
extension Group {
    /// Constructs a group from the subviews of `view`, after `transform` has rearranged them.
    ///
    /// - Parameters:
    ///   - view: The view whose subviews are read.
    ///   - transform: Makes the content of the group from the collection of subviews of `view`.
    public init<Base, Result>(
        subviews view: Base,
        @ViewBuilder transform: @escaping (SubviewsCollection) -> Result
    ) where Content == GroupElementsOfContent<Base, Result>, Base: View, Result: View {
        self.init(_content: GroupElementsOfContent(subviews: view, transform: transform))
    }
}
