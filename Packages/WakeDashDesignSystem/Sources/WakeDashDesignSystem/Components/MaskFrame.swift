import SwiftUI
import UIKit

/// What the camera sees, through Pebble's diving mask.
public struct MaskFrame: View {
    let preview: CALayer?
    let isMatched: Bool
    /// Nothing to see: the camera is off or missing.
    let isFogged: Bool

    public init(preview: CALayer?, isMatched: Bool = false, isFogged: Bool = false) {
        self.preview = preview
        self.isMatched = isMatched
        self.isFogged = isFogged
    }

    public var body: some View {
        ZStack {
            MaskOutline(path: PebbleArt.maskStraps).fill(Color(hex: 0x0B2530))
            MaskOutline(path: PebbleArt.mask).fill(isMatched ? Color(hex: 0x3FA79C) : Color(hex: 0xFF7A5C))
            Group {
                if isFogged { fog } else { camera }
            }
            .clipShape(MaskOutline(path: PebbleArt.maskGlass))
            MaskOutline(path: PebbleArt.maskShine).stroke(.white.opacity(0.5), style: .init(lineWidth: 8, lineCap: .round))
        }
        .aspectRatio(MaskOutline.size, contentMode: .fit)
        .animation(Motion.step, value: isMatched)
        .accessibilityElement()
        .accessibilityLabel(isFogged ? "The camera is off" : "Camera")
        .accessibilityHint(isFogged ? Text(verbatim: "") : Text("Point the back of the iPhone at the code"))
    }

    private var camera: some View {
        ZStack {
            Color.black
            if let preview { LayerView(layer: preview) }
        }
    }

    private var fog: some View {
        ZStack {
            Color(hex: 0xB9CFD4)
            MaskOutline(path: Self.mist).fill(Color(hex: 0xDCE9EC))
            MaskOutline(path: Path(outline: "M150 176Q196 146 244 176"))
                .stroke(Color(hex: 0x7D98A0), style: .init(lineWidth: 9, lineCap: .round))
            MaskOutline(path: Path { $0.addPath(.circle(162, 122, 8)); $0.addPath(.circle(232, 122, 8)) })
                .fill(Color(hex: 0x7D98A0))
        }
    }

    private static let mist = Path { path in
        for (x, y, radius) in [(110, 110, 38), (170, 90, 30), (250, 120, 46), (190, 150, 34), (300, 90, 26)] as [(CGFloat, CGFloat, CGFloat)] {
            path.addPath(.circle(x, y, radius))
        }
    }
}

private struct MaskOutline: Shape {
    static let size = CGSize(width: 390, height: 280)
    let path: Path

    func path(in rect: CGRect) -> Path {
        path.applying(CGAffineTransform(scaleX: rect.width / Self.size.width, y: rect.height / Self.size.height))
            .offsetBy(dx: rect.minX, dy: rect.minY)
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
        IconButton("Flashlight", systemImage: isOn ? "flashlight.on.fill" : "flashlight.off.fill", role: .sea) { isOn.toggle() }
            .accessibilityValue(isOn ? "On" : "Off")
    }
}
