import SwiftUI

// Ditari i klasës (Matia): prezenca e ditës, vonesat, detyrat, pjesëmarrja dhe sjellja pozitive.
// JO regjistër zyrtar: notat dhe mungesat zyrtare janë në SMIP. Kjo shkruhet qartë kudo dhe ka butonin «Hap SMIP».
// Server: Supabase/migrations/20261205_2330_matia_ditari.sql (api_diaryClass, api_diaryMark, api_diaryStudent, api_diaryJustify).

enum DiaryKind: String, CaseIterable {
    case mungese, vonese, detyre, pjesemarrje, sjellje
}

enum DiaryBadge: String, CaseIterable, Identifiable {
    case ndihmues, kurioz, bashkepunues, i_rregullt, krijues, perparim
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ndihmues: return "Ndihmoi shokët"
        case .kurioz: return "Pyetje kurioze"
        case .bashkepunues: return "Bashkëpunues"
        case .i_rregullt: return "I rregullt"
        case .krijues: return "Krijues"
        case .perparim: return "Përparim i madh"
        }
    }
    var emoji: String {
        switch self {
        case .ndihmues: return "🤝"
        case .kurioz: return "🔍"
        case .bashkepunues: return "🧩"
        case .i_rregullt: return "✅"
        case .krijues: return "💡"
        case .perparim: return "🚀"
        }
    }
}

struct DiaryEntry: Decodable, Identifiable, Equatable {
    let id: String
    let kind: String
    let value: String
    var note: String? = nil
    var justification: String? = nil
    var day: String? = nil
    var className: String? = nil
    var teacher: String? = nil

    var title: String {
        switch kind {
        case "mungese": return "Mungesë"
        case "vonese": return "Vonesë"
        case "detyre": return value == "bere" ? "Detyra e bërë" : "Detyra pa bërë"
        case "pjesemarrje": return value == "aktiv" ? "Pjesëmarrje aktive" : "Pjesëmarrje e dobët"
        case "sjellje": return (DiaryBadge(rawValue: value)?.emoji ?? "⭐") + " " + (DiaryBadge(rawValue: value)?.title ?? value)
        default: return value
        }
    }
    var icon: String {
        switch kind {
        case "mungese": return "person.fill.xmark"
        case "vonese": return "clock.badge.exclamationmark"
        case "detyre": return value == "bere" ? "checkmark.circle.fill" : "xmark.circle"
        case "pjesemarrje": return "hand.raised.fill"
        default: return "star.fill"
        }
    }
    var color: Color {
        switch kind {
        case "mungese": return .red
        case "vonese": return .orange
        case "detyre": return value == "bere" ? .green : .orange
        case "pjesemarrje": return value == "aktiv" ? .blue : .gray
        default: return .pink
        }
    }
}

struct DiaryStudentRow: Decodable, Identifiable {
    let id: String
    let name: String
    var entries: [DiaryEntry]
    func entry(_ kind: DiaryKind) -> DiaryEntry? { entries.first { $0.kind == kind.rawValue } }
    func has(_ badge: DiaryBadge) -> Bool { entries.contains { $0.kind == "sjellje" && $0.value == badge.rawValue } }
}

private struct DiaryClassReply: Decodable { let students: [DiaryStudentRow] }
struct DiarySummary: Decodable {
    let mungesa, paArsyetuar, vonesa, detyraBere, detyraPaBere, baldheza: Int
}
private struct DiaryStudentReply: Decodable { let entries: [DiaryEntry]; let summary: DiarySummary }

/// Shënimi që del kudo: kjo s'është regjistri zyrtar.
struct SMIPNotice: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill").foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                Text("Ditari i klasës është për komunikimin e përditshëm. **Notat dhe mungesat zyrtare janë në SMIP.**")
                    .font(.footnote)
                if let url = URL(string: "https://smip.al") {
                    Link(destination: url) { Label("Hap SMIP", systemImage: "arrow.up.right.square") }
                        .font(.footnote.bold())
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(cornerRadius: 16)
    }
}

// MARK: - Mësuesi

struct DiaryTeacherView: View {
    let classes: [TeacherClassInfo]
    @State private var classID = ""
    @State private var day = Date()
    @State private var students: [DiaryStudentRow] = []
    @State private var loading = false
    @State private var error = ""

    private var dayText: String {
        let formatter = DateFormatter()
        formatter.calendar = DailyChallenge.calendar
        formatter.timeZone = DailyChallenge.calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: day)
    }

    var body: some View {
        Page {
            Text("Ditari i klasës").font(.system(.largeTitle, design: .rounded).weight(.black))
            SMIPNotice()
            if classes.isEmpty {
                EmptyStateView(symbol: "person.3", title: "S'ke ende klasa", detail: "Sekretaria cakton kujdestarët; kujdestari të fton si mësues lënde.")
            } else {
                Picker("Klasa", selection: $classID) {
                    ForEach(classes) { item in Text(item.name + (item.subject.map { " · " + $0 } ?? "")).tag(item.id) }
                }
                .pickerStyle(.menu)
                DatePicker("Dita", selection: $day, in: Date().addingTimeInterval(-30 * 86_400)...Date(), displayedComponents: .date)
                if !error.isEmpty { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.callout) }
                if loading && students.isEmpty { ProgressView().frame(maxWidth: .infinity) }
                if !students.isEmpty {
                    Text("\(students.filter { $0.entry(.mungese) == nil }.count) prezent · \(students.filter { $0.entry(.mungese) != nil }.count) mungojnë")
                        .font(.subheadline.bold()).foregroundStyle(.secondary)
                }
                ForEach(Array(students.enumerated()), id: \.element.id) { index, student in
                    DiaryStudentCard(student: student) { kind, value, remove in
                        Task { await mark(student, kind: kind, value: value, remove: remove) }
                    }
                    .appearIn(index)
                }
                if !loading && students.isEmpty && error.isEmpty && !classID.isEmpty {
                    EmptyStateView(symbol: "person.crop.circle.badge.questionmark", title: "Asnjë nxënës", detail: "Nxënësit shfaqen pasi pranohen në klasë.")
                }
            }
        }
        .navigationTitle("Ditari")
        .onAppear { if classID.isEmpty { classID = classes.first?.id ?? "" } }
        .task(id: classID + dayText) { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        guard !classID.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            let reply: DiaryClassReply = try await SchoolAPI.call("diaryClass", body: ["classId": classID, "day": dayText])
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { students = reply.students }
            error = ""
        } catch { self.error = error.localizedDescription }
    }

    private func mark(_ student: DiaryStudentRow, kind: DiaryKind, value: String, remove: Bool) async {
        Haptics.tap()
        do {
            let _: OKReply = try await SchoolAPI.call("diaryMark", body: [
                "classId": classID, "studentId": student.id, "day": dayText, "kind": kind.rawValue, "value": value, "remove": remove])
            await load()
        } catch { self.error = error.localizedDescription; Haptics.error() }
    }
}

/// Një nxënës: Prezent / Vonë / Mungon, detyra, pjesëmarrja dhe baldhëzat me një prekje.
private struct DiaryStudentCard: View {
    let student: DiaryStudentRow
    let mark: (DiaryKind, String, Bool) -> Void

    private var presence: String {
        if student.entry(.mungese) != nil { return "mungon" }
        if student.entry(.vonese) != nil { return "vonese" }
        return "prezent"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(student.name).font(.headline)
                Spacer()
                if let justification = student.entry(.mungese)?.justification ?? student.entry(.vonese)?.justification {
                    Label("Arsyetuar: " + justification, systemImage: "checkmark.seal").font(.caption2).foregroundStyle(.green).lineLimit(1)
                }
            }
            HStack(spacing: 6) {
                chip("Prezent", icon: "checkmark", on: presence == "prezent", color: .green) {
                    if presence == "mungon" { mark(.mungese, "mungon", true) }
                    if presence == "vonese" { mark(.vonese, "vonese", true) }
                }
                chip("Vonë", icon: "clock", on: presence == "vonese", color: .orange) { mark(.vonese, "vonese", presence == "vonese") }
                chip("Mungon", icon: "xmark", on: presence == "mungon", color: .red) { mark(.mungese, "mungon", presence == "mungon") }
            }
            HStack(spacing: 6) {
                let homework = student.entry(.detyre)?.value
                chip("Detyra ✓", icon: "book.closed", on: homework == "bere", color: .green) { mark(.detyre, "bere", homework == "bere") }
                chip("Pa detyrë", icon: "book.closed", on: homework == "pa_bere", color: .orange) { mark(.detyre, "pa_bere", homework == "pa_bere") }
                let active = student.entry(.pjesemarrje)?.value == "aktiv"
                chip("Aktiv", icon: "hand.raised", on: active, color: .blue) { mark(.pjesemarrje, "aktiv", active) }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(DiaryBadge.allCases) { badge in
                        let on = student.has(badge)
                        Button { mark(.sjellje, badge.rawValue, on) } label: {
                            Text(badge.emoji + " " + badge.title).font(.caption.bold())
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .foregroundStyle(on ? Color.white : Color.primary)
                                .background(Capsule().fill(on ? Color.pink : Color.clear))
                                .glassCapsule(tint: .pink, strength: on ? 0 : 0.06)
                        }
                        .buttonStyle(.springy)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
        .padding(14)
        .glass(cornerRadius: 20, tint: presence == "mungon" ? .red : (presence == "vonese" ? .orange : nil), strength: 0.08)
    }

    private func chip(_ title: String, icon: String, on: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.caption.bold()).lineLimit(1)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .frame(maxWidth: .infinity)
                .foregroundStyle(on ? Color.white : color)
                .background(RoundedRectangle(cornerRadius: 12).fill(on ? color : Color.clear))
                .glass(cornerRadius: 12, tint: color, strength: on ? 0 : 0.06)
        }
        .buttonStyle(.springy)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Nxënësi dhe prindi

struct DiaryStudentView: View {
    /// Për prindin: fëmija; për nxënësin: nil (vetja).
    var child: FamilyMember? = nil
    @State private var entries: [DiaryEntry] = []
    @State private var summary: DiarySummary?
    @State private var error = ""
    @State private var loaded = false
    @State private var justifying: DiaryEntry?
    @State private var reason = ""

    var body: some View {
        Page {
            Text(child == nil ? "Ditari im" : "Ditari · " + (child?.email.components(separatedBy: "@").first ?? ""))
                .font(.system(.largeTitle, design: .rounded).weight(.black))
            SMIPNotice()
            if let summary {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                    stat("\(summary.mungesa)", "mungesa", .red, detail: summary.paArsyetuar > 0 ? "\(summary.paArsyetuar) pa arsyetuar" : nil)
                    stat("\(summary.vonesa)", "vonesa", .orange)
                    stat("\(summary.detyraBere)/\(summary.detyraBere + summary.detyraPaBere)", "detyra të bëra", .green)
                    stat("\(summary.baldheza)", "baldhëza", .pink)
                }
                Text("60 ditët e fundit").font(.caption).foregroundStyle(.secondary)
            }
            if !error.isEmpty { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.callout) }
            if loaded && entries.isEmpty && error.isEmpty {
                EmptyStateView(symbol: "book.pages", title: "Asnjë shënim ende", detail: "Kur mësuesi shënon prezencën, detyrat ose një baldhëz, del këtu.")
            }
            ForEach(groupedDays, id: \.self) { day in
                Text(Self.pretty(day)).font(.headline).padding(.top, 4)
                ForEach(entries.filter { $0.day == day }) { entry in
                    row(entry)
                }
            }
        }
        .navigationTitle("Ditari")
        .task { await load() }
        .refreshable { await load() }
        .alert("Arsyeto mungesën", isPresented: Binding(get: { justifying != nil }, set: { if !$0 { justifying = nil } })) {
            TextField("p.sh. Ishte i sëmurë", text: $reason)
            Button("Dërgo") { if let entry = justifying { Task { await justify(entry) } } }
            Button("Anulo", role: .cancel) { justifying = nil }
        } message: {
            Text("Mësuesi e sheh arsyen te ditari. Për mungesat zyrtare vlen SMIP.")
        }
    }

    private var groupedDays: [String] {
        var seen = Set<String>()
        return entries.compactMap(\.day).filter { seen.insert($0).inserted }
    }

    private func row(_ entry: DiaryEntry) -> some View {
        HStack(spacing: 12) {
            Image(systemName: entry.icon).foregroundStyle(entry.color).font(.title3).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.subheadline.weight(.semibold))
                Text([entry.className, entry.teacher].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                if let note = entry.note, !note.isEmpty { Text(note).font(.caption) }
                if let justification = entry.justification { Label("Arsyetuar: " + justification, systemImage: "checkmark.seal").font(.caption).foregroundStyle(.green) }
            }
            Spacer(minLength: 0)
            if child != nil, entry.justification == nil, entry.kind == "mungese" || entry.kind == "vonese" {
                Button("Arsyeto") { reason = ""; justifying = entry }.buttonStyle(.liquid)
            }
        }
        .padding(12)
        .glass(cornerRadius: 16, tint: entry.color, strength: 0.06)
    }

    private func stat(_ value: String, _ label: String, _ color: Color, detail: String? = nil) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.bold().monospacedDigit()).foregroundStyle(color)
            Text(label).font(.caption).foregroundStyle(.secondary)
            if let detail { Text(detail).font(.caption2.bold()).foregroundStyle(.red) }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10)
        .glass(cornerRadius: 14, tint: color, strength: 0.06)
    }

    private func load() async {
        do {
            let reply: DiaryStudentReply = try await SchoolAPI.call("diaryStudent", body: child.map { ["childId": $0.id] } ?? [:])
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { entries = reply.entries; summary = reply.summary }
            error = ""
        } catch { self.error = error.localizedDescription }
        loaded = true
    }

    private func justify(_ entry: DiaryEntry) async {
        do {
            let _: OKReply = try await SchoolAPI.call("diaryJustify", body: ["id": entry.id, "text": reason])
            Haptics.success()
            await load()
        } catch { self.error = error.localizedDescription }
        justifying = nil
    }

    static func pretty(_ day: String) -> String {
        let input = DateFormatter()
        input.dateFormat = "yyyy-MM-dd"
        input.timeZone = DailyChallenge.calendar.timeZone
        guard let date = input.date(from: day) else { return day }
        let output = DateFormatter()
        output.locale = Locale(identifier: "sq_AL")
        output.timeZone = DailyChallenge.calendar.timeZone
        output.dateFormat = "EEEE, d MMMM"
        return output.string(from: date).capitalized
    }
}
