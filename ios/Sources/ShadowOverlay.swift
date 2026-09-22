import SwiftUI

/// Anonymous vector anatomy. No photographic texture, face, clothing or identity.
struct ShadowFigure: Shape {
    let rig: ShadowRig
    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Draw in a fixed anatomical coordinate space; never stretch a body.
        let scale = min(rect.width / 200, rect.height / 400)
        let w = 200 * scale, h = 400 * scale
        let origin = CGPoint(x: rect.midX - w / 2, y: rect.maxY - h)
        func point(_ key: String) -> CGPoint {
            let p = rig.points[key] ?? [0.5, 0.5]
            return CGPoint(x: origin.x + p[0] * w, y: origin.y + p[1] * h)
        }
        // Every subpath uses the same winding so overlaps form a solid shadow.
        func ellipse(_ box: CGRect) {
            let x = box.midX, y = box.midY, rx = box.width / 2, ry = box.height / 2, k = 0.5522847498
            path.move(to: CGPoint(x: x+rx, y: y))
            path.addCurve(to: CGPoint(x: x, y: y+ry), control1: CGPoint(x: x+rx, y: y+ry*k), control2: CGPoint(x: x+rx*k, y: y+ry))
            path.addCurve(to: CGPoint(x: x-rx, y: y), control1: CGPoint(x: x-rx*k, y: y+ry), control2: CGPoint(x: x-rx, y: y+ry*k))
            path.addCurve(to: CGPoint(x: x, y: y-ry), control1: CGPoint(x: x-rx, y: y-ry*k), control2: CGPoint(x: x-rx*k, y: y-ry))
            path.addCurve(to: CGPoint(x: x+rx, y: y), control1: CGPoint(x: x+rx*k, y: y-ry), control2: CGPoint(x: x+rx, y: y-ry*k)); path.closeSubpath()
        }
        func disc(_ p: CGPoint, _ r: CGFloat) { ellipse(CGRect(x: p.x-r, y: p.y-r, width: r*2, height: r*2)) }
        func limb(_ a: CGPoint, _ b: CGPoint, _ ra: CGFloat, _ rb: CGFloat) {
            let d = max(0.001, hypot(b.x-a.x, b.y-a.y)), nx = -(b.y-a.y)/d, ny = (b.x-a.x)/d
            path.move(to: CGPoint(x: a.x-nx*ra, y: a.y-ny*ra))
            path.addLine(to: CGPoint(x: b.x-nx*rb, y: b.y-ny*rb))
            path.addLine(to: CGPoint(x: b.x+nx*rb, y: b.y+ny*rb))
            path.addLine(to: CGPoint(x: a.x+nx*ra, y: a.y+ny*ra)); path.closeSubpath()
            disc(a, ra); disc(b, rb)
        }
        let head = point("nose"), ls = point("leftShoulder"), rs = point("rightShoulder"), lh = point("leftHip"), rh = point("rightHip")
        ellipse(CGRect(x: head.x-w*0.12, y: head.y-h*0.065, width: w*0.24, height: h*0.13))
        limb(CGPoint(x: head.x, y: head.y+h*0.045), CGPoint(x: (ls.x+rs.x)/2, y: (ls.y+rs.y)/2), w*0.05, w*0.065)
        path.move(to: CGPoint(x: rs.x-w*0.035, y: rs.y))
        path.addQuadCurve(to: CGPoint(x: ls.x+w*0.035, y: ls.y), control: CGPoint(x: head.x, y: ls.y-h*0.045))
        path.addCurve(to: CGPoint(x: lh.x+w*0.05, y: lh.y+h*0.04), control1: CGPoint(x: ls.x+w*0.025, y: ls.y+h*0.14), control2: CGPoint(x: lh.x+w*0.025, y: lh.y-h*0.06))
        path.addQuadCurve(to: CGPoint(x: rh.x-w*0.05, y: rh.y+h*0.04), control: CGPoint(x: (lh.x+rh.x)/2, y: lh.y+h*0.09))
        path.addCurve(to: CGPoint(x: rs.x-w*0.035, y: rs.y), control1: CGPoint(x: rh.x-w*0.025, y: rh.y-h*0.06), control2: CGPoint(x: rs.x-w*0.025, y: rs.y+h*0.14)); path.closeSubpath()
        for side in ["left", "right"] {
            let shoulder = point(side+"Shoulder"), elbow = point(side+"Elbow"), wrist = point(side+"Wrist")
            limb(shoulder, elbow, w*0.063, w*0.043); limb(elbow, wrist, w*0.043, w*0.029)
            ellipse(CGRect(x: wrist.x-w*0.036, y: wrist.y-h*0.008, width: w*0.072, height: h*0.048))
            let hip = point(side+"Hip"), knee = point(side+"Knee"), ankle = point(side+"Ankle")
            limb(hip, knee, w*0.09, w*0.052); limb(knee, ankle, w*0.052, w*0.03)
            ellipse(CGRect(x: ankle.x-w*0.056, y: ankle.y-h*0.008, width: w*0.135, height: h*0.035))
        }
        return path
    }
}

struct ShadowOverlay: View {
    let plan: CompositionPlan
    let catalog: CompositionCatalog
    var opacity = 0.32
    var body: some View {
        GeometryReader { geometry in
            ForEach(Array(plan.slots.enumerated()), id: \.offset) { index, slot in
                if let rig = catalog.rigs.first(where: { $0.id == slot.rig }) {
                    ShadowFigure(rig: rig).fill(.white)
                        .frame(width: geometry.size.width * slot.width, height: geometry.size.height * slot.height)
                        .scaleEffect(x: slot.mirror ? -1 : 1, y: 1)
                        .opacity(opacity)
                        .position(x: geometry.size.width * slot.x, y: geometry.size.height * (slot.foot-slot.height/2))
                    VStack(spacing: 3) {
                        Ellipse().stroke(Theme.lime.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(width: geometry.size.width * slot.width * 0.48, height: 10)
                        Text("\(index+1)").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.lime)
                    }.position(x: geometry.size.width * slot.x, y: geometry.size.height * slot.foot + 10)
                }
            }
        }.allowsHitTesting(false).accessibilityLabel("\(plan.people) pose shadows. \(plan.tip)")
    }
}
