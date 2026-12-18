// Copyright (C) 2026 Lubos Dolezel

public import Foundation

/// A two-dimensional gradient defined by a 2D grid of positioned colors.
///
/// The colors of the grid's points are interpolated across the shape that it fills.
///
/// Stub: drawing is approximated. The mesh is drawn as a vertical linear gradient whose stops are the average
/// color of each row of the grid, so the horizontal variation, the control points of Bezier locations and the
/// smoothing of colors are not drawn; how the interpolation between the points is done is not established.
@available(OpenSwiftUI_v6_0, *)
public struct MeshGradient: ShapeStyle, View, Equatable, Sendable {
    /// The positions of the points of the grid.
    public enum Locations: Equatable, Sendable {
        /// The positions of the points, row by row, in the unit square.
        case points([SIMD2<Float>])

        /// The positions and the control points of the points, row by row.
        case bezierPoints([MeshGradient.BezierPoint])
    }

    /// The colors of the points of the grid.
    public enum Colors: Equatable, Sendable {
        /// The colors, row by row, resolved in the environment of the shape.
        case colors([Color])

        /// The colors, row by row, already resolved.
        case resolvedColors([Color.Resolved])
    }

    /// A point of the grid with the control points of the curves that leave it.
    @frozen
    public struct BezierPoint: Equatable, Sendable {
        public var position: SIMD2<Float>

        public var leadingControlPoint: SIMD2<Float>

        public var topControlPoint: SIMD2<Float>

        public var trailingControlPoint: SIMD2<Float>

        public var bottomControlPoint: SIMD2<Float>

        @_alwaysEmitIntoClient
        public init(
            position: SIMD2<Float>,
            leadingControlPoint: SIMD2<Float>,
            topControlPoint: SIMD2<Float>,
            trailingControlPoint: SIMD2<Float>,
            bottomControlPoint: SIMD2<Float>
        ) {
            self.position = position
            self.leadingControlPoint = leadingControlPoint
            self.topControlPoint = topControlPoint
            self.trailingControlPoint = trailingControlPoint
            self.bottomControlPoint = bottomControlPoint
        }
    }

    /// The number of points along the horizontal axis.
    public var width: Int

    /// The number of points along the vertical axis.
    public var height: Int

    /// The positions of the points.
    public var locations: MeshGradient.Locations

    /// The colors of the points.
    public var colors: MeshGradient.Colors

    /// The color that shows where the mesh does not cover the shape.
    public var background: Color

    /// A Boolean value that indicates whether the colors are interpolated smoothly.
    public var smoothsColors: Bool

    /// The color space the colors are interpolated in.
    public var colorSpace: Gradient.ColorSpace

    /// Creates a mesh gradient.
    public init(
        width: Int,
        height: Int,
        locations: MeshGradient.Locations,
        colors: MeshGradient.Colors,
        background: Color = .clear,
        smoothsColors: Bool = true,
        colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = locations
        self.colors = colors
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }

    /// Creates a mesh gradient from the positions and the colors of its points.
    @_alwaysEmitIntoClient
    public init(
        width: Int,
        height: Int,
        points: [SIMD2<Float>],
        colors: [Color],
        background: Color = .clear,
        smoothsColors: Bool = true,
        colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(
            width: width, height: height, locations: .points(points), colors: .colors(colors),
            background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    /// Creates a mesh gradient from the positions and the already resolved colors of its points.
    @_alwaysEmitIntoClient
    public init(
        width: Int,
        height: Int,
        points: [SIMD2<Float>],
        resolvedColors: [Color.Resolved],
        background: Color = .clear,
        smoothsColors: Bool = true,
        colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(
            width: width, height: height, locations: .points(points), colors: .resolvedColors(resolvedColors),
            background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    /// Creates a mesh gradient from Bezier points and the colors of the points.
    @_alwaysEmitIntoClient
    public init(
        width: Int,
        height: Int,
        bezierPoints: [MeshGradient.BezierPoint],
        colors: [Color],
        background: Color = .clear,
        smoothsColors: Bool = true,
        colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(
            width: width, height: height, locations: .bezierPoints(bezierPoints), colors: .colors(colors),
            background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    /// Creates a mesh gradient from Bezier points and the already resolved colors of the points.
    @_alwaysEmitIntoClient
    public init(
        width: Int,
        height: Int,
        bezierPoints: [MeshGradient.BezierPoint],
        resolvedColors: [Color.Resolved],
        background: Color = .clear,
        smoothsColors: Bool = true,
        colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(
            width: width, height: height, locations: .bezierPoints(bezierPoints), colors: .resolvedColors(resolvedColors),
            background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    @MainActor
    public var body: _ShapeView<Rectangle, MeshGradient> {
        _ShapeView(shape: Rectangle(), style: self, fillStyle: FillStyle())
    }

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        let environment = shape.environment
        let resolved: [Color.Resolved]
        switch colors {
        case let .colors(colors): resolved = colors.map { $0.resolve(in: environment) }
        case let .resolvedColors(colors): resolved = colors
        }
        guard width > 0, height > 0, resolved.count >= width * height else {
            background._apply(to: &shape)
            return
        }
        var stops = [Gradient.Stop]()
        for row in 0 ..< height {
            let cells = resolved[(row * width) ..< ((row + 1) * width)]
            let count = Float(cells.count)
            let average = Color.Resolved(
                linearRed: cells.reduce(0) { $0 + $1.linearRed } / count,
                linearGreen: cells.reduce(0) { $0 + $1.linearGreen } / count,
                linearBlue: cells.reduce(0) { $0 + $1.linearBlue } / count,
                opacity: cells.reduce(0) { $0 + $1.opacity } / count)
            stops.append(Gradient.Stop(color: Color(average), location: height > 1 ? CGFloat(row) / CGFloat(height - 1) : 0))
        }
        Gradient(stops: stops)._apply(kind: .linear, startPoint: .top, endPoint: .bottom,
            startRadius: 0, endRadius: 0, colorSpace: colorSpace.base, to: &shape)
    }

    public typealias Resolved = Never
}
