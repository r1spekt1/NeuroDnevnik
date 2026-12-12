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
                Button { dismiss() } label: { Chip(title: "Gotovo", active: true) }
                    .buttonStyle(.plain)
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
        FlowChips(items: AttackType.allCases, title: \.title, isOn: { draft.type == $0 }) { t in
            draft.type = t
            draft.aura = t.hasAura || (draft.aura && t != .migraine && t != .headache)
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
                Text("1–4 blaga").font(ND.F.body(13)).foregroundStyle(ND.C.muted)
                Spacer()
                Text("5–7 srednja").font(ND.F.body(13)).foregroundStyle(ND.C.muted)
                Spacer()
                Text("8–10 jaka").font(ND.F.body(13)).foregroundStyle(ND.C.muted)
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
                    Button {
                        if on { selection.removeAll { $0 == item } } else { selection.append(item) }
                    } label: {
                        HStack {
                            Text(Fmt.sentence(item)).font(ND.F.body(17))
                            Spacer()
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20))
                        }
                        .foregroundStyle(on ? .white : ND.C.text)
                        .padding(.vertical, 12).padding(.horizontal, 16)
                        .background(RoundedRectangle(cornerRadius: 16).fill(on ? ND.C.cobalt : ND.C.surface))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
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
                    Chip(title: "+ Dodaj lijek")
                }
            }
        }
    }
}

/// Wrapping chips (simple flow layout).
struct FlowChips<T: Hashable>: View {
    let items: [T]
    let title: (T) -> String
    let isOn: (T) -> Bool
    let onTap: (T) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button { onTap(item) } label: { Chip(title: title(item), active: isOn(item)) }
                    .buttonStyle(.plain)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty && rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(i)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
