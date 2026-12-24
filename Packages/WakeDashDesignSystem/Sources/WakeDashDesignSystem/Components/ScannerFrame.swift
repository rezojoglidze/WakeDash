import SwiftUI
import UIKit

/// What the camera sees, with a dash to line the code up with.
public struct ScannerFrame: View {
    let preview: CALayer?
    let isMatched: Bool

    public init(preview: CALayer?, isMatched: Bool = false) {
        self.preview = preview
        self.isMatched = isMatched
    }

    public var body: some View {
        ZStack {
            Color.black
            if let preview { LayerView(layer: preview) }
            Capsule()
                .fill(isMatched ? Palette.success : .white)
                .frame(height: 5)
                .padding(.horizontal, Spacing.xl)
                .shadow(color: .black.opacity(0.4), radius: 4)
        }
        .clipShape(.rect(cornerRadius: Radius.card))
        .accessibilityElement()
        .accessibilityLabel("Camera")
        .accessibilityHint("Point the back of the iPhone at the code")
    }
}

private struct LayerView: UIViewRepresentable {
    let layer: CALayer

    final class Host: UIView {
        var content: CALayer? {
            didSet {
                guard content !== oldValue else { return }
                oldValue?.removeFromSuperlayer()
                if let content { layer.addSublayer(content) }
                setNeedsLayout()
            }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            content?.frame = bounds
            CATransaction.commit()
        }
    }

    func makeUIView(context: Context) -> Host { Host() }
    func updateUIView(_ view: Host, context: Context) { view.content = layer }
}

/// Switches the camera's light.
public struct TorchButton: View {
    @Binding var isOn: Bool

    public init(isOn: Binding<Bool>) { _isOn = isOn }

    public var body: some View {
        Button { isOn.toggle() } label: {
            Image(systemName: isOn ? "flashlight.on.fill" : "flashlight.off.fill")
                .font(.title3)
                .frame(width: 48, height: 48)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(Spacing.m)
        .accessibilityLabel("Light")
        .accessibilityValue(isOn ? "On" : "Off")
    }
}
