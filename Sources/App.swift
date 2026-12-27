import SwiftUI
import UIKit

@main
struct JumpRopeApp: App {
    var body: some Scene { WindowGroup { GameView() } }
}

struct GameView: View {
    enum Mode { case ready, playing, over }

    @State private var mode = Mode.ready
    @State private var phase = Double.pi      // 0 = rope at your feet, pi = overhead
    @State private var height = 0.0
    @State private var velocity = 0.0
    @State private var score = 0
    @State private var last = Date()
    @State private var touching = false
    @State private var overAt = Date()
    @AppStorage("best") private var best = 0

    private let clock = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    // Seconds per rope turn: gets faster with each jump
    private var period: Double { max(0.65, 1.4 - Double(score) * 0.025) }

    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }
            .background(LinearGradient(colors: [.cyan, .white], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .top) { hud }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if !touching { touching = true; tap() } }
                .onEnded { _ in touching = false })
            .onReceive(clock) { step($0) }
    }

    private var hud: some View {
        VStack(spacing: 8) {
            Text("\(score)").font(.system(size: 80, weight: .black, design: .rounded))
            Text("Best: \(best)").font(.headline)
            if mode == .ready { Text("Tap to start, then tap to jump").font(.title3) }
            if mode == .over { Text("Tripped! Tap to try again").font(.title2.bold()) }
        }
        .foregroundColor(.black)
        .padding(.top, 90)
    }

    private func tap() {
        switch mode {
        case .ready:
            mode = .playing
            last = Date()
        case .playing:
            if height == 0 { velocity = 620 }
        case .over:
            guard Date().timeIntervalSince(overAt) > 0.6 else { return }
            score = 0; phase = .pi; height = 0; velocity = 0
            mode = .ready
        }
    }

    private func step(_ now: Date) {
        let dt = min(now.timeIntervalSince(last), 1.0 / 30)
        last = now
        guard mode == .playing else { return }

        if height > 0 || velocity > 0 {
            velocity -= 2200 * dt
            height = max(0, height + velocity * dt)
            if height == 0 { velocity = 0 }
        }

        phase += 2 * .pi / period * dt
        if phase >= 2 * .pi {                 // rope passes your feet
            phase -= 2 * .pi
            if height > 22 {
                score += 1
                best = max(best, score)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } else {
                mode = .over
                overAt = now
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let ground = size.height * 0.75
        let mid = size.width / 2
        let handY = ground - 90
        let left = CGPoint(x: 55, y: handY)
        let right = CGPoint(x: size.width - 55, y: handY)

        ctx.fill(Path(CGRect(x: 0, y: ground, width: size.width, height: size.height - ground)),
                 with: .color(.green))

        var rope = Path()
        rope.move(to: left)
        rope.addQuadCurve(to: right, control: CGPoint(x: mid, y: handY + 180 * cos(phase)))
        let inFront = sin(phase) <= 0         // coming down = in front of the jumper
        let style = StrokeStyle(lineWidth: 6, lineCap: .round)

        if !inFront { ctx.stroke(rope, with: .color(.red), style: style) }
        person(ctx, x: left.x - 20, feet: ground, color: .blue, hand: left)
        person(ctx, x: right.x + 20, feet: ground, color: .purple, hand: right)
        person(ctx, x: mid, feet: ground - height, color: .orange, hand: nil)
        if inFront { ctx.stroke(rope, with: .color(.red), style: style) }
    }

    private func person(_ ctx: GraphicsContext, x: CGFloat, feet: CGFloat,
                        color: Color, hand: CGPoint?) {
        var limbs = Path()
        let hip = CGPoint(x: x, y: feet - 45)
        let shoulder = CGPoint(x: x, y: feet - 90)
        for side in [-1.0, 1.0] {
            limbs.move(to: hip)
            limbs.addLine(to: CGPoint(x: x + 14 * side, y: feet))
            if hand == nil {
                limbs.move(to: shoulder)
                limbs.addLine(to: CGPoint(x: x + 28 * side, y: feet - 65))
            }
        }
        if let hand = hand { limbs.move(to: shoulder); limbs.addLine(to: hand) }
        limbs.move(to: hip)
        limbs.addLine(to: shoulder)
        ctx.stroke(limbs, with: .color(color), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        ctx.fill(Path(ellipseIn: CGRect(x: x - 18, y: feet - 130, width: 36, height: 36)),
                 with: .color(color))
    }
}
