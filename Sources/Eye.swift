import AppKit
import SwiftUI

/// One eye for the panel, the menu bar and the app icon: closed = the Mac may sleep, open = awake.
enum Eye {
    static func outline(in rect: CGRect, open: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let left = CGPoint(x: rect.minX, y: rect.midY), right = CGPoint(x: rect.maxX, y: rect.midY)
        path.move(to: left)
        path.addQuadCurve(to: right, control: CGPoint(x: rect.midX, y: rect.midY + rect.height * (0.9 - 1.8 * open)))
        path.addQuadCurve(to: left, control: CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.9))
        path.closeSubpath()
        return path
    }

    static func lashes(in rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        for t in [0.2, 0.5, 0.8] as [CGFloat] {
            let x = rect.minX + rect.width * t
            let y = rect.midY + rect.height * 0.9 * 2 * t * (1 - t)
            let lean = (t - 0.5) * rect.height * 0.5
            path.move(to: CGPoint(x: x + lean * 0.35, y: y + rect.height * 0.1))
            path.addLine(to: CGPoint(x: x + lean, y: y + rect.height * 0.34))
        }
        return path
    }

    /// Black-and-clear picture that macOS tints to fit a light or dark menu bar.
    static func menuBarImage(open: Bool, onBattery: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let rect = CGRect(x: 2.5, y: open ? 2 : -1, width: 17, height: 13.5)
            context.setLineWidth(1.6)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.addPath(outline(in: rect, open: open ? 1 : 0))
            context.strokePath()
            if open {
                context.fillEllipse(in: CGRect(x: rect.midX - 2.9, y: rect.midY - 2.9, width: 5.8, height: 5.8))
                if onBattery { context.fillEllipse(in: CGRect(x: 18, y: 13.6, width: 3.6, height: 3.6)) }
            } else {
                context.addPath(lashes(in: rect))
                context.strokePath()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

private struct Outline: Shape {
    var open: CGFloat
    var animatableData: CGFloat { get { open } set { open = newValue } }
    func path(in rect: CGRect) -> Path { Path(Eye.outline(in: rect, open: open)) }
}

private struct Lashes: Shape {
    func path(in rect: CGRect) -> Path { Path(Eye.lashes(in: rect)) }
}

struct EyeView: View {
    var isOpen: Bool

    var body: some View {
        let open: CGFloat = isOpen ? 1 : 0
        ZStack {
            Circle()
                .fill(Theme.ice)
                .overlay(Circle().fill(Theme.ground).frame(width: 9, height: 9))
                .overlay(Circle().fill(.white).frame(width: 4, height: 4).offset(x: 4, y: -4))
                .frame(width: 23, height: 23)
                .clipShape(Outline(open: open).size(width: 62, height: 44).offset(x: -19.5, y: -10.5))
            Outline(open: open)
                .stroke(isOpen ? Theme.ice : Theme.quiet, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            Lashes()
                .stroke(Theme.quiet, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .opacity(isOpen ? 0 : 1)
        }
        .offset(y: isOpen ? 0 : -12)
        .frame(width: 62, height: 44)
        .accessibilityHidden(true)
    }
}
