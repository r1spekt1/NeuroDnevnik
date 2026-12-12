import SwiftUI
import SwiftData

/// One attack: all fields, the transcript, the day's context; edit and delete.
struct AttackDetailView: View {
    let attackID: UUID
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var attacks: [Attack]
    @Query private var contexts: [DailyContext]

    @State private var draft = AttackDraft()
    @State private var editing: EditField?
    @State private var confirmDelete = false

    private var attack: Attack? { attacks.first { $0.id == attackID } }

    var body: some View {
        Group {
            if let attack {
                content(attack)
            } else {
                VStack(alignment: .leading) {
                    TopBar()
                    Text("Zapis više ne postoji.").font(ND.F.body(17)).foregroundStyle(ND.C.muted)
                    Spacer()
                }
                .padding(.horizontal, ND.S.screenH)
            }
        }
        .onAppear { if let attack { draft = Self.draft(from: attack) } }
        .sheet(item: $editing, onDismiss: saveEdits) { field in
            FieldEditSheet(field: field, draft: $draft)
                .presentationDetents(field == .medications || field == .symptoms || field == .triggers ? [.large] : [.medium])
        }
        .confirmationDialog("Obrisati ovaj zapis?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Obriši", role: .destructive) { delete() }
            Button("Otkaži", role: .cancel) {}
        } message: {
            Text("Brisanje se ne može poništiti.")
        }
    }

    private func content(_ a: Attack) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gapTight) {
                TopBar()
                VStack(alignment: .leading, spacing: 18) {
                    Text("Zapis · \(Fmt.dayMonth(a.date)) \(String(AppCalendar.calendar.component(.year, from: a.date))).")
                        .font(ND.F.body(13, relativeTo: .footnote))
                        .foregroundStyle(ND.C.muted)
                    DisplayTitle(text: a.type.title, size: 52)
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        Button { editing = .start } label: { Chip(title: Fmt.time(a.date), active: true) }
                        Button { editing = .intensity } label: { Chip(title: a.intensity.map { "\($0)/10" } ?? "Intenzitet?") }
                        Button { editing = .duration } label: { Chip(title: a.durationMinutes.map(Fmt.duration) ?? "Trajanje?") }
                    }
                    .buttonStyle(.plain)
                }
                .scrollIndicators(.hidden)

                WhiteCard {
                    Button { editing = .type } label: { FieldRow(label: "Tip", value: a.type.title, showDivider: false) }
                    Button { editing = .symptoms } label: { FieldRow(label: "Simptomi", value: ConfirmView.list(a.symptoms)) }
                    Button { editing = .triggers } label: { FieldRow(label: "Mogući okidači", value: ConfirmView.list(a.triggers)) }
                    Button { editing = .medications } label: { FieldRow(label: "Lijekovi", value: medsText(a)) }
                    FieldRow(label: "Unio", value: a.enteredBy == .caregiver ? "njegovatelj" : "pacijent")
                }
                .buttonStyle(.plain)

                if let ctx = contexts.first(where: { AppCalendar.calendar.isDate($0.day, inSameDayAs: a.date) }) {
                    contextCard(ctx)
                }

                if !a.rawText.isEmpty {
                    Text("„\(a.rawText)“")
                        .font(ND.F.body(15))
                        .foregroundStyle(ND.C.muted)
                        .lineSpacing(3)
                }

                HStack(spacing: 10) {
                    Button { editing = .type } label: {
                        Text("Uredi").font(ND.F.display(24)).foregroundStyle(ND.C.graphite)
                            .frame(maxWidth: .infinity).padding(.vertical, 18)
                            .background(RoundedRectangle(cornerRadius: ND.R.innerCTA).fill(ND.C.clinic))
                    }
                    Button { confirmDelete = true } label: {
                        Text("Obriši").font(ND.F.display(24)).foregroundStyle(ND.C.text)
                            .frame(maxWidth: .infinity).padding(.vertical, 18)
                            .background(RoundedRectangle(cornerRadius: ND.R.innerCTA).stroke(ND.C.line, lineWidth: 2))
                    }
                }
                .buttonStyle(PressScaleStyle())
                .padding(.top, 6)
            }
            .padding(.horizontal, ND.S.screenH)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private func contextCard(_ c: DailyContext) -> some View {
        HStack(spacing: 10) {
            NumberTile(label: "SAN", number: c.sleepHours.map { Fmt.hours($0) + " h" } ?? "—",
                       key: "noć prije", fill: ND.C.jade, numberSize: 30, height: 110)
            NumberTile(label: "PRITISAK", number: c.pressureChange24hHpa.map { (($0 > 0) ? "+" : "") + Fmt.decimal($0) } ?? "—",
                       key: "hPa za 24 h", fill: ND.C.lilac, numberSize: 30, height: 110)
            NumberTile(label: "PULS", number: c.restingHR.map(String.init) ?? "—",
                       key: "u mirovanju", fill: ND.C.cobalt, numberSize: 30, height: 110)
        }
    }

    private func medsText(_ a: Attack) -> String? {
        guard !a.medications.isEmpty else { return nil }
        return a.medications.map { m in
            var s = Fmt.sentence(m.name)
            if let dose = m.dose { s += " \(dose)" }
            if m.effect != .unknown { s += " (\(m.effect.title))" }
            return s
        }.joined(separator: ", ")
    }

    // MARK: Edit / delete

    static func draft(from a: Attack) -> AttackDraft {
        AttackDraft(type: a.type, start: a.start, intensity: a.intensity, durationMinutes: a.durationMinutes,
                    aura: a.aura, symptoms: a.symptoms,
                    medications: a.medications.map { MedicationDraft(name: $0.name, dose: $0.dose, effect: $0.effect) },
                    triggers: a.triggers, enteredBy: a.enteredBy)
    }

    private func saveEdits() {
        guard let a = attack else { return }
        a.type = draft.type ?? a.type
        a.start = draft.start
        a.intensity = draft.intensity
        if a.durationMinutes == nil && draft.durationMinutes != nil {
            NotificationService.cancelDurationFollowUp(attackID: a.id)
        }
        a.durationMinutes = draft.durationMinutes
        a.aura = draft.aura || a.type.hasAura
        a.symptoms = draft.symptoms
        a.triggers = draft.triggers
        let current = a.medications.map { MedicationDraft(name: $0.name, dose: $0.dose, effect: $0.effect) }
        if current != draft.medications {
            for m in a.medications { context.delete(m) }
            for m in draft.medications {
                let intake = MedicationIntake(name: m.name, dose: m.dose, effect: m.effect, takenAt: a.start)
                context.insert(intake)
                intake.attack = a
            }
        }
        try? context.save()
    }

    private func delete() {
        guard let a = attack else { return }
        NotificationService.cancelDurationFollowUp(attackID: a.id)
        context.delete(a)
        try? context.save()
        dismiss()
    }
}
