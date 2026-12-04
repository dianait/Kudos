//
//  ConfettiSwiftUI.swift
//  Confetti
//
//  Trimmed from ConfettiSwiftUI (Simon Bachmann): only the configuration Kudos uses.
//

import SwiftUI

private enum ConfettiStyle {
    static let count = 30
    static let colors: [Color] = [.blue, .red, .green, .yellow, .pink, .orange]
    static let shapes: [AnyShape] = [
        AnyShape(Circle()),
        AnyShape(Rectangle()),
        AnyShape(Triangle()),
        AnyShape(SlimRectangle()),
        AnyShape(RoundedCross())
    ]
    static let size: CGFloat = 12
    static let rainHeight: CGFloat = 600
    static let openingAngle: Double = 60
    static let closingAngle: Double = 120
    static let radius: CGFloat = 300
    static let explosionDuration = Double(radius / 1300)
    static let rainDuration = Double((rainHeight + radius) / 200)
    static let totalDuration = explosionDuration + rainDuration
}

struct ConfettiCannon: View {
    @Binding var counter: Int

    @State private var bursts = 0
    @State private var finishedBursts = 0
    @State private var hasAppeared = false

    var body: some View {
        ZStack {
            ForEach(finishedBursts ..< bursts, id: \.self) { _ in
                ConfettiContainer(finishedBursts: $finishedBursts)
            }
        }
        .onAppear { hasAppeared = true }
        .onChange(of: counter) {
            if hasAppeared { bursts += 1 }
        }
    }
}

private struct ConfettiContainer: View {
    @Binding var finishedBursts: Int

    var body: some View {
        ZStack {
            ForEach(0 ..< ConfettiStyle.count, id: \.self) { _ in
                ConfettiView()
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(ConfettiStyle.totalDuration))
            guard !Task.isCancelled else { return }
            finishedBursts += 1
        }
    }
}

private struct ConfettiView: View {
    @State private var location: CGPoint = .zero
    @State private var opacity = 0.0

    var body: some View {
        ConfettiAnimationView(
            shape: ConfettiStyle.shapes.randomElement() ?? AnyShape(Circle()),
            color: ConfettiStyle.colors.randomElement() ?? .blue,
            spinDirX: [-1.0, 1.0].randomElement() ?? 1,
            spinDirZ: [-1.0, 1.0].randomElement() ?? 1
        )
        .offset(x: location.x, y: location.y)
        .opacity(opacity)
        .onAppear {
            let variation = CGFloat((0 ... 999).randomElement() ?? 0) / 2100
            let duration = 0.2 + ConfettiStyle.explosionDuration + variation
            withAnimation(.timingCurve(0.1, 0.8, 0, 1, duration: duration)) {
                opacity = 1
                let angle = CGFloat.random(in: ConfettiStyle.openingAngle ... ConfettiStyle.closingAngle) * .pi / 180
                let distance = pow(CGFloat.random(in: 0.01 ... 1), 2.0 / 7.0) * ConfettiStyle.radius
                location.x = distance * cos(angle)
                location.y = -distance * sin(angle)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(ConfettiStyle.explosionDuration * 0.1))
            guard !Task.isCancelled else { return }
            withAnimation(.timingCurve(0.12, 0, 0.39, 0, duration: ConfettiStyle.rainDuration)) {
                location.y += ConfettiStyle.rainHeight
                opacity = 0
            }
        }
    }
}

private struct ConfettiAnimationView: View {
    let shape: AnyShape
    let color: Color
    let spinDirX: CGFloat
    let spinDirZ: CGFloat

    @State private var move = false
    @State private var xSpeed: Double = .random(in: 0.501 ... 2.201)
    @State private var zSpeed: Double = .random(in: 0.501 ... 2.201)
    @State private var anchor = CGFloat.random(in: 0 ... 1).rounded()

    var body: some View {
        shape
            .fill(color)
            .frame(width: ConfettiStyle.size, height: ConfettiStyle.size)
            .rotation3DEffect(.degrees(move ? 360 : 0), axis: (x: spinDirX, y: 0, z: 0))
            .animation(.linear(duration: xSpeed).repeatCount(10, autoreverses: false), value: move)
            .rotation3DEffect(.degrees(move ? 360 : 0), axis: (x: 0, y: 0, z: spinDirZ), anchor: UnitPoint(x: anchor, y: anchor))
            .animation(.linear(duration: zSpeed).repeatForever(autoreverses: false), value: move)
            .onAppear { move = true }
    }
}
