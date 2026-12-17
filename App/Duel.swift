import SwiftUI

// Dyluftim me një shok (Juri): 5 pyetje, të njëjtat për të dy, me 20 sekonda për pyetje.
// Serveri: Supabase/migrations/20261128_1900_juri_dyluftimi.sql (api_duelCreate, api_duelAnswer, api_duelDecline, api_duelList).
// Vetëm mes shokëve të pranuar; pikët e shokut shihen vetëm pasi luan edhe ti.

struct DuelEntry: Decodable, Identifiable, Equatable {
    let id: String
    let mineFirst: Bool
    let status: String
    let level: Int
    let questionIds: [String]
    let other: PublicUser
    let myScore: Int?
    let myMs: Int?
    let theirScore: Int?
    let theirMs: Int?

    var waitingForMe: Bool { status == "waiting" && !mineFirst }
    var waitingForThem: Bool { status == "waiting" && mineFirst }
    /// 1 fitore, 0 barazim, -1 humbje (nil kur s'ka mbaruar).
    var outcome: Int? {
        guard status == "done", let mine = myScore, let theirs = theirScore else { return nil }
        if mine != theirs { return mine > theirs ? 1 : -1 }
        let a = myMs ?? 0, b = theirMs ?? 0
        return a == b ? 0 : (a < b ? 1 : -1)
    }
}

private struct DuelListReply: Decodable { let duels: [DuelEntry] }
private struct DuelCreateReply: Decodable { let ok: Bool?; let id: String? }

@MainActor
final class DuelModel: ObservableObject {
    @Published var duels: [DuelEntry] = []
    @Published var loaded = false
    @Published var message = ""

    var incoming: [DuelEntry] { duels.filter(\.waitingForMe) }

    func load() async {
        do {
            let reply: DuelListReply = try await SchoolAPI.call("duelList")
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { duels = reply.duels; loaded = true }
            message = ""
        } catch { message = error.localizedDescription; loaded = true }
    }

    func create(username: String, level: Int, questions: [Exercise], score: Int, ms: Int) async -> Bool {
        do {
            let _: DuelCreateReply = try await SchoolAPI.call("duelCreate", body: [
                "username": username, "level": level, "questionIds": questions.map(\.id), "score": score, "ms": ms])
            await load(); return true
        } catch { message = error.localizedDescription; return false }
    }

    func answer(_ duel: DuelEntry, score: Int, ms: Int) async {
        do {
            let _: OKReply = try await SchoolAPI.call("duelAnswer", body: ["id": duel.id, "score": score, "ms": ms])
            await load()
        } catch { message = error.localizedDescription }
    }

    func decline(_ duel: DuelEntry) async {
        let _: OKReply? = try? await SchoolAPI.call("duelDecline", body: ["id": duel.id])
        await load()
    }

    /// 5 pyetje me një përgjigje të vetme, të nivelit të nxënësit, të përziera.
    static func pickQuestions(level: Int) -> [Exercise] {
        Array(Exercise.all.filter { $0.kind == "select" && $0.answers.count == 1 && $0.choices.count >= 2 && $0.level == level }
            .shuffled().prefix(5))
    }
    static func questions(ids: [String]) -> [Exercise] {
        ids.compactMap { id in Exercise.all.first { $0.id == id } }
    }
}

// MARK: - Faqja e dyluftimeve

struct DuelsView: View {
    @ObservedObject var social: SocialModel
    @StateObject private var model = DuelModel()
    @Environment(\.learnerLevel) private var learnerLevel
    @State private var picking = false
    @State private var playing: DuelGame?

    var body: some View {
        Page {
            HStack(spacing: 12) {
                Image(systemName: "bolt.shield.fill").font(.system(size: 40))
                    .foregroundStyle(LinearGradient(colors: [.orange, .pink], startPoint: .top, endPoint: .bottom))
                    .bounceSymbol(on: model.incoming.count)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dyluftime").font(.system(.largeTitle, design: .rounded).weight(.black))
                    Text("5 pyetje · 20 sekonda secila · të njëjtat për të dy").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Button { picking = true } label: { Label("Sfido një shok", systemImage: "figure.fencing") }
                .buttonStyle(.liquidProminent)
                .disabled(social.friends.isEmpty)
            if social.friends.isEmpty {
                EmptyStateView(symbol: "person.2.wave.2.fill", title: "Të duhen shokë",
                               detail: "Shto shokë te «Shokët» dhe pastaj sfidoji këtu.")
            }
            if !model.message.isEmpty { Text(model.message).font(.callout).foregroundStyle(.orange) }

            section("Të presin ty", model.duels.filter(\.waitingForMe))
            section("Në pritje të shokut", model.duels.filter(\.waitingForThem))
            section("Të mbaruara", model.duels.filter { $0.status != "waiting" })
            if model.loaded && model.duels.isEmpty && !social.friends.isEmpty {
                EmptyStateView(symbol: "bolt.shield", title: "Ende pa dyluftime", detail: "Sfido një shok dhe shiko kush është më i shpejtë!")
            }
        }
        .navigationTitle("Dyluftime")
        .task { await model.load() }
        .refreshable { await model.load() }
        .sheet(isPresented: $picking) {
            DuelFriendPicker(friends: social.friends) { friend in
                picking = false
                let level = learnerLevel?.rawValue ?? 1
                let game = DuelGame(title: "Ti kundër " + friend.displayName, questions: DuelModel.pickQuestions(level: level)) { score, ms, questions in
                    Task { _ = await model.create(username: friend.username, level: level, questions: questions, score: score, ms: ms) }
                }
                // Prit që dritarja e zgjedhjes të mbyllet para se të hapet loja.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { playing = game }
            }
            .macSheetFrame(minWidth: 380, minHeight: 480)
        }
        .fullScreenCoverCompat(item: $playing) { game in
            DuelPlayView(game: game) { playing = nil }
        }
    }

    @ViewBuilder private func section(_ title: String, _ items: [DuelEntry]) -> some View {
        if !items.isEmpty {
            Text(title).font(.headline).padding(.top, 6)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, duel in
                DuelRow(duel: duel, play: { start(duel) }, decline: { Task { await model.decline(duel) } })
                    .appearIn(index)
            }
        }
    }

    private func start(_ duel: DuelEntry) {
        let questions = DuelModel.questions(ids: duel.questionIds)
        guard questions.count == 5 else { model.message = "Përditëso app-in që të luash këtë dyluftim."; return }
        playing = DuelGame(title: duel.other.displayName + " të sfidoi", questions: questions) { score, ms, _ in
            Task { await model.answer(duel, score: score, ms: ms) }
        }
    }
}

private struct DuelRow: View {
    let duel: DuelEntry
    let play: () -> Void
    let decline: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            AvatarBadge(emoji: duel.other.avatarEmoji, color: duel.other.color, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(duel.other.displayName).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if duel.waitingForMe {
                Button("Luaj", action: play).buttonStyle(.liquidProminent)
                Button(action: decline) { Image(systemName: "xmark") }.buttonStyle(.liquid).accessibilityLabel("Refuzo")
            } else if let outcome = duel.outcome {
                Text(outcome > 0 ? "🏆" : (outcome == 0 ? "🤝" : "💧")).font(.title)
            } else {
                Image(systemName: "hourglass").foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .glass(cornerRadius: 20, tint: duel.outcome.map { $0 > 0 ? Color.green : ($0 == 0 ? Color.blue : Color.orange) }, strength: 0.08)
    }

    private var detail: String {
        if duel.status == "declined" { return duel.mineFirst ? "E refuzoi dyluftimin" : "E refuzove" }
        if duel.waitingForMe { return "@\(duel.other.username) të sfidoi · 5 pyetje" }
        if duel.waitingForThem { return "Ti: \(duel.myScore ?? 0)/5 · pret që të luajë" }
        let mine = duel.myScore ?? 0, theirs = duel.theirScore ?? 0
        switch duel.outcome {
        case 1?: return "Fitove \(mine)–\(theirs)" + (mine == theirs ? " (më i shpejtë)" : "")
        case 0?: return "Barazim \(mine)–\(theirs)"
        default: return "Humbe \(mine)–\(theirs)" + (mine == theirs ? " (më i ngadaltë)" : "")
        }
    }
}

private struct DuelFriendPicker: View {
    let friends: [PublicUser]
    let pick: (PublicUser) -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Page {
                Text("Kë sfidon?").font(.title.bold())
                ForEach(friends) { friend in
                    Button { pick(friend) } label: {
                        HStack(spacing: 12) {
                            AvatarBadge(emoji: friend.avatarEmoji, color: friend.color, size: 40)
                            VStack(alignment: .leading) {
                                Text(friend.displayName).font(.headline)
                                Text("@" + friend.username).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "figure.fencing").foregroundStyle(Color.lagoon)
                        }
                        .padding(12).glass(cornerRadius: 18).contentShape(Rectangle())
                    }
                    .buttonStyle(.springy)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Anulo") { dismiss() } } }
        }
    }
}

// MARK: - Loja

struct DuelGame: Identifiable {
    let id = UUID()
    let title: String
    let questions: [Exercise]
    let finish: (_ score: Int, _ ms: Int, _ questions: [Exercise]) -> Void
}

struct DuelPlayView: View {
    let game: DuelGame
    let close: () -> Void
    @State private var index = 0
    @State private var score = 0
    @State private var picked: String?
    @State private var started = Date()
    @State private var questionStart = Date()
    @State private var finished = false
    @State private var elapsedMs = 0
    @State private var shake: CGFloat = 0
    @State private var choices: [String] = []
    private static let limit: Double = 20

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text(game.title).font(.headline)
                Spacer()
                if !finished { Button("Dorëzohu") { end() }.buttonStyle(.liquid) }
            }
            if finished { result } else if game.questions.indices.contains(index) { question(game.questions[index]) }
        }
        .padding(20)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { PageBackground().ignoresSafeArea() }
        .confetti(finished && score >= 3)
        .onAppear { started = Date(); begin() }
    }

    @ViewBuilder private func question(_ item: Exercise) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<game.questions.count, id: \.self) { i in
                Capsule().fill(i < index ? Color.lagoon : Color.secondary.opacity(0.25)).frame(height: 6)
            }
        }
        TimelineView(.periodic(from: questionStart, by: 0.1)) { context in
            let left = max(0, Self.limit - context.date.timeIntervalSince(questionStart))
            HStack {
                Image(systemName: "timer")
                ProgressView(value: left, total: Self.limit).tint(left < 5 ? .red : .lagoon)
                Text("\(Int(left.rounded(.up)))s").font(.headline.monospacedDigit())
            }
            .onChange(of: left == 0) { timedOut in if timedOut && picked == nil { choose(nil, item) } }
        }
        Text(item.prompt).font(.title3.bold()).fixedSize(horizontal: false, vertical: true)
            .modifier(Shake(animatableData: shake))
            .id(item.id)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
        ForEach(choices, id: \.self) { choice in
            Button { choose(choice, item) } label: {
                HStack {
                    Text(choice).multilineTextAlignment(.leading)
                    Spacer()
                    if picked != nil, choice == item.answers.first { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                    else if picked == choice { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
                }
                .padding(14)
                .glass(cornerRadius: 16, tint: tint(choice, item), strength: 0.18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.springy)
            .disabled(picked != nil)
        }
    }

    private func tint(_ choice: String, _ item: Exercise) -> Color? {
        guard picked != nil else { return nil }
        if choice == item.answers.first { return .green }
        return picked == choice ? .red : nil
    }

    private var result: some View {
        VStack(spacing: 14) {
            Text(score >= 4 ? "🏆" : (score >= 2 ? "💪" : "💧")).font(.system(size: 80))
            Text("\(score)/\(game.questions.count) të sakta").font(.system(.largeTitle, design: .rounded).weight(.black))
            Text(String(format: "Koha: %.1f s", Double(elapsedMs) / 1000)).foregroundStyle(.secondary)
            Text("Rezultati u dërgua. Shoku yt e sheh pasi të luajë.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Mbyll", action: close).buttonStyle(.liquidProminent)
        }
        .padding(24).frame(maxWidth: .infinity).glass(cornerRadius: 28)
        .transition(.scale(scale: 0.7).combined(with: .opacity))
    }

    private func begin() {
        guard game.questions.indices.contains(index) else { return }
        choices = game.questions[index].choices.shuffled()
        picked = nil
        questionStart = Date()
    }

    private func choose(_ choice: String?, _ item: Exercise) {
        guard picked == nil else { return }
        picked = choice ?? ""
        if let choice, choice == item.answers.first {
            score += 1
            Haptics.success()
        } else {
            Haptics.error()
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            if index + 1 < game.questions.count {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { index += 1 }
                begin()
            } else { end() }
        }
    }

    private func end() {
        guard !finished else { return }
        elapsedMs = Int(Date().timeIntervalSince(started) * 1000)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { finished = true }
        if score >= 3 { Haptics.celebrate() }
        game.finish(score, elapsedMs, game.questions)
    }
}

extension View {
    /// Në iPhone/iPad hapet në ekran të plotë; në Mac si dritare (sheet).
    @ViewBuilder func fullScreenCoverCompat<Item: Identifiable, Cover: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Cover) -> some View {
        #if os(iOS)
        self.fullScreenCover(item: item, content: content)
        #else
        self.sheet(item: item) { content($0).frame(minWidth: 520, minHeight: 600) }
        #endif
    }
}

/// Karta te «Shokët» që të çon te dyluftimet (me numrin e atyre që të presin).
struct DuelEntryCard: View {
    @ObservedObject var social: SocialModel
    @StateObject private var model = DuelModel()
    var body: some View {
        NavigationLink { DuelsView(social: social) } label: {
            HStack(spacing: 14) {
                Image(systemName: "bolt.shield.fill").font(.system(size: 30))
                    .foregroundStyle(LinearGradient(colors: [.orange, .pink], startPoint: .top, endPoint: .bottom))
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Dyluftime").font(.headline)
                    Text(model.incoming.isEmpty ? "Sfido një shok: 5 pyetje me kohë" : "\(model.incoming.count) shokë të presin!")
                        .font(.subheadline).foregroundStyle(model.incoming.isEmpty ? Color.secondary : Color.orange)
                }
                Spacer()
                if !model.incoming.isEmpty {
                    Text("\(model.incoming.count)").font(.caption.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(Color.orange))
                }
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            .padding(14)
            .glass(cornerRadius: 22, tint: .orange, strength: 0.10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.springy)
        .task { await model.load() }
    }
}
