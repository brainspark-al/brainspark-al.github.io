import SwiftUI
import AVFoundation

// UI dhe ndjesia (Juri): Bosko si maskotë, faqet bosh të animuara dhe tingujt e ujit.

// MARK: - 8. Bosko si maskotë

enum BoskoMood: Equatable {
    case idle, thinking, happy, listening
}

/// Bosko: një pikë uji prej xhami me sy dhe gojë. Reagon: mendohet, gëzohet, dëgjon. Mbyll sytë herë pas here.
struct BoskoMascot: View {
    var mood: BoskoMood = .idle
    var size: CGFloat = 40
    var animated = true
    @State private var blink = false
    @State private var bob = false
    @State private var spin = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            body3D
            face.frame(width: size * 0.62, height: size * 0.5).offset(y: size * 0.05)
            if mood == .thinking {
                Image(systemName: "sparkle").font(.system(size: size * 0.3, weight: .bold)).foregroundStyle(.yellow)
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .offset(x: size * 0.42, y: -size * 0.42)
            }
        }
        .frame(width: size, height: size)
        .offset(y: bob ? -size * 0.04 : size * 0.04)
        .scaleEffect(mood == .happy && bob ? 1.06 : 1)
        .animation(.spring(response: 0.35, dampingFraction: 0.55), value: mood)
        .accessibilityHidden(true)
        .onAppear(perform: start)
        .task(id: animated) { await blinkLoop() }
    }

    /// Trupi: pikë uji me gradient, shkëlqim lart dhe buzë drite.
    private var body3D: some View {
        ZStack {
            Circle().fill(bodyGradient)
            shine
            Circle().strokeBorder(rimGradient, lineWidth: max(1, size * 0.03))
        }
        .shadow(color: Color.lagoon.opacity(0.35), radius: size * 0.12, y: size * 0.06)
    }
    private var bodyGradient: LinearGradient {
        let colors: [Color] = [Color.lagoon, Color.cyan.opacity(0.85), Color.pink.opacity(0.8)]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    private var rimGradient: LinearGradient {
        let colors: [Color] = [Color.white.opacity(0.9), Color.white.opacity(0.1)]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    private var shine: some View {
        let w: CGFloat = size * 0.55
        let h: CGFloat = size * 0.28
        let fade: [Color] = [Color.white.opacity(0.75), Color.white.opacity(0)]
        return Ellipse().fill(LinearGradient(colors: fade, startPoint: .top, endPoint: .bottom))
            .frame(width: w, height: h)
            .offset(x: -size * 0.1, y: -size * 0.27)
    }

    private var face: some View {
        let pupil: CGSize = {
            switch mood {
            case .thinking: return CGSize(width: size * 0.04, height: -size * 0.05)
            case .listening: return CGSize(width: 0, height: size * 0.04)
            default: return .zero
            }
        }()
        return VStack(spacing: size * 0.06) {
            HStack(spacing: size * 0.16) { eye(pupil: pupil); eye(pupil: pupil) }
            mouth.frame(width: size * 0.3, height: size * 0.14)
        }
    }

    @ViewBuilder private func eye(pupil: CGSize) -> some View {
        if mood == .happy {
            // Sy të qeshur «^».
            Path { path in
                path.move(to: CGPoint(x: 0, y: size * 0.09))
                path.addQuadCurve(to: CGPoint(x: size * 0.15, y: size * 0.09), control: CGPoint(x: size * 0.075, y: -size * 0.02))
            }
            .stroke(.white, style: StrokeStyle(lineWidth: max(1.5, size * 0.05), lineCap: .round))
            .frame(width: size * 0.15, height: size * 0.12)
        } else {
            ZStack {
                Ellipse().fill(.white)
                Circle().fill(Color(red: 0.08, green: 0.1, blue: 0.22))
                    .frame(width: size * 0.08, height: size * 0.08)
                    .offset(pupil)
            }
            .frame(width: size * 0.15, height: size * 0.18)
            .scaleEffect(y: blink ? 0.1 : 1)
        }
    }

    @ViewBuilder private var mouth: some View {
        switch mood {
        case .happy:
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addQuadCurve(to: CGPoint(x: size * 0.3, y: 0), control: CGPoint(x: size * 0.15, y: size * 0.3))
                path.closeSubpath()
            }.fill(Color(red: 0.25, green: 0.05, blue: 0.2))
        case .thinking:
            Circle().fill(Color(red: 0.25, green: 0.05, blue: 0.2)).frame(width: size * 0.08, height: size * 0.08).offset(x: size * 0.06)
        default:
            Path { path in
                path.move(to: CGPoint(x: size * 0.04, y: size * 0.02))
                path.addQuadCurve(to: CGPoint(x: size * 0.26, y: size * 0.02), control: CGPoint(x: size * 0.15, y: size * 0.13))
            }.stroke(Color(red: 0.25, green: 0.05, blue: 0.2), style: StrokeStyle(lineWidth: max(1.2, size * 0.04), lineCap: .round))
        }
    }

    private func start() {
        guard animated, !reduceMotion else { return }
        withAnimation(.easeInOut(duration: mood == .happy ? 0.35 : 1.6).repeatForever(autoreverses: true)) { bob = true }
        withAnimation(.linear(duration: 2.4).repeatForever(autoreverses: false)) { spin = true }
    }

    private func blinkLoop() async {
        guard animated else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64.random(in: 2_500_000_000...5_000_000_000))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.08)) { blink = true }
            try? await Task.sleep(nanoseconds: 140_000_000)
            withAnimation(.easeInOut(duration: 0.1)) { blink = false }
        }
    }
}

// MARK: - 9. Faqet bosh të animuara

/// Kur s'ka ende asgjë: ikonë që noton mbi ujë, me rrathë valësh që hapen.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    var detail: String = ""
    var color: Color = .lagoon
    @State private var float = false
    @State private var ripple = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Ellipse().strokeBorder(color.opacity(0.35), lineWidth: 1.5)
                        .frame(width: 70, height: 18)
                        .scaleEffect(ripple ? 1.9 : 0.6)
                        .opacity(ripple ? 0 : 0.9)
                        .animation(reduceMotion ? nil : .easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(Double(i) * 0.8), value: ripple)
                        .offset(y: 30)
                }
                Image(systemName: symbol)
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [color, color.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: color.opacity(0.35), radius: 8, y: 4)
                    .offset(y: float ? -6 : 4)
                    .rotationEffect(.degrees(float ? 4 : -4))
            }
            .frame(height: 96)
            Text(title).font(.headline).multilineTextAlignment(.center)
            if !detail.isEmpty {
                Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(22)
        .glass(cornerRadius: 22)
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !reduceMotion else { return }
            ripple = true
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { float = true }
        }
    }
}

// MARK: - 10. Tingujt e ujit

/// Tinguj të butë uji: «pikë» kur shtyp një buton, «spërkatje» kur fiton.
/// Krijohen në kod (pa skedarë audio). Ndjekin çelësin e heshtjes së iPhone-it dhe fiken te Cilësimet → Pamja.
enum SoundFX {
    static let enabledKey = "sounds.enabled.v1"
    static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

    static func drop() { play(.drop) }
    static func plink() { play(.plink) }
    static func splash() { play(.splash) }

    private static func play(_ kind: WaterSynth.Kind) {
        guard enabled else { return }
        WaterSynth.shared.play(kind)
    }
}

final class WaterSynth {
    enum Kind: CaseIterable { case drop, plink, splash }
    static let shared = WaterSynth()

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Kind: AVAudioPCMBuffer] = [:]
    private var next = 0
    private var ready = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var lastPlay = Date.distantPast

    private func setUp() {
        guard !ready, let format else { return }
        #if os(iOS)
        // «Ambient»: nuk ndal muzikën e përdoruesit dhe hesht kur iPhone është në heshtje.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        #endif
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.mainMixerNode.outputVolume = 0.6
        for kind in Kind.allCases { buffers[kind] = Self.make(kind, format: format) }
        ready = true
    }

    func play(_ kind: Kind) {
        // Jo më shumë se një tingull çdo 40 ms (p.sh. kur prek shpejt shumë butona).
        guard Date().timeIntervalSince(lastPlay) > 0.04 else { return }
        lastPlay = Date()
        setUp()
        guard ready, let buffer = buffers[kind] else { return }
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning else { return }
        let player = players[next % players.count]
        next += 1
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    /// Sintetizimi: një «flluskë» është një ton që ngjitet shpejt dhe shuhet; spërkatja është zhurmë e butë + disa flluska.
    private static func make(_ kind: Kind, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let seconds: Double = kind == .splash ? 0.7 : 0.16
        let frames = AVAudioFrameCount(rate * seconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) { data[i] = 0 }
        switch kind {
        case .drop: addBubble(data, frames: Int(frames), rate: rate, start: 0, from: 420, to: 1250, length: 0.12, gain: 0.32)
        case .plink: addBubble(data, frames: Int(frames), rate: rate, start: 0, from: 900, to: 2100, length: 0.10, gain: 0.26)
        case .splash:
            var seed: UInt32 = 12345
            var low: Float = 0
            for i in 0..<Int(frames) {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                let noise = Float(Int32(bitPattern: seed)) / Float(Int32.max)
                low += 0.18 * (noise - low)               // filtër i thjeshtë: zhurmë më e butë
                let t = Double(i) / rate
                let envelope = Float(min(t / 0.015, 1) * exp(-t * 7))
                data[i] += low * envelope * 0.55
            }
            let bubbles: [(Double, Double, Double)] = [(0.02, 500, 1400), (0.09, 700, 1800), (0.16, 380, 1100), (0.24, 900, 2200), (0.33, 600, 1500)]
            for (start, from, to) in bubbles {
                addBubble(data, frames: Int(frames), rate: rate, start: start, from: from, to: to, length: 0.11, gain: 0.18)
            }
        }
        return buffer
    }

    private static func addBubble(_ data: UnsafeMutablePointer<Float>, frames: Int, rate: Double, start: Double,
                                  from: Double, to: Double, length: Double, gain: Double) {
        var phase = 0.0
        let first = Int(start * rate)
        let count = min(Int(length * rate), frames - first)
        guard count > 0 else { return }
        for n in 0..<count {
            let t = Double(n) / rate
            let progress = t / length
            let frequency = from + (to - from) * (1 - exp(-progress * 5))
            phase += 2 * .pi * frequency / rate
            let envelope = min(t / 0.004, 1) * exp(-progress * 5)
            data[first + n] += Float(sin(phase) * envelope * gain)
        }
    }
}
