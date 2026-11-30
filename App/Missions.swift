import SwiftUI

// Misionet javore (Juri): 3 misione të reja çdo të hënë (ora e Tiranës). Progresi = sa është rritur
// një numërues që nga fillimi i javës (p.sh. mësime të lexuara), kështu s'duhen lidhje në çdo faqe.
// Çdo mision i mbyllur jep +60 XP; të tria bashkë +100 XP shtesë. Gjithçka ruhet në pajisje, për çdo llogari.

enum MissionMetric: String, CaseIterable {
    case lessons, checks, labs, mastered, answers, daily, cards, days

    func value(_ stats: PlayerStats, cards: Int) -> Int {
        switch self {
        case .lessons: return stats.lessonsRead
        case .checks: return stats.checksPassed
        case .labs: return stats.labsDone
        case .mastered: return stats.exercisesMastered
        case .answers: return stats.answers
        case .daily: return DailyChallenge.correctCount(stats.daily)
        case .cards: return cards
        case .days: return stats.activeDays
        }
    }
}

struct Mission: Identifiable, Equatable {
    let id: String
    let metric: MissionMetric
    let goal: Int
    let icon: String
    let color: Color
    let title: String

    static let pool: [Mission] = [
        Mission(id: "read3", metric: .lessons, goal: 3, icon: "book.fill", color: .blue, title: "Lexo 3 mësime të reja"),
        Mission(id: "read5", metric: .lessons, goal: 5, icon: "books.vertical.fill", color: .indigo, title: "Lexo 5 mësime të reja"),
        Mission(id: "check2", metric: .checks, goal: 2, icon: "checkmark.seal.fill", color: .green, title: "Kalo 2 kontrolle mësimesh"),
        Mission(id: "lab1", metric: .labs, goal: 1, icon: "flask.fill", color: .purple, title: "Mbaro 1 mision laboratori"),
        Mission(id: "master5", metric: .mastered, goal: 5, icon: "target", color: .orange, title: "Zotëro 5 ushtrime"),
        Mission(id: "answer30", metric: .answers, goal: 30, icon: "pencil.and.list.clipboard", color: .teal, title: "Jep 30 përgjigje"),
        Mission(id: "daily3", metric: .daily, goal: 3, icon: "sun.max.fill", color: .yellow, title: "Zgjidh saktë sfidën e ditës 3 herë"),
        Mission(id: "cards20", metric: .cards, goal: 20, icon: "rectangle.on.rectangle.angled", color: .pink, title: "Përsërit 20 fletë"),
        Mission(id: "days4", metric: .days, goal: 4, icon: "calendar", color: .cyan, title: "Ji aktiv 4 ditë këtë javë"),
    ]

    /// 3 misione për javën, gjithmonë nga lloje të ndryshme, njësoj për të gjithë nxënësit.
    static func forWeek(_ week: Int) -> [Mission] {
        var picked: [Mission] = []
        var index = (week &* 7) % pool.count
        while picked.count < 3 {
            let candidate = pool[index % pool.count]
            if !picked.contains(where: { $0.metric == candidate.metric }) { picked.append(candidate) }
            index += 4
        }
        return picked
    }
}

enum MissionWeek {
    /// Java sipas orës së Tiranës, që fillon të hënën.
    static func current(_ date: Date = Date()) -> (key: String, number: Int, daysLeft: Int) {
        var calendar = DailyChallenge.calendar
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear, .weekday], from: date)
        let year = parts.yearForWeekOfYear ?? 2026, week = parts.weekOfYear ?? 1
        let weekday = parts.weekday ?? 2            // 1 = e diel, 2 = e hënë
        let daysLeft = weekday == 1 ? 1 : 9 - weekday
        return (String(format: "%04d-W%02d", year, week), year * 53 + week, daysLeft)
    }
}

/// Gjendja e misioneve: pikënisja e javës, misionet e marra dhe XP-të shtesë.
struct MissionStore: DynamicProperty {
    @AppStorage("missions.week.v1") var baseline = ""       // "2026-W48|lessons:12,checks:3,..."
    @AppStorage("missions.claimed.v1") var claimed = ""     // "2026-W48|read3,lab1"
    @AppStorage("missions.bonusXP.v1") var bonusXP = 0
    @AppStorage("missions.weeksDone.v1") var weeksDone = 0
    @AppStorage(Flashcards.reviewsKey) var cardReviews = 0

    func start(_ stats: PlayerStats) {
        let week = MissionWeek.current().key
        guard !baseline.hasPrefix(week + "|") else { return }
        let values = MissionMetric.allCases.map { "\($0.rawValue):\($0.value(stats, cards: cardReviews))" }
        baseline = week + "|" + values.joined(separator: ",")
    }

    func progress(_ mission: Mission, _ stats: PlayerStats) -> Int {
        let parts = baseline.split(separator: "|")
        guard parts.count == 2, parts[0] == MissionWeek.current().key else { return 0 }
        var start = 0
        for pair in parts[1].split(separator: ",") {
            let kv = pair.split(separator: ":")
            if kv.count == 2, kv[0] == mission.metric.rawValue { start = Int(kv[1]) ?? 0 }
        }
        return max(0, min(mission.goal, mission.metric.value(stats, cards: cardReviews) - start))
    }

    var claimedIDs: Set<String> {
        let parts = claimed.split(separator: "|")
        guard parts.count == 2, parts[0] == MissionWeek.current().key else { return [] }
        return Set(parts[1].split(separator: ",").map(String.init))
    }

    func claim(_ mission: Mission, all: [Mission]) {
        var ids = claimedIDs
        guard !ids.contains(mission.id) else { return }
        ids.insert(mission.id)
        claimed = MissionWeek.current().key + "|" + ids.sorted().joined(separator: ",")
        bonusXP += 60
        if all.allSatisfy({ ids.contains($0.id) }) { bonusXP += 100; weeksDone += 1 }
    }
}

struct MissionsCard: View {
    private var stats = PlayerStats()
    private var store = MissionStore()
    @State private var celebrate = false
    init() {}

    var body: some View {
        let week = MissionWeek.current()
        let missions = Mission.forWeek(week.number)
        let claimed = store.claimedIDs
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Misionet e javës", systemImage: "scope").font(.headline)
                Spacer()
                Text(week.daysLeft == 1 ? "Mbaron sot" : "Edhe \(week.daysLeft) ditë")
                    .font(.caption.bold()).foregroundStyle(.secondary)
                    .padding(.horizontal, 9).padding(.vertical, 4).glassCapsule()
            }
            ForEach(missions) { mission in
                MissionRow(mission: mission, progress: store.progress(mission, stats), claimed: claimed.contains(mission.id)) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { store.claim(mission, all: missions) }
                    Haptics.celebrate()
                    celebrate.toggle()
                }
            }
            if missions.allSatisfy({ claimed.contains($0.id) }) {
                Label("Të tria të mbyllura! +100 XP bonus 🎉", systemImage: "trophy.fill")
                    .font(.subheadline.bold()).foregroundStyle(.orange)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(15)
        .glass(cornerRadius: 22, tint: .purple, strength: 0.08)
        .confetti(celebrate)
        .onAppear { store.start(stats) }
    }
}

private struct MissionRow: View {
    let mission: Mission
    let progress: Int
    let claimed: Bool
    let claim: () -> Void

    private var done: Bool { progress >= mission.goal }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(mission.color.opacity(0.2), lineWidth: 5)
                Circle().trim(from: 0, to: CGFloat(progress) / CGFloat(max(mission.goal, 1)))
                    .stroke(mission.color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)
                Image(systemName: claimed ? "checkmark" : mission.icon).font(.system(size: 15, weight: .bold))
                    .foregroundStyle(mission.color)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(mission.title).font(.subheadline.weight(.semibold)).strikethrough(claimed, color: .secondary)
                Text("\(progress)/\(mission.goal) · +60 XP").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if done && !claimed {
                Button("Merr", action: claim).buttonStyle(.liquidProminent)
                    .transition(.scale.combined(with: .opacity))
            } else if claimed {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(.green).font(.title3)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
