import SwiftUI

// Zgjidhje hap pas hapi (Matia). Hapat dalin nga shpjegimi ynë i ushtrimit (`why`), i ndarë në hapa,
// pa kopjuar asgjë nga librat. Për ushtrimet e librit: «Më ndihmo me këtë ushtrim» hap Bosko me foto
// në mënyrën «vetëm sugjerime» (Bosko udhëheq, nuk e jep përgjigjen).

extension Exercise {
    /// Hapat e zgjidhjes: çfarë kërkohet → hapat e llogaritjes → përgjigjja.
    var solutionSteps: [String] {
        var steps = ["Çfarë kërkohet: " + prompt]
        steps += Self.split(why)
        let answer = answers.joined(separator: ", ") + (unit.isEmpty ? "" : " " + unit)
        steps.append("Përgjigjja: " + answer)
        return steps
    }

    /// Ndan shpjegimin në hapa te «;» dhe te pika që mbyll fjalinë (jo te presja dhjetore «0,92» apo «3.5»).
    static func split(_ text: String) -> [String] {
        var parts: [String] = []
        var current = ""
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            current.append(character)
            let next = index + 1 < characters.count ? characters[index + 1] : " "
            let endsSentence = (character == "." && next == " ") || character == ";"
            if endsSentence {
                let piece = current.trimmingCharacters(in: CharacterSet(charactersIn: " ;"))
                if piece.count > 1 { parts.append(piece) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: CharacterSet(charactersIn: " ;"))
        if rest.count > 1 { parts.append(rest) }
        return parts.isEmpty ? [text] : parts
    }
}

/// Zgjidhja që hapet hap pas hapi: nxënësi mendon para se të shohë hapin tjetër.
struct SolutionStepsView: View {
    let item: Exercise
    var color: Color = .lagoon
    @State private var shown = 1

    var body: some View {
        let steps = item.solutionSteps
        VStack(alignment: .leading, spacing: 10) {
            Label("Zgjidhja hap pas hapi", systemImage: "list.number").font(.headline).foregroundStyle(color)
            ForEach(Array(steps.prefix(shown).enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)").font(.caption.bold()).foregroundStyle(.white)
                        .frame(width: 24, height: 24).background(Circle().fill(index == steps.count - 1 ? Color.green : color))
                    Text(step).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            if shown < steps.count {
                HStack {
                    Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { shown += 1 }; Haptics.selection() } label: {
                        Label("Hapi tjetër", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.liquidProminent)
                    Button("Të gjitha") { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { shown = steps.count } }
                        .buttonStyle(.liquid)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(cornerRadius: 18, tint: color, strength: 0.08)
    }
}

/// Sugjerimi para përgjigjes: vetëm hapi i parë i llogaritjes, jo përgjigjja.
struct ExerciseHintButton: View {
    let item: Exercise
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { open.toggle() }; Haptics.selection() } label: {
                Label(open ? "Fshih sugjerimin" : "Më jep një sugjerim", systemImage: open ? "lightbulb.fill" : "lightbulb")
            }
            .buttonStyle(.liquid)
            if open, let hint = Exercise.split(item.why).first {
                Text("💡 Fillo kështu: " + Self.withoutResult(hint)).font(.callout).padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glass(cornerRadius: 14, tint: .yellow, strength: 0.10)
                    .transition(.scale(scale: 0.95, anchor: .top).combined(with: .opacity))
            }
        }
    }

    /// Hiq rezultatin pas «=» të fundit, që sugjerimi të mos e japë përgjigjen.
    static func withoutResult(_ step: String) -> String {
        guard let range = step.range(of: "=", options: .backwards) else { return step }
        let before = step[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        return before.isEmpty ? step : before + " = …"
    }
}

/// Karta te «Sot» për nxënësin: fotografo ushtrimin e librit dhe Bosko të udhëheq pa ta dhënë përgjigjen.
struct HomeworkHelpCard: View {
    var body: some View {
        NavigationLink { TutorChat(homeworkHelp: true) } label: {
            HStack(spacing: 14) {
                Image(systemName: "camera.viewfinder").font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [.lagoon, .pink], startPoint: .top, endPoint: .bottom))
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Më ndihmo me një ushtrim").font(.headline)
                    Text("Fotografo ushtrimin e librit: Bosko të çon hap pas hapi, pa ta dhënë përgjigjen.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            .padding(14)
            .glass(cornerRadius: 20, tint: .lagoon, strength: 0.08)
            .contentShape(Rectangle())
        }
        .buttonStyle(.springy)
    }
}
