// Copyright (C) 2026 Lubos Dolezel

/// A gradient that fills a shape along its top-to-bottom axis.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct AnyGradient: Hashable, PrimitiveShapeStyle {
    @usableFromInline
    final class Storage: Sendable {
        let gradient: Gradient
        let space: Gradient.ColorSpace

        init(gradient: Gradient, space: Gradient.ColorSpace) {
            self.gradient = gradient
            self.space = space
        }
    }

    @usableFromInline
    let storage: Storage

    public init(_ gradient: Gradient) {
        self.init(gradient, space: .device)
    }

    private init(_ gradient: Gradient, space: Gradient.ColorSpace) {
        storage = Storage(gradient: gradient, space: space)
    }

    /// Returns a gradient that interpolates between its stops in the given color space.
    public func colorSpace(_ space: Gradient.ColorSpace) -> AnyGradient {
        AnyGradient(storage.gradient, space: space)
    }

    public static func == (lhs: AnyGradient, rhs: AnyGradient) -> Bool {
        lhs.storage.gradient == rhs.storage.gradient && lhs.storage.space == rhs.storage.space
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(storage.gradient)
        hasher.combine(storage.space)
    }

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        storage.gradient._apply(kind: .linear, startPoint: .top, endPoint: .bottom,
            startRadius: 0, endRadius: 0, colorSpace: storage.space.base, to: &shape)
    }
}

@available(OpenSwiftUI_v4_0, *)
extension Color {
    /// Returns a vertical gradient derived from this color.
    public var gradient: AnyGradient {
        AnyGradient(Gradient(colors: [Color(provider: GradientHighlight(base: self)), self]))
    }

    private struct GradientHighlight: ColorProvider {
        var base: Color

        func resolve(in environment: EnvironmentValues) -> Color.Resolved {
            let color = base.provider.resolve(in: environment)
            let lightness = (min(color.red, color.green, color.blue) + max(color.red, color.green, color.blue)) / 2
            guard lightness >= 0, lightness < 1 else { return color }

            // Raise lightness while keeping hue, saturation and alpha.
            let highlight = min(lightness + 0.15, 1)
            let oldRange = min(lightness, 1 - lightness)
            let newRange = min(highlight, 1 - highlight)
            let scale = oldRange > 0 ? newRange / oldRange : 0
            return .init(red: highlight + (color.red - lightness) * scale,
                         green: highlight + (color.green - lightness) * scale,
                         blue: highlight + (color.blue - lightness) * scale,
                         opacity: color.opacity)
        }
    }
}
