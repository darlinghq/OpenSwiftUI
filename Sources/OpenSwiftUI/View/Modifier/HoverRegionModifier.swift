@_spi(Private)
import OpenSwiftUICore

/// A modifier that reports when the pointer enters or leaves the modified view.
///
/// The stored property layout matches the public frozen declaration, because
/// clients inline `View.onHover(perform:)` and construct this type directly.
@frozen
public struct _HoverRegionModifier: PrimitiveViewModifier {
    public let callback: (Bool) -> Void

    @inlinable
    public init(_ callback: @escaping (Bool) -> Void) {
        self.callback = callback
    }

    nonisolated public static func _makeView(
        modifier _: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        body(_Graph(), inputs)
    }

    nonisolated public static func _makeViewList(
        modifier _: _GraphValue<Self>,
        inputs: _ViewListInputs,
        body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs
    ) -> _ViewListOutputs {
        body(_Graph(), inputs)
    }
}

/// Carries help text for the modified view. Tooltips are not presented by this
/// backend, so the view is passed through unchanged.
struct _HelpTextModifier: PrimitiveViewModifier {
    var text: Text

    nonisolated static func _makeView(
        modifier _: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        body(_Graph(), inputs)
    }

    nonisolated static func _makeViewList(
        modifier _: _GraphValue<Self>,
        inputs: _ViewListInputs,
        body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs
    ) -> _ViewListOutputs {
        body(_Graph(), inputs)
    }
}

extension View {
    nonisolated public func help(_ text: LocalizedStringKey) -> some View {
        modifier(_HelpTextModifier(text: Text(text)))
    }

    nonisolated public func help<S>(_ text: S) -> some View where S: StringProtocol {
        modifier(_HelpTextModifier(text: Text(String(text))))
    }

    nonisolated public func onHover(perform action: @escaping (Bool) -> Void) -> some View {
        modifier(_HoverRegionModifier(action))
    }
}
