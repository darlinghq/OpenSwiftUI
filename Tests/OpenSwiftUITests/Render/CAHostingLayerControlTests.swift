//
//  CAHostingLayerControlTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import OpenSwiftUI
@_spi(ForUIKitOnly)
@_spi(ForAppKitOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import QuartzCore
import Testing

private final class ValueBox {
    var value: Bool
    init(_ value: Bool) { self.value = value }
}

private struct StatefulToggle<S: ToggleStyle>: View {
    @State private var isOn = false
    let style: S
    let box: ValueBox

    var body: some View {
        Toggle("", isOn: Binding(
            get: { isOn },
            set: {
                isOn = $0
                box.value = $0
            }
        ))
        .toggleStyle(style)
        .labelsHidden()
    }
}

@MainActor
@Suite(.tags(.aigc))
struct CAHostingLayerControlTests {
    @Test
    func checkboxTogglesAndRedrawsInLayer() {
        let box = ValueBox(false)
        let layer = CAHostingLayer(rootView: StatefulToggle(style: .checkbox, box: box))
        layer.frame = CGRect(x: 0, y: 0, width: 40, height: 40)
        layer._renderForTest(interval: 0)
        let before = renderBytes(layer, width: 40, height: 40)

        click(layer, at: CGPoint(x: 20, y: 20))
        #expect(box.value == true)
        layer._renderForTest(interval: 0.016)
        let after = renderBytes(layer, width: 40, height: 40)
        #expect(before != after)
    }

    @Test
    func disabledCheckboxIgnoresClickInLayer() {
        let box = ValueBox(false)
        let layer = CAHostingLayer(rootView: StatefulToggle(style: .checkbox, box: box).disabled(true))
        layer.frame = CGRect(x: 0, y: 0, width: 40, height: 40)
        layer._renderForTest(interval: 0)

        click(layer, at: CGPoint(x: 20, y: 20))
        #expect(box.value == false)
    }

    @Test
    func switchTogglesAndRedrawsInLayer() {
        let box = ValueBox(false)
        let layer = CAHostingLayer(rootView: StatefulToggle(style: .switch, box: box))
        layer.frame = CGRect(x: 0, y: 0, width: 80, height: 40)
        layer._renderForTest(interval: 0)
        let before = renderBytes(layer, width: 80, height: 40)

        click(layer, at: CGPoint(x: 40, y: 20))
        #expect(box.value == true)
        layer._renderForTest(interval: 0.016)
        let after = renderBytes(layer, width: 80, height: 40)
        #expect(before != after)
    }

    @Test
    func disabledSwitchIgnoresClickInLayer() {
        let box = ValueBox(false)
        let layer = CAHostingLayer(rootView: StatefulToggle(style: .switch, box: box).disabled(true))
        layer.frame = CGRect(x: 0, y: 0, width: 80, height: 40)
        layer._renderForTest(interval: 0)

        click(layer, at: CGPoint(x: 40, y: 20))
        #expect(box.value == false)
    }

    @Test
    func controlGroupBorderedButtonTriggersInLayer() {
        var taps = 0
        let root = ControlGroup {
            Button("Run") { taps += 1 }
        }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 120, height: 40)
        layer._renderForTest(interval: 0)

        click(layer, at: CGPoint(x: 60, y: 20))
        #expect(taps == 1)
    }
}

@MainActor
private func renderBytes(_ layer: CALayer, width: Int, height: Int) -> [UInt8] {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: width * 4,
        bitsPerPixel: 32
    )!
    let context = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    layer.render(in: context)
    guard let data = rep.bitmapData else { return [] }
    return Array(UnsafeBufferPointer(start: data, count: width * height * 4))
}

@MainActor
private func click<Content: View>(_ layer: CAHostingLayer<Content>, at point: CGPoint) {
    _ = layer.send(event: .mousePressed(button: .primary, location: point, instant: .now))
    _ = layer.send(event: .mouseLifted(button: .primary, location: point, instant: .now))
}
#endif
