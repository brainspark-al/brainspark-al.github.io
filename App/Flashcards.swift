import SwiftUI

// Fletët e përsëritjes (Juri): pyetja përpara, përgjigjja dhe shpjegimi pas. Përsëritje me hapësirë (sistemi Leitner):
// kur e di, karta kthehet pas 1, 3, 7, 14, 30 ditësh; kur s'e di, kthehet nesër dhe sërish në fund të kësaj seance.
// Kartat merren nga ushtrimet e nivelit të nxënësit. Gjithçka ruhet në pajisje, për çdo llogari.

enum Flashcards {
    static let boxesKey = "flash.boxes.v1"      // "M1-01:2:2026-12-03|..."  (id:kutia:dita e radhës)
    static let reviewsKey = "flash.reviews.v1"  // sa karta janë përsëritur gjithsej (për misionet)
    static let newPerDay = 10
    static let intervals = [1, 3, 7, 14, 30]

    struct State { var box: Int; var due: String }

    static func decode(_ text: String) -> [String: State] {
        var result: [String: State] = [:]
        for item in text.split(separator: "|") {
            let parts = item.split(separator: ":")
            guard parts.count == 3, let box = Int(parts[1]) else { continue }
            result[String(parts[0])] = State(box: box, due: String(parts[2]))
        }
        return result
    }
    static func encode(_ states: [String: State]) -> String {
        states.map { "\($0.key):\($0.value.box):\($0.value.due)" }.sorted().joined(separator: "|")
    }

    static func cards(subject: Subject?, level: Int?) -> [Exercise] {
        Exercise.all.filter { exercise in
            (level == nil || exercise.level == level) && (subject == nil || exercise.subject == subject?.rawValue) && !exercise.answers.isEmpty
        }
    }

    /// Seanca e sotme: kartat që i ka radha + deri në 10 karta të reja.
    static func session(subject: Subject?, level: Int?, states: [String: State], today: String) -> [Exercise] {
        let all = cards(subject: subject, level: level)
        let due = all.filter { states[$0.id].map { $0.due <= today } ?? false }
        let fresh = all.filter { states[$0.id] == nil }.prefix(newPerDay)
        return Array((due + fresh).prefix(20))
    }

    static func dueCount(subject: Subject?, level: Int?, states: [String: State], today: String) -> Int {
        cards(subject: subject, level: level).filter { states[$0.id].map { $0.due <= today } ?? false }.count
    }

    static func day(after days: Int) -> String {
        DailyChallenge.dayKey(DailyChallenge.calendar.date(byAdding: .day, value: days, to: Date()) ?? Date())
    }
}

/// Karta te Krye: sa fletë të presin sot.
struct FlashcardsCard: View {
    @AppStorage(Flashcards.boxesKey) private var boxes = ""
    @Environment(\.learnerLevel) private var learnerLevel
    var body: some View {
        let states = Flashcards.decode(boxes)
        let due = Flashcards.dueCount(subject: nil, level: learnerLevel?.rawValue, states: states, today: DailyChallenge.dayKey())
        NavigationLink { FlashcardsHome() } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color.pink.opacity(0.35)).frame(width: 34, height: 44).rotationEffect(.degrees(-12))
                    RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [.pink, .purple], startPoint: .top, endPoint: .bottom))
                        .frame(width: 34, height: 44).rotationEffect(.degrees(8))
                    Image(systemName: "questionmark").font(.headline.bold()).foregroundStyle(.white).rotationEffect(.degrees(8))
                }
                .frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Fletët e përsëritjes").font(.headline)
                    Text(due > 0 ? "\(due) fletë të presin sot" : (states.isEmpty ? "Mëso me karta që rrotullohen" : "S'ke asgjë për sot · shto të reja"))
                        .font(.subheadline).foregroundStyle(due > 0 ? Color.pink : Color.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            .padding(14)
            .glass(cornerRadius: 22, tint: .pink, strength: 0.08)
            .contentShape(Rectangle())
        }
        .buttonStyle(.springy)
    }
}

/// Zgjedhja e lëndës dhe gjendja e kutive.
struct FlashcardsHome: View {
    @AppStorage(Flashcards.boxesKey) private var boxes = ""
    @AppStorage(Flashcards.reviewsKey) private var reviews = 0
    @Environment(\.learnerLevel) private var learnerLevel
    @State private var session: FlashSession?

    var body: some View {
        let states = Flashcards.decode(boxes)
        let today = DailyChallenge.dayKey()
        let level = learnerLevel?.rawValue
        Page {
            Text("Fletët e përsëritjes").font(.system(.largeTitle, design: .rounded).weight(.black))
            Text("Prek kartën që ta kthesh. Ato që i di kthehen më rrallë; ato që s'i di, më shpesh.").foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { box in
                    let count = states.values.filter { $0.box == box }.count
                    VStack(spacing: 4) {
                        Text("\(count)").font(.title3.bold().monospacedDigit())
                        Text(box == 5 ? "E mësuar" : "Kutia \(box)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .glass(cornerRadius: 14, tint: box == 5 ? .green : .pink, strength: 0.04 + 0.03 * Double(box))
                }
            }
            Text("Gjithsej \(reviews) përsëritje").font(.footnote).foregroundStyle(.secondary)
            subjectButton(nil, states: states, today: today, level: level)
            ForEach([Subject.math, .physics, .chemistry, .biology]) { subject in
                subjectButton(subject, states: states, today: today, level: level)
            }
        }
        .navigationTitle("Fletët")
        .fullScreenCoverCompat(item: $session) { session in
            FlashcardSessionView(cards: session.cards, title: session.title) { self.session = nil }
        }
    }

    private func subjectButton(_ subject: Subject?, states: [String: Flashcards.State], today: String, level: Int?) -> some View {
        let cards = Flashcards.session(subject: subject, level: level, states: states, today: today)
        let due = Flashcards.dueCount(subject: subject, level: level, states: states, today: today)
        let color = subject?.color ?? .pink
        return Button {
            guard !cards.isEmpty else { return }
            Haptics.tap()
            session = FlashSession(title: subject?.rawValue ?? "Të gjitha lëndët", cards: cards)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: subject?.icon ?? "square.stack.3d.up.fill").font(.title3).foregroundStyle(color).frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(subject?.rawValue ?? "Të gjitha lëndët").font(.headline)
                    Text(cards.isEmpty ? "Asgjë për sot" : "\(cards.count) fletë · \(due) për t'u përsëritur")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "play.fill").foregroundStyle(cards.isEmpty ? Color.secondary : color)
            }
            .padding(14)
            .glass(cornerRadius: 18, tint: color, strength: 0.08)
            .contentShape(Rectangle())
        }
        .buttonStyle(.springy)
        .disabled(cards.isEmpty)
    }
}

struct FlashSession: Identifiable {
    let id = UUID()
    let title: String
    let cards: [Exercise]
}

/// Seanca: një kartë në ekran, prek për ta kthyer, pastaj «E dija» / «S'e dija».
struct FlashcardSessionView: View {
    let title: String
    let close: () -> Void
    @AppStorage(Flashcards.boxesKey) private var boxes = ""
    @AppStorage(Flashcards.reviewsKey) private var reviews = 0
    @State private var queue: [Exercise]
    @State private var flipped = false
    @State private var known = 0
    @State private var seen = 0
    @State private var drag: CGSize = .zero
    @State private var leaving: CGFloat = 0
    @State private var requeued: Set<String> = []

    init(cards: [Exercise], title: String, close: @escaping () -> Void) {
        _queue = State(initialValue: cards)
        self.title = title
        self.close = close
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Text("\(known) ✓ · \(queue.count) mbetur").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                Button("Mbyll", action: close).buttonStyle(.liquid)
            }
            Spacer(minLength: 0)
            if let card = queue.first {
                cardView(card)
                    .id(card.id)
                    .offset(x: drag.width + leaving, y: drag.height * 0.2)
                    .rotationEffect(.degrees(Double(drag.width + leaving) / 18))
                    .gesture(swipe(card))
                    .transition(.asymmetric(insertion: .scale(scale: 0.85).combined(with: .opacity), removal: .opacity))
                Text(flipped ? "Rrëshqit djathtas = e dija · majtas = s'e dija" : "Prek kartën për përgjigjen")
                    .font(.footnote).foregroundStyle(.secondary)
                if flipped {
                    HStack(spacing: 12) {
                        Button { answer(card, knew: false) } label: { Label("S'e dija", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity) }
                            .buttonStyle(.liquid)
                        Button { answer(card, knew: true) } label: { Label("E dija", systemImage: "checkmark").frame(maxWidth: .infinity) }
                            .buttonStyle(.liquidProminent)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            } else {
                VStack(spacing: 12) {
                    Text("🎉").font(.system(size: 80))
                    Text("Seanca mbaroi!").font(.system(.largeTitle, design: .rounded).weight(.black))
                    Text("I dije \(known) nga \(seen) herë. Kartat e tjera të presin sipas radhës.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Mbyll", action: close).buttonStyle(.liquidProminent)
                }
                .padding(24).frame(maxWidth: .infinity).glass(cornerRadius: 28)
                .transition(.scale(scale: 0.7).combined(with: .opacity))
                .onAppear { Haptics.celebrate() }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PageBackground().ignoresSafeArea() }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: queue.first?.id)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: flipped)
    }

    private func cardView(_ card: Exercise) -> some View {
        let subject = Subject(rawValue: card.subject)
        let color = subject?.color ?? .pink
        return ZStack {
            face(color: color) {
                Label(card.subject, systemImage: subject?.icon ?? "questionmark").font(.caption.bold()).foregroundStyle(color)
                Text(card.prompt).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                if !card.choices.isEmpty {
                    Text(card.choices.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
            .opacity(flipped ? 0 : 1)
            face(color: color) {
                Text("Përgjigjja").font(.caption.bold()).foregroundStyle(color)
                Text(card.answers.joined(separator: ", ") + (card.unit.isEmpty ? "" : " " + card.unit))
                    .font(.title2.bold()).multilineTextAlignment(.center)
                if !card.why.isEmpty { Text(card.why).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).minimumScaleFactor(0.7) }
            }
            .opacity(flipped ? 1 : 0)
            .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .onTapGesture {
            Haptics.selection()
            flipped.toggle()
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Prek dy herë për ta kthyer kartën")
    }

    private func face<Content: View>(color: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 14) { content() }
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 300)
            .glass(cornerRadius: 30, tint: color, strength: 0.12)
    }

    private func swipe(_ card: Exercise) -> some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in if flipped { drag = value.translation } }
            .onEnded { value in
                guard flipped, abs(value.translation.width) > 110 else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { drag = .zero }
                    return
                }
                answer(card, knew: value.translation.width > 0)
            }
    }

    private func answer(_ card: Exercise, knew: Bool) {
        var states = Flashcards.decode(boxes)
        let box = states[card.id]?.box ?? 0
        if knew {
            let next = min(box + 1, 5)
            states[card.id] = .init(box: next, due: Flashcards.day(after: Flashcards.intervals[next - 1]))
            known += 1
            Haptics.success()
        } else {
            states[card.id] = .init(box: 1, due: Flashcards.day(after: 1))
            Haptics.error()
        }
        boxes = Flashcards.encode(states)
        reviews += 1
        seen += 1
        let direction: CGFloat = knew ? 600 : -600
        withAnimation(.easeIn(duration: 0.22)) { leaving = direction }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            var rest = Array(queue.dropFirst())
            if !knew && !requeued.contains(card.id) {  // e sheh sërish një herë në fund të seancës
                requeued.insert(card.id)
                rest.append(card)
            }
            flipped = false
            drag = .zero
            leaving = 0
            queue = rest
        }
    }
}
