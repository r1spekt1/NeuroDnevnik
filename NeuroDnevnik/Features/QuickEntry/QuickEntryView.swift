import SwiftUI

/// Full-screen quick entry: hold/tap to talk, live transcript, or type instead.
struct QuickEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @State private var vm = QuickEntryViewModel()
    @FocusState private var editorFocused: Bool

    var body: some View {
        NavigationStack {
            content
                .navigationDestination(isPresented: $vm.showConfirm) {
                    if let result = vm.result {
                        ConfirmView(draft: result.draft, source: result.source, transcript: vm.transcript,
                                    onSaved: { app.showToast("Zapis sačuvan"); dismiss() })
                            .toolbar(.hidden, for: .navigationBar)
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
        }
        .task { await vm.startRecording() }
        .onChange(of: vm.mode) { _, mode in editorFocused = mode == .typing }
        .onChange(of: vm.showConfirm) { _, shown in
            // Back from Confirm (chevron, edge swipe or "Ponovo"): record again.
            if !shown && vm.mode == .processing {
                vm.reset()
                Task { await vm.startRecording() }
            }
        }
        .onDisappear { vm.cancel() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                BackButton(systemName: "chevron.down") { vm.cancel(); dismiss() }
                Spacer()
                if vm.mode == .recording && vm.speech.isOnDevice {
                    Chip(title: "Bez interneta", tint: ND.C.jade)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(subtitle)
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
                if vm.showsTimer {
                    Text(timerText)
                        .font(ND.F.display(120))
                        .foregroundStyle(ND.C.text)
                        .monospacedDigit()
                        .padding(.vertical, -26)
                        .padding(.top, 8)
                        .accessibilityLabel("Vrijeme snimanja \(Int(vm.elapsed)) sekundi")
                }
            }
            if vm.showsTimer { Waveform(bars: vm.bars, count: QuickEntryViewModel.barCount) }
            transcriptCard
            if let notice = vm.notice {
                Text(notice).font(ND.F.body(13)).foregroundStyle(ND.C.muted)
            }
            Spacer(minLength: 0)
            bottomControls
        }
        .padding(.horizontal, ND.S.screenH)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ND.C.bg.ignoresSafeArea())
    }

    private var subtitle: String {
        switch vm.mode {
        case .recording: "Brzi unos · snimam"
        case .typing: "Brzi unos · kucam"
        case .processing: "Brzi unos · obrađujem"
        }
    }

    private var timerText: String {
        let s = Int(vm.elapsed)
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }

    @ViewBuilder
    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(vm.showsTimer ? "TRANSKRIPT UŽIVO" : "TVOJ UNOS")
                .font(ND.F.body(11, .bold, relativeTo: .caption2))
                .tracking(0.8)
                .foregroundStyle(ND.C.ice)
            if vm.mode == .typing {
                ZStack(alignment: .topLeading) {
                    if vm.typedText.isEmpty {
                        Text("Npr. „Migrena od jutros, jačina šest, popila sam ibuprofen.“")
                            .font(ND.F.body(20)).foregroundStyle(ND.C.muted)
                            .padding(.top, 8).padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $vm.typedText)
                        .font(ND.F.body(20))
                        .foregroundStyle(ND.C.text)
                        .scrollContentBackground(.hidden)
                        .focused($editorFocused)
                        .frame(minHeight: 140, maxHeight: 240)
                }
            } else {
                LiveTranscript(text: vm.liveText, active: vm.mode == .recording)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.surface))
    }

    @ViewBuilder
    private var bottomControls: some View {
        switch vm.mode {
        case .recording:
            VStack(spacing: 14) {
                ZStack {
                    Button { Task { await vm.finishRecording(now: app.now) } } label: { StopButton() }
                        .buttonStyle(PressScaleStyle())
                        .accessibilityLabel("Završi snimanje")
                    HStack {
                        Spacer()
                        Button { vm.switchToTyping() } label: {
                            Image(systemName: "keyboard")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(ND.C.text)
                                .frame(width: 48, height: 48)
                                .background(Circle().fill(ND.C.surface))
                        }
                        .accessibilityLabel("Ukucaj umjesto govora")
                    }
                }
                Text("Dodirni kad završiš")
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
            }
            .frame(maxWidth: .infinity)
        case .typing:
            HStack(spacing: 8) {
                Button { vm.typedText = MockSpeechService.demoSentence } label: { Chip(title: "Primjer") }
                Button { vm.notice = nil; Task { await vm.startRecording() } } label: { Chip(title: "Govori") }
                Spacer()
                Button { Task { await vm.submitTyped(now: app.now) } } label: { Chip(title: "Gotovo", active: true) }
                    .disabled(vm.typedText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .buttonStyle(.plain)
        case .processing:
            HStack {
                Spacer()
                ProgressView().tint(ND.C.ice)
                Text("Pravim zapis…").font(ND.F.body(15)).foregroundStyle(ND.C.muted)
                Spacer()
            }
            .frame(height: 96)
        }
    }
}

/// White stop button with cobalt rings (mockup .stop).
private struct StopButton: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(ND.C.cobalt)
            .frame(width: 30, height: 30)
            .frame(width: 96, height: 96)
            .background(Circle().fill(.white))
            .background(Circle().fill(ND.C.cobalt.opacity(0.35)).padding(-12))
            .background(Circle().fill(ND.C.cobalt.opacity(0.15)).padding(-26))
            .padding(26)
    }
}

/// 30 bars, 6 pt wide with 6 pt gaps; spoken part ice, the rest `line`.
struct Waveform: View {
    let bars: [CGFloat]
    let count: Int

    var body: some View {
        let shown = Array(bars.suffix(count))
        HStack(alignment: .center, spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                let level = i < shown.count ? shown[i] : nil
                Capsule()
                    .fill(level == nil ? ND.C.line : ND.C.ice)
                    .frame(width: 6, height: level.map { 10 + $0 * 56 } ?? 8)
            }
        }
        .frame(height: 70)
        .animation(.easeOut(duration: 0.15), value: bars.count)
        .accessibilityHidden(true)
    }
}

/// Transcript in quotes with a blinking ice cursor.
private struct LiveTranscript: View {
    let text: String
    let active: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let on = Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            (Text(text.isEmpty ? "„" : "„\(text)")
                + Text("|").foregroundStyle(ND.C.ice.opacity(active && on ? 1 : 0)))
                .font(ND.F.body(20))
                .lineSpacing(8)
                .foregroundStyle(ND.C.text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityLabel(text.isEmpty ? "Čekam govor" : text)
    }
}
