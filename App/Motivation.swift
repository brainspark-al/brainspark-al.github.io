import SwiftUI

// Që nxënësit të kthehen çdo ditë (Juri): seria me flakë, pema e njohurive dhe kutia e shpërblimit.
// Gjithçka ruhet në këtë pajisje, për çdo llogari (si XP-të). Shpërblimet janë vetëm kozmetike, pa para.

// MARK: - 1. Seria e ditëve me flakë

/// Flaka e serisë: rritet dhe ndërron ngjyrë sa më shumë ditë radhazi (3 → 7 → 14 → 30).
struct StreakFlame: View {
    let streak: Int
    var size: CGFloat = 54
    @State private var flicker = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var colors: [Color] {
        if streak >= 30 { return [.cyan, .blue, .purple] }
        if streak >= 14 { return [.yellow, .pink, .purple] }
        if streak >= 7 { return [.yellow, .orange, .red] }
        return [.yellow, .orange]
    }
    private var grow: CGFloat { 0.55 + 0.45 * min(CGFloat(streak), 30) / 30 }

    var body: some View {
        ZStack(alignment: .bottom) {
            if streak == 0 {
                Image(systemName: "flame").font(.system(size: size * 0.55, weight: .semibold)).foregroundStyle(.secondary)
            } else {
                Image(systemName: "flame.fill")
                    .font(.system(size: size * grow, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: colors.reversed(), startPoint: .top, endPoint: .bottom))
                    .shadow(color: (colors.last ?? .orange).opacity(0.6), radius: 10 * grow)
                    .scaleEffect(x: flicker ? 0.95 : 1.04, y: flicker ? 1.07 : 0.96, anchor: .bottom)
                Image(systemName: "flame.fill")
                    .font(.system(size: size * grow * 0.42, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .scaleEffect(x: flicker ? 1.06 : 0.94, y: flicker ? 0.92 : 1.08, anchor: .bottom)
                    .offset(y: -size * 0.04)
            }
        }
        .frame(width: size, height: size, alignment: .bottom)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion, streak > 0 else { return }
            withAnimation(.easeInOut(duration: 0.38).repeatForever(autoreverses: true)) { flicker = true }
        }
    }
}

/// Kur seria humbet: flaka zvogëlohet dhe del tym që ngjitet.
private struct ExtinguishedFlame: View {
    var size: CGFloat = 54
    @State private var go = false
    var body: some View {
        ZStack(alignment: .bottom) {
            Image(systemName: "flame.fill").font(.system(size: size * 0.8, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [.orange, .yellow], startPoint: .top, endPoint: .bottom))
                .scaleEffect(go ? 0.05 : 1, anchor: .bottom)
                .opacity(go ? 0 : 1)
            ForEach(0..<3, id: \.self) { i in
                Circle().fill(Color.gray.opacity(0.45))
                    .frame(width: size * 0.22, height: size * 0.22)
                    .offset(x: CGFloat(i - 1) * size * 0.14, y: go ? -size * (0.7 + 0.15 * CGFloat(i)) : 0)
                    .scaleEffect(go ? 1.8 : 0.3)
                    .opacity(go ? 0 : 0.9)
                    .animation(.easeOut(duration: 1.4).delay(0.35 + 0.12 * Double(i)), value: go)
            }
        }
        .frame(width: size, height: size, alignment: .bottom)
        .onAppear { withAnimation(.easeIn(duration: 0.6)) { go = true } }
        .accessibilityHidden(true)
    }
}

/// Karta e serisë në Krye: flaka, 7 ditët e fundit dhe sa mungon për flakën tjetër.
struct StreakCard: View {
    @AppStorage(DailyChallenge.storageKey) private var log = ""
    @AppStorage("streak.lastSeen.v1") private var lastSeen = 0
    @State private var extinguished = false

    private static let milestones = [3, 7, 14, 30, 50, 100, 200, 365]

    var body: some View {
        let streak = DailyChallenge.streak(log)
        let today = DailyChallenge.result(log, day: DailyChallenge.dayKey())
        HStack(spacing: 14) {
            Group {
                if extinguished { ExtinguishedFlame() } else { StreakFlame(streak: streak) }
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 6) {
                Text(title(streak: streak)).font(.headline)
                Text(detail(streak: streak, today: today)).font(.subheadline).foregroundStyle(.secondary)
                lastWeek
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .glass(cornerRadius: 22, tint: streak > 0 ? .orange : nil, strength: 0.10)
        .accessibilityElement(children: .combine)
        .onAppear { check(streak) }
        .onChange(of: streak) { check($0) }
    }

    private func title(streak: Int) -> String {
        if extinguished { return "Flaka u shua 💨" }
        return streak == 0 ? "Ndize flakën" : "\(streak) ditë radhazi"
    }
    private func detail(streak: Int, today: Bool?) -> String {
        if streak == 0 { return "Zgjidh saktë sfidën e ditës dhe flaka ndizet." }
        if today == nil { return "Zgjidhe sfidën sot, që flaka të mos shuhet!" }
        guard let next = Self.milestones.first(where: { $0 > streak }) else { return "Flakë legjendare! 🏆" }
        return "Edhe \(next - streak) ditë për flakën e \(next) ditëve."
    }

    /// 7 ditët e fundit: flakë e vogël për çdo ditë me sfidën e zgjidhur saktë.
    private var lastWeek: some View {
        let calendar = DailyChallenge.calendar
        return HStack(spacing: 5) {
            ForEach((0..<7).reversed(), id: \.self) { back in
                let date = calendar.date(byAdding: .day, value: -back, to: Date()) ?? Date()
                let done = DailyChallenge.result(log, day: DailyChallenge.dayKey(date)) == true
                Image(systemName: done ? "flame.fill" : "circle")
                    .font(.system(size: done ? 13 : 8, weight: .bold))
                    .foregroundStyle(done ? AnyShapeStyle(LinearGradient(colors: [.red, .orange, .yellow], startPoint: .bottom, endPoint: .top))
                                          : AnyShapeStyle(Color.secondary.opacity(0.5)))
                    .frame(width: 16, height: 16)
            }
        }
    }

    private func check(_ streak: Int) {
        if lastSeen >= 2 && streak == 0 {
            extinguished = true
            Haptics.error()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { withAnimation { extinguished = false } }
        }
        lastSeen = streak
    }
}

// MARK: - 4. Pema e njohurive

/// Sa ka mësuar nxënësi në çdo lëndë (vetëm mësimet e nivelit të tij).
struct KnowledgeGrowth {
    struct Branch: Identifiable {
        let subject: Subject
        let total: Int
        let read: Int
        let passed: Int
        var id: Subject { subject }
        var progress: Double { total == 0 ? 0 : Double(read) / Double(total) }
    }
    let branches: [Branch]
    var leaves: Int { branches.reduce(0) { $0 + $1.read } }
    var flowers: Int { branches.reduce(0) { $0 + $1.passed } }

    init(readIDs: String, passedIDs: String, level: Int?) {
        let read = Set(readIDs.split(separator: "|").map(String.init))
        let passed = Set(passedIDs.split(separator: "|").map(String.init))
        let pool = StudyLesson.all.filter { level == nil || $0.level == level }
        branches = [Subject.math, .physics, .chemistry, .biology].map { subject in
            let lessons = pool.filter { $0.schoolSubject == subject }
            return Branch(subject: subject, total: lessons.count,
                          read: lessons.filter { read.contains($0.id) }.count,
                          passed: lessons.filter { passed.contains($0.id) }.count)
        }
    }
}

/// Pema: një degë për çdo lëndë. Gjethet = mësime të lexuara, lulet = kontrolle të kaluara. Lëkundet lehtë nga era.
struct KnowledgeTree: View {
    let growth: KnowledgeGrowth
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let paused = reduceMotion || scenePhase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 36_000)
            Canvas { context, size in draw(&context, size: size, t: paused ? 0 : t) }
        }
        .accessibilityElement()
        .accessibilityLabel("Pema e njohurive: \(growth.leaves) gjethe dhe \(growth.flowers) lule")
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, t: Double) {
        let bark = scheme == .dark ? Color(red: 0.55, green: 0.40, blue: 0.28) : Color(red: 0.42, green: 0.28, blue: 0.17)
        let ground = CGPoint(x: size.width / 2, y: size.height - 8)
        let top = CGPoint(x: size.width / 2 + sin(t * 0.6) * 2, y: size.height * 0.52)
        // Toka dhe trungu.
        context.fill(Path(ellipseIn: CGRect(x: size.width / 2 - 70, y: size.height - 16, width: 140, height: 14)),
                     with: .color(Color.green.opacity(0.25)))
        var trunk = Path()
        trunk.move(to: ground)
        trunk.addQuadCurve(to: top, control: CGPoint(x: size.width / 2 - 8, y: size.height * 0.75))
        context.stroke(trunk, with: .color(bark), style: StrokeStyle(lineWidth: 14, lineCap: .round))

        let angles: [Double] = [-62, -24, 24, 62]
        for (i, branch) in growth.branches.enumerated() {
            drawBranch(&context, branch: branch, from: top, angle: angles[i % 4], size: size, t: t, index: i, bark: bark)
        }
    }

    private func drawBranch(_ context: inout GraphicsContext, branch: KnowledgeGrowth.Branch, from start: CGPoint,
                            angle: Double, size: CGSize, t: Double, index: Int, bark: Color) {
        let sway = sin(t * 0.8 + Double(index) * 1.3) * 2.5
        let radians = (angle + sway - 90) * .pi / 180
        let length = min(size.width, size.height) * (0.28 + 0.22 * branch.progress)
        let end = CGPoint(x: start.x + cos(radians) * length, y: start.y + sin(radians) * length)
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        context.stroke(path, with: .color(bark), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        // Dy degë të vogla.
        var twigs: [(CGPoint, CGPoint)] = [(start, end)]
        for side in [-1.0, 1.0] {
            let base = point(start, end, 0.55)
            let twigAngle = radians + side * 0.6
            let twigEnd = CGPoint(x: base.x + cos(twigAngle) * length * 0.42, y: base.y + sin(twigAngle) * length * 0.42)
            var twig = Path()
            twig.move(to: base)
            twig.addLine(to: twigEnd)
            context.stroke(twig, with: .color(bark), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            twigs.append((base, twigEnd))
        }
        // Gjethet (mësime të lexuara) dhe lulet (kontrolle të kaluara).
        let leaves = min(branch.read, 30)
        for n in 0..<leaves {
            let segment = twigs[n % twigs.count]
            let along = 0.3 + 0.7 * Double((n * 37) % 23) / 23
            let p = point(segment.0, segment.1, along)
            let flutter = sin(t * 2.2 + Double(n)) * 0.25
            drawLeaf(&context, at: p, angle: radians + (n % 2 == 0 ? 0.9 : -0.9) + flutter, color: branch.subject.color)
        }
        for n in 0..<min(branch.passed, 12) {
            let segment = twigs[(n + 1) % twigs.count]
            let p = point(segment.0, segment.1, 0.45 + 0.55 * Double((n * 29) % 17) / 17)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)), with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)), with: .color(.yellow))
        }
        // Burbuqe në fund të degës kur s'ka ende gjethe.
        if leaves == 0 {
            context.fill(Path(ellipseIn: CGRect(x: end.x - 4, y: end.y - 4, width: 8, height: 8)),
                         with: .color(branch.subject.color.opacity(0.6)))
        }
    }

    private func drawLeaf(_ context: inout GraphicsContext, at p: CGPoint, angle: Double, color: Color) {
        var layer = context
        layer.translateBy(x: p.x, y: p.y)
        layer.rotate(by: .radians(angle))
        let leaf = Path(ellipseIn: CGRect(x: 0, y: -4, width: 15, height: 8))
        layer.fill(leaf, with: .linearGradient(Gradient(colors: [color, color.opacity(0.6)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 15, y: 0)))
    }

    private func point(_ a: CGPoint, _ b: CGPoint, _ f: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
    }
}

struct KnowledgeTreeCard: View {
    @AppStorage("studyReadIDs.v1") private var readIDs = ""
    @AppStorage("studyPassedIDs.v1") private var passedIDs = ""
    @Environment(\.learnerLevel) private var learnerLevel
    var body: some View {
        let growth = KnowledgeGrowth(readIDs: readIDs, passedIDs: passedIDs, level: learnerLevel?.rawValue)
        NavigationLink { KnowledgeTreePage() } label: {
            HStack(spacing: 12) {
                KnowledgeTree(growth: growth).frame(width: 120, height: 110)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Pema ime e njohurive").font(.headline)
                    Text("🍃 \(growth.leaves) gjethe · 🌼 \(growth.flowers) lule").font(.subheadline).foregroundStyle(.secondary)
                    Text("Çdo mësim i lexuar rrit një gjethe.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            .padding(12)
            .glass(cornerRadius: 22, tint: .green, strength: 0.08)
            .contentShape(Rectangle())
        }
        .buttonStyle(.springy)
    }
}

struct KnowledgeTreePage: View {
    @AppStorage("studyReadIDs.v1") private var readIDs = ""
    @AppStorage("studyPassedIDs.v1") private var passedIDs = ""
    @Environment(\.learnerLevel) private var learnerLevel
    var body: some View {
        let growth = KnowledgeGrowth(readIDs: readIDs, passedIDs: passedIDs, level: learnerLevel?.rawValue)
        Page {
            Text("Pema ime").font(.system(.largeTitle, design: .rounded).weight(.black))
            Text("Çdo lëndë është një degë. Gjethet janë mësimet që ke lexuar, lulet janë kontrollet që ke kaluar.")
                .foregroundStyle(.secondary)
            KnowledgeTree(growth: growth).frame(height: 360).glass(cornerRadius: 28, tint: .green, strength: 0.06)
            ForEach(growth.branches) { branch in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: branch.subject.icon).foregroundStyle(branch.subject.color)
                        Text(branch.subject.rawValue).font(.headline)
                        Spacer()
                        Text("🍃 \(branch.read)/\(branch.total) · 🌼 \(branch.passed)").font(.subheadline.monospacedDigit())
                    }
                    ProgressView(value: branch.progress).tint(branch.subject.color)
                }
                .padding(14)
                .glass(cornerRadius: 18, tint: branch.subject.color, strength: 0.08)
            }
        }
    }
}

// MARK: - 5. Kutia e shpërblimit

/// Një shpërblim kozmetik: personazh i ri për avatarin ose ngjyrë e re.
enum RewardItem: Hashable {
    case emoji(String)
    case color(Int)

    var key: String {
        switch self {
        case .emoji(let emoji): return "e:" + emoji
        case .color(let index): return "c:\(index)"
        }
    }
    init?(key: Substring) {
        if key.hasPrefix("e:") { self = .emoji(String(key.dropFirst(2))) }
        else if key.hasPrefix("c:"), let index = Int(key.dropFirst(2)) { self = .color(index) }
        else { return nil }
    }
    var title: String {
        switch self {
        case .emoji: return "Personazh i ri për avatarin"
        case .color: return "Ngjyrë e re për avatarin"
        }
    }

    /// Radha e shpërblimeve (një për çdo nivel). Ngjyrat 8–11 janë në `AvatarStore.colors`.
    static let pool: [RewardItem] = [
        .emoji("🐉"), .color(8), .emoji("🦖"), .emoji("🪐"), .color(9), .emoji("👾"), .emoji("🦋"), .color(10),
        .emoji("🐳"), .emoji("🧠"), .emoji("🌈"), .color(11), .emoji("🛸"), .emoji("🦩"), .emoji("💎"), .emoji("🐲"),
    ]
}

/// Shpërblimet e hapura dhe niveli i kutisë së fundit të hapur (për çdo llogari).
struct RewardStore: DynamicProperty {
    @AppStorage("rewards.unlocked.v1") var unlocked = ""
    @AppStorage("rewards.boxLevel.v1") var boxLevel = 0

    var items: [RewardItem] { unlocked.split(separator: "|").compactMap(RewardItem.init(key:)) }
    var emojis: [String] { items.compactMap { item -> String? in if case .emoji(let e) = item { return e }; return nil } }
    var colorIndices: [Int] { items.compactMap { item -> Int? in if case .color(let i) = item { return i }; return nil } }
    /// Ngjyrat që shfaqen te zgjedhja e avatarit: 8 bazë + ato të fituara.
    var pickerColors: [Int] { Array(0..<AvatarStore.baseColorCount) + colorIndices.filter { $0 < AvatarStore.colors.count } }

    func pending(level: Int) -> Int { max(0, level - max(boxLevel, 1)) }

    /// Shpërblimi i radhës që s'e ka ende (nil kur i ka të gjitha).
    var next: RewardItem? {
        let have = Set(items)
        return RewardItem.pool.first { !have.contains($0) }
    }
    func unlock(_ item: RewardItem) {
        let have = items.map(\.key)
        guard !have.contains(item.key) else { return }
        unlocked = (have + [item.key]).joined(separator: "|")
    }
}

/// Karta në Krye kur ka kuti për të hapur.
struct RewardBoxCard: View {
    private var stats = PlayerStats()
    private var rewards = RewardStore()
    @State private var opening = false
    @State private var wiggle = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    init() {}

    var body: some View {
        let level = stats.level.number
        let pending = rewards.pending(level: level)
        Group {
            if pending > 0 {
                Button { Haptics.tap(); opening = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "gift.fill").font(.system(size: 34))
                            .foregroundStyle(LinearGradient(colors: [.pink, .purple], startPoint: .top, endPoint: .bottom))
                            .rotationEffect(.degrees(wiggle ? 8 : -8))
                            .frame(width: 54, height: 54)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(pending == 1 ? "Ke një kuti shpërblimi!" : "Ke \(pending) kuti shpërblimi!").font(.headline)
                            Text("E fitove duke u ngjitur nivel. Hape!").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(15)
                    .glass(cornerRadius: 22, tint: .pink, strength: 0.12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.springy)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 0.18).repeatCount(6, autoreverses: true).delay(0.6)) { wiggle = true }
                }
            }
        }
        .onAppear {
            // Herën e parë: një kuti mirëseardhjeje, jo një për çdo nivel të vjetër.
            if rewards.boxLevel == 0 { rewards.boxLevel = max(1, level - 1) }
        }
        .sheet(isPresented: $opening) { RewardOpenView(level: level).macSheetFrame(minWidth: 420, minHeight: 520) }
    }
}

/// Hapja e kutisë: lëkundet, kapaku fluturon dhe del shpërblimi me konfeti.
struct RewardOpenView: View {
    let level: Int
    private var rewards = RewardStore()
    private var avatar = AvatarStore()
    @Environment(\.dismiss) private var dismiss
    @State private var phase = 0          // 0 e mbyllur, 1 po lëkundet, 2 e hapur
    @State private var shake = false
    @State private var prize: RewardItem?
    init(level: Int) { self.level = level }

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                if phase < 2 {
                    Image(systemName: "gift.fill").font(.system(size: 120))
                        .foregroundStyle(LinearGradient(colors: [.pink, .purple], startPoint: .top, endPoint: .bottom))
                        .rotationEffect(.degrees(shake ? 10 : -10))
                        .scaleEffect(phase == 1 ? 1.1 : 1)
                        .transition(.scale(scale: 1.6).combined(with: .opacity))
                } else {
                    prizeView.transition(.scale(scale: 0.2).combined(with: .opacity))
                }
            }
            .frame(height: 170)
            Text(phase < 2 ? "Kutia e nivelit" : (prize?.title ?? "I ke të gjitha shpërblimet! 🏆"))
                .font(.system(.title2, design: .rounded).weight(.black)).multilineTextAlignment(.center)
            if phase == 0 {
                Button("Hape") { open() }.buttonStyle(.liquidProminent)
            } else if phase == 2 {
                if let prize {
                    Button("Vendose te avatari") { equip(prize); dismiss() }.buttonStyle(.liquidProminent)
                }
                Button(rewards.pending(level: level) > 0 ? "Kutia tjetër" : "Mbylle") {
                    if rewards.pending(level: level) > 0 { withAnimation(.spring()) { phase = 0; prize = nil } } else { dismiss() }
                }.buttonStyle(.liquid)
            }
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PageBackground().ignoresSafeArea() }
        .confetti(phase == 2)
        .animation(.spring(response: 0.5, dampingFraction: 0.65), value: phase)
    }

    @ViewBuilder private var prizeView: some View {
        switch prize {
        case .emoji(let emoji): AvatarBadge(emoji: emoji, color: avatar.color, size: 150)
        case .color(let index): AvatarBadge(emoji: avatar.emoji, color: AvatarStore.colors[min(index, AvatarStore.colors.count - 1)], size: 150)
        case nil: Text("🏆").font(.system(size: 110))
        }
    }

    private func open() {
        phase = 1
        withAnimation(.easeInOut(duration: 0.09).repeatCount(8, autoreverses: true)) { shake.toggle() }
        Haptics.tap()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { Haptics.tap() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { Haptics.tap() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            let item = rewards.next
            if let item { rewards.unlock(item) }
            rewards.boxLevel = max(rewards.boxLevel, 1) + 1
            prize = item
            shake = false
            phase = 2
            Haptics.celebrate()
        }
    }

    private func equip(_ item: RewardItem) {
        switch item {
        case .emoji(let emoji): avatar.emoji = emoji
        case .color(let index): avatar.colorIndex = index
        }
    }
}

/// Seksioni i Krye-s për nxënësit: seria, kutia dhe pema.
struct MotivationSection: View {
    var body: some View {
        VStack(spacing: 12) {
            StreakCard()
            MissionsCard()
            FlashcardsCard()
            RewardBoxCard()
            KnowledgeTreeCard()
        }
    }
}
