import SwiftUI
import SwiftData

/// "Provjeri zapis": the extracted fields, editable with one tap; missing ones say "Nije rečeno".
struct ConfirmView: View {
    @State var draft: AttackDraft
    let source: ExtractorSource
    let transcript: String
    var onRetry: () -> Void
    var onSaved: () -> Void

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var contexts: [DailyContext]

    @State private var editing: EditField?
    @State private var manual = false
    @State private var entryTime = Date()

    var body: some View {
        Group {
            if draft.isAttack || manual {
                form
            } else {
                notRecognized
            }
        }
        .padding(.horizontal, ND.S.screenH)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ND.C.bg.ignoresSafeArea())
        .onAppear { entryTime = app.now }
        .sheet(item: $editing) { field in
            FieldEditSheet(field: field, draft: $draft)
                .presentationDetents(field == .medications || field == .symptoms || field == .triggers ? [.large] : [.medium])
        }
    }

    // MARK: Form

    private var form: some View {
        VStack(alignment: .leading, spacing: ND.S.gapTight) {
            HStack {
                BackButton { onRetry(); dismiss() }
                Spacer()
                Avatar(initial: app.initial)
            }
            VStack(alignment: .leading, spacing: 18) {
                Text("Iz tvog unosa · \(Fmt.time(entryTime))")
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
                DisplayTitle(text: "Provjeri zapis", size: 56)
            }
            chips
            ScrollView {
                VStack(alignment: .leading, spacing: ND.S.gapTight) {
                    fieldsCard
                    if showEmergencyBanner {
                        Text("Napad duži od 5 minuta je hitno stanje: pozovi 124.")
                            .font(ND.F.body(15, .semibold))
                            .foregroundStyle(ND.C.graphite)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 18).fill(ND.C.ice))
                    }
                    if !transcript.isEmpty {
                        Text("„\(transcript)“")
                            .font(ND.F.body(13, relativeTo: .footnote))
                            .foregroundStyle(ND.C.muted)
                            .lineLimit(2)
                            .lineSpacing(3)
                    }
                    #if DEBUG
                    Text("Izdvojeno: \(source.label)")
                        .font(ND.F.body(11, relativeTo: .caption2))
                        .foregroundStyle(ND.C.muted.opacity(0.7))
                    #endif
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            InnerCTAButton(title: "Sačuvaj zapis") { save() }
                .accessibilityLabel("Sačuvaj zapis")
        }
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                Button { editing = .type } label: { Chip(title: draft.type?.title ?? "Tip napada?", active: true) }
                Button { editing = .start } label: { Chip(title: draft.start.map(Fmt.time) ?? "Početak?") }
                Button { editing = .medications } label: { Chip(title: medicationChip) }
            }
            .buttonStyle(.plain)
        }
        .scrollIndicators(.hidden)
    }

    private var fieldsCard: some View {
        WhiteCard {
            Button { editing = .symptoms } label: {
                FieldRow(label: "Simptomi", value: Self.list(draft.symptoms), showDivider: false)
            }
            Button { editing = .triggers } label: {
                FieldRow(label: "Mogući okidač", value: triggerText)
            }
            Button { editing = .intensity } label: {
                FieldRow(label: "Intenzitet", value: draft.intensity.map { "\($0)/10" },
                         pill: draft.intensity == nil ? "Dodaj" : nil)
            }
            Button { editing = .duration } label: {
                FieldRow(label: "Trajanje", value: draft.durationMinutes.map(Fmt.duration),
                         placeholder: followUpText, pill: draft.durationMinutes == nil ? "kasnije" : nil, pillStyle: .ice)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Not recognized

    private var notRecognized: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            HStack {
                BackButton { onRetry(); dismiss() }
                Spacer()
                Avatar(initial: app.initial)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Iz tvog unosa · \(Fmt.time(entryTime))")
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
                    .padding(.bottom, 14)
                DisplayTitle(text: "Nisam prepoznao", size: 56)
                DisplayTitle(text: "napad", size: 56)
            }
            Text("Pokušaj ponovo ili unesi ručno.")
                .font(ND.F.body(18))
                .foregroundStyle(ND.C.text)
            if !transcript.isEmpty {
                Text("„\(transcript)“").font(ND.F.body(13)).foregroundStyle(ND.C.muted)
            }
            Spacer()
            HStack(spacing: 10) {
                Button { onRetry(); dismiss() } label: {
                    Text("Ponovo").font(ND.F.display(26)).foregroundStyle(ND.C.graphite)
                        .frame(maxWidth: .infinity).padding(.vertical, 22)
                        .background(RoundedRectangle(cornerRadius: ND.R.innerCTA).fill(ND.C.clinic))
                }
                Button {
                    draft = AttackDraft(start: app.now)
                    manual = true
                } label: {
                    Text("Ručni unos").font(ND.F.display(26)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 22)
                        .background(RoundedRectangle(cornerRadius: ND.R.innerCTA).fill(ND.C.cobalt))
                }
            }
            .buttonStyle(PressScaleStyle())
        }
    }

    // MARK: Text

    static func list(_ items: [String]) -> String? {
        items.isEmpty ? nil : Fmt.sentence(items.joined(separator: ", "))
    }

    private var medicationChip: String {
        guard let first = draft.medications.first else { return "Lijek?" }
        let name = Fmt.sentence(first.name)
        return draft.medications.count > 1 ? "\(name) +\(draft.medications.count - 1)" : name
    }

    private var sleepHours: Double? {
        draft.reportedSleepHours ?? contexts.first { AppCalendar.calendar.isDate($0.day, inSameDayAs: app.now) }?.sleepHours
    }

    private var triggerText: String? {
        let parts = draft.triggers.map { t in
            t == "malo sna" ? sleepHours.map { "malo sna (\(Fmt.hours($0)) h)" } ?? t : t
        }
        return Self.list(parts)
    }

    private var followUpText: String {
        let hour = AppCalendar.calendar.component(.hour, from: app.now.addingTimeInterval(4 * 3600))
        switch hour {
        case 5..<18: return "Pitaću te popodne"
        case 18..<23: return "Pitaću te uveče"
        default: return "Pitaću te sjutra"
        }
    }

    private var showEmergencyBanner: Bool {
        draft.type == .seizure && (draft.durationMinutes ?? 0) > 5
    }

    // MARK: Save

    private func save() {
        let type = draft.type ?? .other
        let start = draft.start ?? app.now
        let attack = Attack(createdAt: app.now, start: start, durationMinutes: draft.durationMinutes, type: type,
                            intensity: draft.intensity, aura: draft.aura || type.hasAura,
                            symptoms: draft.symptoms, triggers: draft.triggers, rawText: transcript,
                            extractor: manual ? ExtractorSource.manual.rawValue : source.rawValue,
                            enteredBy: draft.enteredBy)
        context.insert(attack)
        for m in draft.medications {
            let intake = MedicationIntake(name: m.name, dose: m.dose, effect: m.effect, takenAt: start)
            context.insert(intake)
            intake.attack = attack
        }
        try? context.save()
        if draft.durationMinutes == nil {
            let id = attack.id
            Task { await NotificationService.scheduleDurationFollowUp(attackID: id) }
        }
        onSaved()
    }
}
