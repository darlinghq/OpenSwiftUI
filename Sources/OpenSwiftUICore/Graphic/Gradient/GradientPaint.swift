//
//  GradientPaint.swift
//  OpenSwiftUICore
//
//  Darling: a gradient as a paint, drawn into an image through Core Graphics (the pinned OpenSwiftUI draws no gradient).

#if canImport(Darwin)
public import CoreGraphics
import OpenSwiftUI_SPI
#endif

package struct GradientPaint: ResolvedPaint {
    package var gradient: ResolvedGradient

    package init(_ gradient: ResolvedGradient) {
        self.gradient = gradient
    }

    package var isOpaque: Bool { !gradient.stops.isEmpty && gradient.stops.allSatisfy { $0.color.opacity == 1 } }
    package var isClear: Bool { gradient.stops.allSatisfy(\.color.isClear) }
    package var resolvedGradient: ResolvedGradient? { gradient }
    package static var leafProtobufTag: CodableResolvedPaint.Tag? { nil }
    package func encode(to encoder: inout ProtobufEncoder) throws {}

    // GraphicsContext has no Core Graphics context in this OpenSwiftUI, so a gradient is drawn by the shape layer
    // (ShapeLayerHelper), which sets makeImage's result as the contents of the layer.
    package func draw(path: Path, style: PathDrawingStyle, in context: GraphicsContext, bounds: CGRect?) {
        _openSwiftUIUnimplementedFailure()
    }

    #if canImport(Darwin)
    /// The gradient clipped to `path`, as a bitmap of `size` points at `scale`. `path` and `bounds` (the rect of the shape,
    /// which the unit points refer to) are in the coordinates of the layer: origin at its top left, y down.
    package func makeImage(path: CGPath, bounds: CGRect, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int((size.width * scale).rounded(.up))
        let height = Int((size.height * scale).rounded(.up))
        guard width > 0, height > 0, !gradient.stops.isEmpty,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = _CGBitmapContextCreate(width, height, space, CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let geometry = gradient.geometry(in: bounds)
        switch gradient.kind {
        case .linear where geometry.start == geometry.end: return nil
        case .radial where !(geometry.endRadius > geometry.startRadius): return nil
        default: break
        }
        // The stops go over as numbers: CGGradientCreateWithColors checks the class of each CGColor and refuses the ones
        // this CGColor produces. Color.Resolved's accessors are the encoded sRGB components, which this takes.
        var locations = gradient.stops.map(\.location)
        var components = gradient.stops.flatMap { [CGFloat($0.color.red), CGFloat($0.color.green), CGFloat($0.color.blue), CGFloat($0.color.opacity)] }
        guard let cgGradient = CGGradientCreateWithColorComponents(space, &components, &locations, locations.count)?.takeRetainedValue()
        else { return nil }
        // y down, in points, as the shape's own coordinates are.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.addPath(path)
        CGContextClip(context)
        // Extend past both end points (CGGradientDrawingOptions: before start 1, after end 2; CF_OPTIONS is a RawRepresentable here).
        let options = CGGradientDrawingOptions(rawValue: 0x03)
        switch gradient.kind {
        case .linear:
            CGContextDrawLinearGradient(context, cgGradient, geometry.start, geometry.end, options)
        case .radial:
            CGContextDrawRadialGradient(context, cgGradient, geometry.start, geometry.startRadius, geometry.end, geometry.endRadius, options)
        }
        return context.makeImage()
    }
    #endif
}
