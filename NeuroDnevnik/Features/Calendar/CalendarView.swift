import SwiftUI
import SwiftData

struct CalendarView: View {
    @Binding var path: [Route]
    @Environment(AppState.self) private var app
    @Query private var attacks: [Attack]

    enum Filter: String, CaseIterable { case all = "Svi napadi", migraine = "Migrena", aura = "Aura" }

    @State private var month: Date?
    @State private var selected: Date?
    @State private var filter: Filter = .all

    private var cal: Calendar { AppCalendar.calendar }
    private var shownMonth: Date { month ?? cal.dateInterval(of: .month, for: app.now)!.start }
    private var selectedDay: Date { selected ?? cal.startOfDay(for: app.now) }

    private var filtered: [Attack] {
        attacks.filter {
            switch filter {
            case .all: true
            case .migraine: $0.type.isMigraine
            case .aura: $0.aura || $0.type.hasAura
            }
        }
    }

    private var monthAttacks: [Attack] {
        filtered.filter { cal.isDate($0.date, equalTo: shownMonth, toGranularity: .month) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gapTight) {
                TopBar(path: $path)
                DisplayTitle(text: Fmt.month(shownMonth))
                SegmentedBar(items: Filter.allCases, title: \.rawValue, selection: $filter)
                grid
                    .gesture(DragGesture(minimumDistance: 30).onEnded { v in
                        if v.translation.width < -40 { shift(1) } else if v.translation.width > 40 { shift(-1) }
                    })
                legend
                HStack(spacing: 10) {
                    NumberTile(number: "\(monthAttacks.count)", key: "napada u \(Fmt.monthLocative(shownMonth))", fill: ND.C.jade)
                    NumberTile(number: InsightsEngine.mean(monthAttacks.compactMap(\.intensity)).map(Fmt.decimal) ?? "—",
                               key: "prosječan intenzitet", fill: ND.C.lilac)
                }
                dayCard
            }
            .padding(.horizontal, ND.S.screenH)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Grid

    private var grid: some View {
        let days = monthDays()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
            ForEach(["P", "U", "S", "Č", "P", "S", "N"].indices, id: \.self) { i in
                Text(["P", "U", "S", "Č", "P", "S", "N"][i])
                    .font(ND.F.body(12, .semibold, relativeTo: .caption))
                    .foregroundStyle(ND.C.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
            }
            ForEach(days.indices, id: \.self) { i in
                if let day = days[i] {
                    dayCell(day)
                } else {
                    Color.clear.frame(height: 38)
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let dayAttacks = filtered.filter { cal.isDate($0.date, inSameDayAs: day) }
        let maxIntensity = dayAttacks.compactMap(\.intensity).max()
        let fill = ND.intensityColor(maxIntensity)
        let isToday = cal.isDate(day, inSameDayAs: app.now)
        let isFuture = day > app.now && !isToday
        let isSelected = cal.isDate(day, inSameDayAs: selectedDay)
        let unknownOnly = !dayAttacks.isEmpty && maxIntensity == nil

        return Button { selected = day } label: {
            Text("\(cal.component(.day, from: day))")
                .font(ND.F.body(15, maxIntensity.map { $0 >= 8 } == true ? .bold : .regular))
                .foregroundStyle(fill == ND.C.ice ? ND.C.graphite : (isFuture && fill == nil ? ND.C.futureDay : ND.C.text))
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(RoundedRectangle(cornerRadius: 12).fill(fill ?? .clear))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(ND.C.muted, lineWidth: unknownOnly ? 1.5 : 0))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(isToday ? Color.white : ND.C.ice.opacity(0.6),
                                                                  lineWidth: isToday ? 2 : (isSelected ? 1 : 0)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility(day: day, attacks: dayAttacks))
    }

    private func accessibility(day: Date, attacks: [Attack]) -> String {
        let base = Fmt.dayMonth(day)
        guard !attacks.isEmpty else { return base }
        return base + ", " + attacks.map(\.titleWithIntensity).joined(separator: ", ")
    }

    /// nil = empty cell before the 1st (Monday first).
    private func monthDays() -> [Date?] {
        let range = cal.range(of: .day, in: .month, for: shownMonth)!
        let weekday = cal.component(.weekday, from: shownMonth) // 1 = Sunday
        let leading = (weekday + 5) % 7
        let days = range.map { cal.date(byAdding: .day, value: $0 - 1, to: shownMonth)! }
        return Array(repeating: nil, count: leading) + days
    }

    private func shift(_ months: Int) {
        withAnimation(.easeInOut(duration: 0.2)) {
            month = cal.date(byAdding: .month, value: months, to: shownMonth)
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach([("blaga", ND.C.mild), ("srednja", ND.C.cobalt), ("jaka", ND.C.ice)], id: \.0) { item in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 4).fill(item.1).frame(width: 14, height: 14)
                    Text(item.0).font(ND.F.body(13, .semibold, relativeTo: .caption)).foregroundStyle(ND.C.text)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Day card

    @ViewBuilder
    private var dayCard: some View {
        let dayAttacks = filtered.filter { cal.isDate($0.date, inSameDayAs: selectedDay) }.sorted { $0.date < $1.date }
        if dayAttacks.isEmpty {
            Text("\(dayLabel(selectedDay)): nema zapisa")
                .font(ND.F.body(16, .semibold))
                .foregroundStyle(ND.C.text)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 20).fill(ND.C.surface))
        } else {
            ForEach(dayAttacks) { a in
                Button { path.append(.attack(a.id)) } label: {
                    AttackRow(title: a.type.title, intensity: a.intensity, meta: meta(a))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func dayLabel(_ day: Date) -> String {
        cal.isDate(day, inSameDayAs: app.now) ? "Danas" : Fmt.dayMonth(day)
    }

    /// "Danas · 07:30 · Sumatriptan · 5 h"
    private func meta(_ a: Attack) -> String {
        var parts = [dayLabel(selectedDay), Fmt.time(a.date)]
        if let m = a.mainMedication { parts.append(Fmt.sentence(m.name)) }
        if let d = a.durationMinutes { parts.append(Fmt.duration(d)) }
        return parts.joined(separator: " · ")
    }
}
