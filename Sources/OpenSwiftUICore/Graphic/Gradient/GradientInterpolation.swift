// Copyright (C) 2026 Lubos Dolezel

import Foundation

extension ResolvedGradient.ColorSpace {
    package func drawingStops(_ stops: [ResolvedGradient.Stop]) -> [ResolvedGradient.Stop] {
        guard self != .device, let first = stops.first else { return stops }
        // The Core Graphics painter interpolates in its output space. Sample
        // the chosen space within each interval before handing it to that painter.
        var result = [first]
        for (start, end) in zip(stops, stops.dropFirst()) {
            if start.location < end.location {
                for step in 1..<16 {
                    let fraction = Float(step) / 16
                    result.append(.init(color: mix(start.color, end.color, by: fraction),
                        location: start.location + (end.location - start.location) * CGFloat(fraction)))
                }
            }
            result.append(end)
        }
        return result
    }

    func mix(_ lhs: Color.Resolved, _ rhs: Color.Resolved, by fraction: Float) -> Color.Resolved {
        func interpolate(_ a: Float, _ b: Float) -> Float { a + (b - a) * fraction }
        let opacity = interpolate(lhs.opacity, rhs.opacity)
        switch self {
        case .device:
            return Color.Resolved(red: interpolate(lhs.red, rhs.red),
                green: interpolate(lhs.green, rhs.green), blue: interpolate(lhs.blue, rhs.blue),
                opacity: opacity)
        case .linear:
            return Color.Resolved(linearRed: interpolate(lhs.linearRed, rhs.linearRed),
                linearGreen: interpolate(lhs.linearGreen, rhs.linearGreen),
                linearBlue: interpolate(lhs.linearBlue, rhs.linearBlue), opacity: opacity)
        case .perceptual:
            let a = Self.oklab(lhs)
            let b = Self.oklab(rhs)
            let rgb = Self.linearRGB(a + (b - a) * fraction)
            return Color.Resolved(linearRed: rgb.x, linearGreen: rgb.y, linearBlue: rgb.z, opacity: opacity)
        }
    }

    // Oklab's published transforms between extended linear sRGB and Oklab.
    // https://bottosson.github.io/posts/oklab/
    private static func oklab(_ color: Color.Resolved) -> SIMD3<Float> {
        let r = color.linearRed, g = color.linearGreen, b = color.linearBlue
        let l = cbrtf(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrtf(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrtf(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return SIMD3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    private static func linearRGB(_ lab: SIMD3<Float>) -> SIMD3<Float> {
        let lRoot = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z
        let mRoot = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z
        let sRoot = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
        let l = lRoot * lRoot * lRoot, m = mRoot * mRoot * mRoot, s = sRoot * sRoot * sRoot
        return SIMD3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    }
}
