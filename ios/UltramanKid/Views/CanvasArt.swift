import SwiftUI

struct IsoObjectView: View {
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 360, size.height / 240)
            ctx.translateBy(x: (size.width - 360 * s) / 2, y: (size.height - 240 * s) / 2)
            ctx.scaleBy(x: s, y: s)

            func poly(_ pts: [(CGFloat, CGFloat)], _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
                for p in pts.dropFirst() { path.addLine(to: CGPoint(x: p.0, y: p.1)) }
                path.closeSubpath()
                ctx.fill(path, with: .color(color))
                ctx.stroke(path, with: .color(Theme.ink), lineWidth: 1.6)
            }

            let silver = Theme.ink200
            let midGray = Theme.ink300
            let darkGray = Theme.ink400
            let deepGray = Color(hex: 0x8BA0B1)

            poly([(108, 132), (134, 114), (198, 114), (172, 132)], silver)
            poly([(172, 132), (198, 114), (198, 176), (172, 194)], midGray)
            poly([(108, 132), (172, 132), (172, 196), (108, 196)], Theme.silver)
            poly([(108, 60), (134, 42), (198, 42), (172, 60)], silver)
            poly([(172, 60), (198, 42), (198, 104), (172, 122)], midGray)
            poly([(108, 60), (172, 60), (172, 124), (108, 124)], Theme.silverSoft)
            poly([(172, 132), (198, 114), (198, 176), (172, 194)], Color(hex: 0x9FB2C2))
            poly([(172, 60), (198, 42), (198, 104), (172, 122)], Color(hex: 0x9FB2C2))
            poly([(198, 114), (224, 96), (224, 158), (198, 176)], deepGray)
            poly([(198, 42), (224, 24), (224, 86), (198, 104)], deepGray)

            var edges = Path()
            edges.move(to: CGPoint(x: 108, y: 132)); edges.addLine(to: CGPoint(x: 172, y: 132))
            edges.move(to: CGPoint(x: 108, y: 60)); edges.addLine(to: CGPoint(x: 172, y: 60))
            edges.move(to: CGPoint(x: 172, y: 60)); edges.addLine(to: CGPoint(x: 172, y: 132))
            edges.move(to: CGPoint(x: 108, y: 60)); edges.addLine(to: CGPoint(x: 108, y: 132))
            ctx.stroke(edges, with: .color(Color(hex: 0x6F8799).opacity(0.45)), lineWidth: 1)

            var arrow = Path()
            arrow.move(to: CGPoint(x: 92, y: 206)); arrow.addLine(to: CGPoint(x: 114, y: 206))
            ctx.stroke(arrow, with: .color(Theme.hero), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            var head = Path()
            head.move(to: CGPoint(x: 108, y: 200)); head.addLine(to: CGPoint(x: 116, y: 206)); head.addLine(to: CGPoint(x: 108, y: 212))
            ctx.stroke(head, with: .color(Theme.hero), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            ctx.draw(
                Text("正面").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.hero),
                at: CGPoint(x: 64, y: 206)
            )
        }
        .accessibilityHidden(true)
    }
}

struct IsoOptionView: View {
    let shape: IsoShape

    private var cells: [(CGFloat, CGFloat)] {
        switch shape {
        case .row: [(34, 30), (84, 30), (134, 30)]
        case .lShape: [(34, 30), (34, 80), (84, 80)]
        case .tee: [(84, 30), (34, 80), (84, 80), (134, 80)]
        case .square: [(34, 30), (84, 30), (34, 80), (84, 80)]
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 200, size.height / 130)
            ctx.translateBy(x: (size.width - 200 * s) / 2, y: (size.height - 130 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            for c in cells {
                let rect = CGRect(x: c.0, y: c.1, width: 46, height: 46)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(Theme.ink))
            }
        }
        .accessibilityHidden(true)
    }
}

struct WorksheetView: View {
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width / 600, size.height / 420)
            ctx.translateBy(x: (size.width - 600 * s) / 2, y: (size.height - 420 * s) / 2)
            ctx.scaleBy(x: s, y: s)

            let card = Path(roundedRect: CGRect(x: 8, y: 8, width: 584, height: 404), cornerRadius: 6)
            ctx.fill(card, with: .color(.white))
            ctx.stroke(card, with: .color(Theme.silver), lineWidth: 1)

            ctx.draw(Text("科学 · 有趣的磁铁").font(.system(size: 21, weight: .heavy)).foregroundStyle(Theme.ink), at: CGPoint(x: 88, y: 36), anchor: .leading)
            ctx.draw(Text("圈出能被磁铁吸引的物体。").font(.system(size: 16)).foregroundStyle(Theme.ink500), at: CGPoint(x: 28, y: 62), anchor: .leading)
            ctx.draw(Text("小星 · 演示作答").font(.system(size: 14)).foregroundStyle(Theme.ink400), at: CGPoint(x: 572, y: 36), anchor: .trailing)

            var line = Path()
            line.move(to: CGPoint(x: 28, y: 84)); line.addLine(to: CGPoint(x: 572, y: 84))
            ctx.stroke(line, with: .color(Theme.silver), lineWidth: 1)

            nail(ctx)
            clip(ctx)
            key(ctx)
            ruler(ctx)

            ctx.draw(Text("铁钉").font(.system(size: 19, weight: .semibold)).foregroundStyle(Theme.ink), at: CGPoint(x: 180, y: 238))
            ctx.draw(Text("回形针").font(.system(size: 19, weight: .semibold)).foregroundStyle(Theme.ink), at: CGPoint(x: 420, y: 238))
            ctx.draw(Text("铜钥匙").font(.system(size: 19, weight: .semibold)).foregroundStyle(Theme.ink), at: CGPoint(x: 180, y: 386))
            ctx.draw(Text("塑料尺").font(.system(size: 19, weight: .semibold)).foregroundStyle(Theme.ink), at: CGPoint(x: 420, y: 386))
            ctx.draw(Text("演示作答 · 非真实照片").font(.system(size: 11)).foregroundStyle(Theme.ink300), at: CGPoint(x: 572, y: 408), anchor: .trailing)
        }
        .accessibilityHidden(true)
    }

    private func nail(_ ctx: GraphicsContext) {
        var g = ctx
        g.translateBy(x: 180, y: 172)
        var body = Path(roundedRect: CGRect(x: -5, y: -34, width: 10, height: 72), cornerRadius: 3)
        g.fill(body, with: .color(Color(hex: 0x9FB2C2)))
        var head = Path()
        head.move(to: CGPoint(x: -18, y: -34)); head.addLine(to: CGPoint(x: 18, y: -34))
        head.addLine(to: CGPoint(x: 10, y: -44)); head.addLine(to: CGPoint(x: -10, y: -44))
        head.closeSubpath()
        g.fill(head, with: .color(Theme.ink200))
        body = Path()
        body.move(to: CGPoint(x: -5, y: 38)); body.addLine(to: CGPoint(x: 0, y: 52)); body.addLine(to: CGPoint(x: 5, y: 38))
        body.closeSubpath()
        g.fill(body, with: .color(Theme.ink400))
        ctx.stroke(circleStroke(center: CGPoint(x: 180, y: 174), rx: 54, ry: 56, rotate: -5), with: .color(Theme.hero.opacity(0.92)), lineWidth: 4)
        ctx.stroke(circleStroke(center: CGPoint(x: 183, y: 176), rx: 50, ry: 53, rotate: 4), with: .color(Theme.hero.opacity(0.5)), lineWidth: 4)
    }

    private func clip(_ ctx: GraphicsContext) {
        var g = ctx
        g.translateBy(x: 420, y: 172)
        var path = Path()
        path.move(to: CGPoint(x: -18, y: 30))
        path.addLine(to: CGPoint(x: -18, y: -22))
        path.addArc(center: CGPoint(x: -6, y: -22), radius: 12, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: 6, y: 28))
        path.addArc(center: CGPoint(x: -10, y: 28), radius: 16, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: -26, y: -14))
        g.stroke(path, with: .color(Color(hex: 0x9FB2C2)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    }

    private func key(_ ctx: GraphicsContext) {
        var g = ctx
        g.translateBy(x: 180, y: 318)
        g.stroke(Path(ellipseIn: CGRect(x: -40, y: -30, width: 44, height: 44)), with: .color(Color(hex: 0xB87333)), lineWidth: 9)
        var shaft = Path()
        shaft.move(to: CGPoint(x: 0, y: -8)); shaft.addLine(to: CGPoint(x: 44, y: -8))
        shaft.move(to: CGPoint(x: 30, y: -8)); shaft.addLine(to: CGPoint(x: 30, y: 8))
        shaft.move(to: CGPoint(x: 40, y: -8)); shaft.addLine(to: CGPoint(x: 40, y: 4))
        g.stroke(shaft, with: .color(Color(hex: 0xB87333)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        ctx.stroke(circleStroke(center: CGPoint(x: 180, y: 320), rx: 62, ry: 52, rotate: -7), with: .color(Theme.hero.opacity(0.92)), lineWidth: 4)
        ctx.stroke(circleStroke(center: CGPoint(x: 183, y: 322), rx: 57, ry: 49, rotate: 3), with: .color(Theme.hero.opacity(0.5)), lineWidth: 4)
    }

    private func ruler(_ ctx: GraphicsContext) {
        var g = ctx
        g.translateBy(x: 420, y: 318)
        let rect = Path(roundedRect: CGRect(x: -74, y: -24, width: 148, height: 48), cornerRadius: 6)
        g.fill(rect, with: .color(Color(hex: 0xBFE0EA).opacity(0.8)))
        g.stroke(rect, with: .color(Color(hex: 0x7FB6C7)), lineWidth: 1)
        var ticks = Path()
        for i in 0..<8 {
            let x = -58 + CGFloat(i) * 16
            ticks.move(to: CGPoint(x: x, y: -24))
            ticks.addLine(to: CGPoint(x: x, y: i % 2 == 0 ? -12 : -16))
        }
        g.stroke(ticks, with: .color(Color(hex: 0x4D8497)), lineWidth: 2)
    }

    private func circleStroke(center: CGPoint, rx: CGFloat, ry: CGFloat, rotate: Double) -> Path {
        var transform = CGAffineTransform(translationX: center.x, y: center.y)
        transform = transform.rotated(by: rotate * .pi / 180)
        return Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
            .applying(transform)
    }
}
