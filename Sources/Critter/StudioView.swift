import CritterCore
import SwiftUI

struct StudioView: View {
    @ObservedObject var studio: Studio

    var body: some View {
        HStack(spacing: 0) {
            Shelf(studio: studio).frame(width: 176)
            Divider()
            Group {
                if let entry = studio.entry { Bench(studio: studio, entry: entry).id(entry.id) } else { Welcome() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            Conversation(studio: studio).frame(width: 310)
        }
        .frame(minWidth: 820, minHeight: 560)
        .alert("Something went wrong", isPresented: Binding(get: { studio.problem != nil }, set: { if !$0 { studio.problem = nil } })) {
            Button("OK") {}
        } message: { Text(studio.problem ?? "") }
    }
}

/// Everything you and Claude have made.
private struct Shelf: View {
    @ObservedObject var studio: Studio

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                Button { studio.picked = nil } label: {
                    Label("New Critter", systemImage: "plus").padding(.vertical, 6).padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Color.accentColor.opacity(studio.picked == nil ? 0.2 : 0)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                section("Drafts", studio.entries.filter { !$0.isMine })
                section("Your critters", studio.entries.filter(\.isMine))
            }
            .padding(8)
        }
        .background(Color.primary.opacity(0.03))
    }

    @ViewBuilder private func section(_ title: String, _ entries: [StudioFolder.Entry]) -> some View {
        if !entries.isEmpty {
            Text(title).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 8).padding(.top, 12)
            ForEach(entries) { row($0) }
        }
    }

    private func row(_ entry: StudioFolder.Entry) -> some View {
        Button { studio.picked = entry.id } label: {
            HStack(spacing: 8) {
                if let design = entry.design {
                    CritterView(design: design)
                } else {
                    Image(systemName: "exclamationmark.triangle").frame(width: CritterView.size.width, height: CritterView.size.height)
                }
                Text(entry.title).lineLimit(2)
            }
            .padding(.vertical, 5).padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.accentColor.opacity(entry.id == studio.picked ? 0.2 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(entry.id == studio.picked ? .isSelected : [])
        .contextMenu { Button("Move to Trash") { studio.remove(entry) } }
    }
}

private extension StudioFolder.Entry {
    /// "Otter B" for `drafts/otter-b.json`.
    var title: String {
        let name = design?.name ?? stem
        return isMine || design == nil || StudioFolder.family(stem) == stem ? name : "\(name) \(stem.suffix(1).uppercased())"
    }
}

private struct Welcome: View {
    private static let cast: [Design] = [.duck, .hedgehog, .cactus]

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .bottom, spacing: 18) { ForEach(Self.cast) { Acting(design: $0, scale: 2) } }
            Text("Make your own critter").font(.title2.weight(.semibold))
            Text("Say what you'd like in the box on the right. Claude draws a few versions, they appear here, and you keep talking until it's yours.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).frame(maxWidth: 320)
        }
        .padding(24)
    }
}

/// A critter playing its act over and over.
private struct Acting: View {
    let design: Design
    let scale: CGFloat
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.05, paused: still)) { tick in
            CritterView(design: design, pose: still ? .waiting : .acting(max(0, tick.date.timeIntervalSince(start))), scale: scale)
        }
    }
}

/// One version, big and at its real size, with what the critter can be asked to do.
private struct Bench: View {
    enum Scene: String, CaseIterable { case peek = "Hiding", question = "Question", finished = "Finished", failed = "Error", asleep = "Asleep"
        var state: ChatState? {
            switch self {
            case .question: .needsYou
            case .finished: .finished
            case .failed: .failed
            case .peek, .asleep: nil
            }
        }
    }

    @ObservedObject var studio: Studio
    let entry: StudioFolder.Entry
    @State private var scene = Scene.question
    @AppStorage("studioIsDark") private var isDark = false

    var body: some View {
        switch entry.file {
        case .success(let made): bench(made)
        case .failure(let problem):
            ContentUnavailableView {
                Label("\(entry.stem) can't be shown yet", systemImage: "exclamationmark.triangle")
            } description: { Text(problem.localizedDescription) }
        }
    }

    private func bench(_ made: DesignFile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.title2.weight(.semibold))
                if !made.note.isEmpty { Text(made.note).foregroundStyle(.secondary) }
            }
            Acting(design: made.design, scale: 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(paper, in: RoundedRectangle(cornerRadius: 10))
            window(made.design)
            Picker("Show it", selection: $scene) { ForEach(Scene.allCases, id: \.self) { Text($0.rawValue) } }
                .pickerStyle(.segmented).labelsHidden()
            HStack {
                Toggle("Dark", isOn: $isDark)
                Spacer()
                Button("Use This Critter") { studio.useCritter() }.buttonStyle(.borderedProminent)
            }
        }
        .padding(18)
    }

    private var paper: Color { Color(hex: isDark ? 0x262624 : 0xFAF9F5) }

    /// The corner of a chat window, with the critter at its real size.
    private func window(_ design: Design) -> some View {
        SampleChatView(lines: [.you("Where should we eat on Saturday?"), .claude("Three places near the station have a table for four at seven. The noodle bar is closest.")], size: 11)
        .padding(.leading, 16).padding(.trailing, 84).padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
        .overlay(alignment: .trailing) {
            Caller(design: design, pace: design.pace, acts: true, count: scene.state == nil ? 0 : 1, colour: scene.state.map(Palette.color) ?? .clear,
                   spot: scene == .peek ? .peeking : .out, side: .right, isDozing: scene == .asleep)
                .padding(.trailing, LookoutView.border)
        }
        .background(paper)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .environment(\.colorScheme, isDark ? .dark : .light)
    }
}

private struct Conversation: View {
    @ObservedObject var studio: Studio
    @FocusState private var isWriting: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(studio.messages.enumerated()), id: \.offset) { index, message in bubble(message).id(index) }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: studio.messages.count, initial: true) { _, count in reader.scrollTo(count - 1, anchor: .bottom) }
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                status
                TextField(hint, text: $studio.words, axis: .vertical)
                    .textFieldStyle(.plain).lineLimit(2...6).focused($isWriting)
                    .onKeyPress(keys: [.return], phases: .down) { press in
                        if press.modifiers.contains(.shift) { return .ignored }
                        studio.send()
                        return .handled
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 9).strokeBorder(.primary.opacity(0.18)))
                Button("Send") { studio.send() }
                    .disabled(studio.words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(12)
        }
        .onAppear { isWriting = true }
    }

    private var hint: String {
        studio.entry.map { "What would you change about \($0.title)?" } ?? "A sleepy otter that cracks open a shell…"
    }

    private var status: some View {
        let (text, colour): (String, Color) = if studio.openedClaude != nil {
            ("Press Return in Claude to start", .orange)
        } else {
            switch studio.claude {
            case .listening: ("Claude is listening", .green)
            case .working: ("Claude is working on it", .orange)
            case .away: ("Send opens Claude with your idea", .secondary)
            }
        }
        return HStack(spacing: 6) {
            Circle().fill(colour).frame(width: 7, height: 7)
            Text(text).foregroundStyle(.secondary)
            Spacer()
            wayOut
        }
        .font(.caption)
    }

    /// Only there when Claude may not be: it didn't open, or its chat was closed before it answered.
    @ViewBuilder private var wayOut: some View {
        if studio.openedClaude != nil {
            Button("Copy Prompt") { studio.copyPrompt() }.buttonStyle(.link).help("Paste it into Claude Code if Claude didn't open")
        } else if studio.claude == .working {
            Button("New Chat") { studio.openClaude() }.buttonStyle(.link).help("Carry on in a new chat if you closed the last one")
        }
    }

    @ViewBuilder private func bubble(_ message: StudioFolder.Message) -> some View {
        switch message.from {
        case .you:
            VStack(alignment: .trailing, spacing: 2) {
                Text(message.text).textSelection(.enabled)
                if let about = message.about.flatMap({ id in studio.entries.first { $0.id == id } }) {
                    Text(about.title).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 11).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(.primary.opacity(0.07)))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 30)
        case .claude: Text(message.text).textSelection(.enabled)
        }
    }
}
