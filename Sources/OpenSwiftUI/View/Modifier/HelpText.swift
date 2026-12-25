// Copyright (C) 2026 Lubos Dolezel

@_spi(Private)
import OpenSwiftUICore

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Adds help text to the view, shown as a tooltip where the platform has one.
    ///
    /// - Parameter text: The text to use as help.
    nonisolated public func help(_ text: Text) -> some View {
        modifier(_HelpTextModifier(text: text))
    }
}
