import SwiftUI

enum EditField: String, Identifiable {
    case type, start, medications, symptoms, triggers, intensity, duration
    var id: String { rawValue }

    var title: String {
        switch self {
        case .type: "Tip napada"
        case .start: "Početak"
        case .medications: "Lijekovi"
        case .symptoms: "Simptomi"
        case .triggers: "Mogući okidači"
        case .intensity: "Intenzitet"
        case .duration: "Trajanje"
        }
    }
}

nonisolated enum Vocabulary {
    static let symptoms = ["vidna aura", "jednostrana bol", "pulsirajuća bol", "mučnina", "povraćanje",
                           "osjetljivost na svjetlo", "osjetljivost na zvuk", "ukočenost", "trzanje", "bez reakcije"]
    static let triggers = ["malo sna", "stres", "alkohol", "promjena vremena", "preskočen obrok",
                           "dehidracija", "ekran", "menstruacija"]
}

/// One sheet per editable field of the draft.
struct FieldEditSheet: View {
    let field: EditField
    @Binding var draft: AttackDraft
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            HStack {
                Text(field.title.uppercased())
                    .font(ND.F.display(30))
                    .foregroundStyle(ND.C.text)
                Spacer()
                DoneButton { dismiss() }
            }
            editor
            Spacer(minLength: 0)
        }
        .padding(ND.S.screenH)
        .padding(.top, 8)
        .background(ND.C.bg.ignoresSafeArea())
    }

    @ViewBuilder
    private var editor: some View {
        switch field {
        case .type: typeEditor
        case .start: startEditor
        case .intensity: intensityEditor
        case .duration: durationEditor
        case .symptoms: MultiSelectList(options: Vocabulary.symptoms, selection: $draft.symptoms)
        case .triggers: MultiSelectList(options: Vocabulary.triggers, selection: $draft.triggers)
        case .medications: MedicationEditor(medications: $draft.medications)
        }
    }

    private var typeEditor: some View {
        VStack(spacing: 8) {
            ForEach(AttackType.allCases) { t in
                SelectRow(title: t.title, on: draft.type == t) {
                    draft.type = t
                    draft.aura = t.hasAura || (draft.aura && t != .migraine && t != .headache)
                }
            }
        }
    }

    private var startEditor: some View {
        DatePicker("Početak", selection: Binding(get: { draft.start ?? Date() }, set: { draft.start = $0 }))
            .datePickerStyle(.wheel)
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "hr_HR"))
            .colorScheme(.dark)
            .frame(maxWidth: .infinity)
    }

    /// One tap per value (1–10): usable during an attack.
    private var intensityEditor: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(draft.intensity.map { "\($0)/10" } ?? "Nije rečeno")
                .font(ND.F.display(56))
                .foregroundStyle(draft.intensity.flatMap { ND.intensityColor($0) } ?? ND.C.muted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                ForEach(1...10, id: \.self) { n in
                    let on = draft.intensity == n
                    Button { draft.intensity = n } label: {
                        Text("\(n)")
                            .font(ND.F.display(26))
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .foregroundStyle(on && n >= 8 ? ND.C.graphite : ND.C.text)
                            .background(RoundedRectangle(cornerRadius: 16)
                                .fill(on ? ND.intensityColor(n) ?? ND.C.cobalt : ND.C.surface))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(on ? ND.C.text : .clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Intenzitet \(n) od 10")
                }
            }
            HStack {
                ForEach([("1–4 blaga", ND.C.mild), ("5–7 srednja", ND.C.cobalt), ("8–10 jaka", ND.C.ice)], id: \.0) { item in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4).fill(item.1).frame(width: 14, height: 14)
                        Text(item.0).font(ND.F.body(13, .semibold)).foregroundStyle(ND.C.text)
                    }
                    if item.0 != "8–10 jaka" { Spacer() }
                }
            }
            if draft.intensity != nil {
                Button("Ukloni") { draft.intensity = nil }
                    .font(ND.F.body(15, .semibold)).foregroundStyle(ND.C.ice)
            }
        }
    }

    private var durationEditor: some View {
        let minutes = draft.durationMinutes ?? 0
        return VStack(alignment: .leading, spacing: 16) {
            Text(draft.durationMinutes.map(Fmt.duration) ?? "Nije rečeno")
                .font(ND.F.display(56))
                .foregroundStyle(draft.durationMinutes == nil ? ND.C.muted : ND.C.text)
            Stepper("Sati: \(minutes / 60)", value: Binding(
                get: { minutes / 60 }, set: { draft.durationMinutes = $0 * 60 + minutes % 60 }), in: 0...72)
            Stepper("Minuta: \(minutes % 60)", value: Binding(
                get: { minutes % 60 }, set: { draft.durationMinutes = (minutes / 60) * 60 + $0 }), in: 0...45, step: 15)
            if draft.durationMinutes != nil {
                Button("Ukloni (pitaj me kasnije)") { draft.durationMinutes = nil }
                    .font(ND.F.body(15, .semibold)).foregroundStyle(ND.C.ice)
            }
        }
        .font(ND.F.body(17))
        .foregroundStyle(ND.C.text)
    }
}

/// Toggle list for symptoms / triggers. Keeps values that are not in the vocabulary.
struct MultiSelectList: View {
    let options: [String]
    @Binding var selection: [String]

    var body: some View {
        let all = options + selection.filter { !options.contains($0) }
        ScrollView {
            VStack(spacing: 8) {
                ForEach(all, id: \.self) { item in
                    let on = selection.contains(item)
                    SelectRow(title: Fmt.sentence(item), on: on) {
                        if on { selection.removeAll { $0 == item } } else { selection.append(item) }
                    }
                }
            }
        }
    }
}

/// Medications: effect per medication, remove, add from the dictionary.
struct MedicationEditor: View {
    @Binding var medications: [MedicationDraft]
    private let dictionary = MedicationDictionary.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach($medications, id: \.self) { $med in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(Fmt.sentence(med.name) + (med.dose.map { " · \($0)" } ?? ""))
                                .font(ND.F.body(17, .semibold))
                            Spacer()
                            Button { medications.removeAll { $0 == med } } label: {
                                Image(systemName: "trash").foregroundStyle(ND.C.muted)
                            }
                            .accessibilityLabel("Ukloni \(med.name)")
                        }
                        Picker("Efekat", selection: $med.effect) {
                            Text("Ne znam").tag(MedEffect.unknown)
                            Text("Nije").tag(MedEffect.none)
                            Text("Djelimično").tag(MedEffect.partial)
                            Text("Pomogao").tag(MedEffect.full)
                        }
                        .pickerStyle(.segmented)
                    }
                    .foregroundStyle(ND.C.text)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(ND.C.surface))
                }
                Menu {
                    ForEach(dictionary.entries.filter { e in !medications.contains { $0.name == e.inn } }, id: \.inn) { e in
                        Button(Fmt.sentence(e.inn)) {
                            medications.append(MedicationDraft(name: e.inn, dose: e.default_dose, effect: .unknown))
                        }
                    }
                } label: {
                    ActionLabel(title: "Dodaj lijek", icon: "plus", wide: true)
                }
            }
        }
    }
}
