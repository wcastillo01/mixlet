import AppKit
import SwiftUI

/// NSSlider whose knob can be double-clicked. SwiftUI's Slider swallows the clicks.
final class KnobSlider: NSSlider {
    var onDoubleClickKnob: (() -> Void)?
    private var pressStartedOnKnob = false

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let onKnob = (cell as? NSSliderCell)?.knobRect(flipped: isFlipped)
            .insetBy(dx: -2, dy: -2).contains(point) ?? false
        if event.clickCount == 1 {
            // A click on the bare track moves the knob there; that must not count.
            pressStartedOnKnob = onKnob
        } else if event.clickCount == 2, onKnob, pressStartedOnKnob {
            onDoubleClickKnob?()
            return
        }
        super.mouseDown(with: event)
    }
}

struct VolumeSlider: NSViewRepresentable {
    var value: Double
    var label: String
    var onChange: (Double) -> Void
    var onDoubleClickKnob: () -> Void

    final class Coordinator: NSObject {
        var onChange: (Double) -> Void = { _ in }
        @objc func changed(_ sender: NSSlider) { onChange(sender.doubleValue) }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> KnobSlider {
        let slider = KnobSlider()
        slider.minValue = 0
        slider.maxValue = 1
        slider.controlSize = .small
        slider.isContinuous = true
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.changed(_:))
        return slider
    }

    func updateNSView(_ slider: KnobSlider, context: Context) {
        context.coordinator.onChange = onChange
        slider.onDoubleClickKnob = onDoubleClickKnob
        if slider.doubleValue != value { slider.doubleValue = value }
        slider.setAccessibilityLabel(label)
    }
}
