import SwiftUI

/// The string of beads. Beads brighten one by one around the ring, starting beside the tassel.
struct BeadRing: View {
    var lit: Int
    var beads: Int

    /// Ring size and lit beads for a count and optional goal.
    static func layout(count: Int, goal: Int?, finished: Bool) -> (lit: Int, beads: Int) {
        let exact = goal.map { (20...40).contains($0) } ?? false
        let beads = exact ? (goal ?? 33) : 33
        if finished { return (beads, beads) }
        let round = (goal.map { $0 < 20 } ?? false) ? max(goal ?? 33, 1) : beads
        guard count > 0 else { return (0, beads) }
        let inRound = (count - 1) % round + 1
        return (Int((Double(inRound) / Double(round) * Double(beads)).rounded()), beads)
    }

    var body: some View {
        let palette = Theme.palette // read here so the drawing follows the chosen colours
        return Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: side * 0.48)
            let radius = side * 0.415
            let beadRadius = min(side * 0.036, radius * 2.75 / CGFloat(beads))

            let cord = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            context.stroke(cord, with: .color(palette.line), lineWidth: 1.5)

            for i in 0..<beads {
                let sweep = 2 * Double.pi - 0.34
                let angle = Double.pi / 2 + 0.17 + sweep * Double(i) / Double(max(beads - 1, 1))
                let x = center.x + radius * CGFloat(cos(angle))
                let y = center.y + radius * CGFloat(sin(angle))
                let on = i < lit
                let bead = CGRect(x: x - beadRadius, y: y - beadRadius, width: beadRadius * 2, height: beadRadius * 2)
                context.fill(Path(ellipseIn: bead), with: on
                    ? .radialGradient(Gradient(colors: [palette.beadHi, palette.bead]), center: CGPoint(x: x - beadRadius * 0.35, y: y - beadRadius * 0.4), startRadius: 0, endRadius: beadRadius * 1.3)
                    : .color(palette.beadOff))
                let shine = CGRect(x: x - beadRadius * 0.57, y: y - beadRadius * 0.62, width: beadRadius * 0.54, height: beadRadius * 0.54)
                context.fill(Path(ellipseIn: shine), with: .color(.white.opacity(on ? 0.85 : 0.2)))
            }

            let bottom = center.y + radius
            let w = side * 0.062
            let imam = CGRect(x: center.x - w / 2, y: bottom - w * 0.6, width: w, height: w * 1.3)
            context.fill(Path(roundedRect: imam, cornerRadius: w / 2), with: .color(palette.tassel))
            var tassel = Path()
            tassel.move(to: CGPoint(x: center.x - w * 0.24, y: imam.maxY + 2))
            tassel.addLine(to: CGPoint(x: center.x + w * 0.24, y: imam.maxY + 2))
            tassel.addLine(to: CGPoint(x: center.x + w * 0.48, y: imam.maxY + w * 1.3))
            tassel.addLine(to: CGPoint(x: center.x - w * 0.48, y: imam.maxY + w * 1.3))
            tassel.closeSubpath()
            context.fill(tassel, with: .color(palette.tassel.opacity(0.8)))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
