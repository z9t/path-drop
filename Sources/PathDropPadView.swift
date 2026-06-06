import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PathDropPadView: View {
    @ObservedObject var model: PathDropPadModel
    var compactMode = false
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var focusedField: FocusField?
    @State private var highlightedMicTarget: MicTarget?
    @State private var showingInfo = false
    @State private var selectedCopyFormat: PathDropPadModel.CopyFormat = .plainText
    @State private var feedbackSymbol: String?

    private enum FocusField: Hashable {
        case mainJot
    }

    private enum MicTarget {
        case mainJot
    }

    var body: some View {
        VStack(spacing: 18) {
            topBar
            activeTabPanel
            footer
        }
        .padding(compactMode ? 16 : 24)
        .background(background)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            infoButton

            Spacer(minLength: 0)

            Picker("Tabs", selection: $model.activeTab) {
                ForEach(PathDropPadModel.ActiveTab.allCases) { tab in
                    Text("\(tab.glyph) \(tab.title)").tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: compactMode ? 220 : 260)
            .help("Switch between Path Pad and Jot Spot")

            Spacer(minLength: 0)

            copyFormatToggle
        }
    }

    @ViewBuilder
    private var activeTabPanel: some View {
        switch model.activeTab {
        case .paths:
            VStack(spacing: 18) {
                pathListPanel(compact: true)
                dropZone(compact: true)
            }
        case .draft:
            VStack(spacing: 18) {
                draftPanel
                if compactMode {
                    VStack(spacing: 18) {
                        compactPathPanel
                        dropZone(compact: true)
                    }
                } else {
                    HStack(alignment: .top, spacing: 18) {
                        compactPathPanel
                        dropZone(compact: true)
                    }
                }
            }
        }
    }

    private func dropZone(compact: Bool = false) -> some View {
        VStack(spacing: 14) {
            Image(systemName: model.dropTargetActive ? "tray.and.arrow.down.fill" : "tray.and.arrow.down")
                .font(.system(size: compact ? 28 : 34, weight: .semibold))
                .foregroundStyle(model.dropTargetActive ? Color.accentColor : .primary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: compact ? 120 : 140)
        .background {
            RoundedRectangle(cornerRadius: 24)
                .fill(model.dropTargetActive ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
                .overlay {
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
                        .foregroundStyle(model.dropTargetActive ? Color.accentColor : Color.secondary.opacity(0.45))
                }
        }
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $model.dropTargetActive, perform: handleDrop(providers:))
    }

    private var draftPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Jot Spot")
                    .font(.headline)
                Spacer()
                pasteButton
                micButton(target: .mainJot, helpText: "Start dictation in Jot Spot")
                clearTextButton
            }

            TextEditor(text: $model.noteText)
                .font(.system(.body, design: .rounded))
                .scrollContentBackground(.hidden)
                .focused($focusedField, equals: .mainJot)
                .padding(10)
                .frame(minHeight: compactMode ? 260 : 360)
                .background {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(editorFill)
                        .overlay {
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(panelBorder, lineWidth: 1)
                        }
                }
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(panelFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 22)
                        .strokeBorder(panelBorder, lineWidth: 1)
                }
        }
    }

    private var compactPathPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Path Pad")
                    .font(.headline)
                Spacer()
                infoGlyph("Use [[1]] style references")
            }
            if model.entries.isEmpty {
                Spacer(minLength: 0)
                Image(systemName: "paperclip")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(model.entries.enumerated()), id: \.element.id) { offset, entry in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("[[\(offset + 1)]]")
                                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(entry.path)
                                    .font(.system(.caption, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                .frame(maxHeight: compactMode ? 90 : 110)
            }
        }
        .frame(maxWidth: .infinity, minHeight: compactMode ? 140 : 180, alignment: .top)
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(panelFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 22)
                        .strokeBorder(panelBorder, lineWidth: 1)
                }
        }
    }

    private func pathListPanel(compact: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Collected Paths")
                    .font(.headline)
                Spacer()
                infoGlyph(referenceHint)
                if !model.entries.isEmpty {
                    clearPathsButton
                }
            }

            if model.entries.isEmpty {
                Image(systemName: "paperclip")
                    .font(.system(size: compact ? 26 : 30, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: compact ? 120 : 180)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(model.entries.enumerated()), id: \.element.id) { offset, entry in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(offset + 1)")
                                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24, alignment: .leading)
                                Image(systemName: entry.kind.symbolName)
                                    .foregroundStyle(.secondary)
                                Text(entry.path)
                                    .font(.system(compact ? .caption : .body, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .lineLimit(compact ? 2 : nil)
                                Button(role: .destructive) {
                                    model.remove(entry)
                                } label: {
                                    Image(systemName: "xmark.circle")
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                .frame(minHeight: compact ? 240 : 300, maxHeight: compact ? 420 : 520)
            }
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(panelFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 22)
                        .strokeBorder(panelBorder, lineWidth: 1)
                }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            actionButton(symbol: "xmark.circle", helpText: "Clear everything", role: .destructive) {
                model.clearAll()
                flashFeedback(symbol: "xmark.circle.fill")
            }
            .disabled(!model.canExport)

            actionButton(symbol: "note.text.badge.plus", helpText: "Save to Notes") {
                model.saveToNotes()
                flashFeedback(symbol: "checkmark.circle.fill")
            }
            .disabled(!model.canExport)

            actionButton(symbol: "doc.on.clipboard", helpText: "Copy using \(selectedCopyFormat.title)") {
                model.copyToClipboard(as: selectedCopyFormat)
                flashFeedback(symbol: "checkmark.circle.fill")
            }
            .disabled(!model.canExport)

            actionButton(symbol: "folder.badge.plus", helpText: "Add current Finder selection") {
                if model.appendFinderSelection() {
                    flashFeedback(symbol: "checkmark.circle.fill")
                } else {
                    flashFeedback(symbol: "exclamationmark.circle")
                }
            }

            actionButton(symbol: "link.badge.plus", helpText: "Add links from selected browser content") {
                if model.appendLinksFromFrontBrowserSelection() {
                    flashFeedback(symbol: "checkmark.circle.fill")
                } else {
                    flashFeedback(symbol: "exclamationmark.circle")
                }
            }

            if let feedbackSymbol {
                Image(systemName: feedbackSymbol)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .controlSize(.large)
    }

    private var referenceHint: String {
        guard !model.entries.isEmpty else { return "Use [[1]] codes" }
        return "\(model.entries.count) reference" + (model.entries.count == 1 ? "" : "s")
    }

    private func micButton(target: MicTarget, helpText: String) -> some View {
        Button {
            beginDictation(target: target)
        } label: {
            Image(systemName: "mic.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(highlightedMicTarget == target ? Color.red.opacity(0.85) : Color.primary)
                .frame(width: 30, height: 30)
                .background {
                    Circle()
                        .fill(highlightedMicTarget == target ? Color.red.opacity(0.12) : Color.secondary.opacity(0.08))
                }
                .overlay {
                    Circle()
                        .stroke(highlightedMicTarget == target ? Color.red.opacity(0.55) : Color.secondary.opacity(0.18), lineWidth: 1.5)
                }
        }
        .buttonStyle(.plain)
        .help(helpText)
        .accessibilityLabel(helpText)
    }

    private var pasteButton: some View {
        Button {
            pasteFromClipboard()
        } label: {
            Image(systemName: "arrow.down.circle")
                .font(.system(size: 13, weight: .semibold))
        }
        .buttonStyle(.plain)
        .help("Paste clipboard content into Path Pad or Jot Spot")
    }

    private var infoButton: some View {
        Button {
            showingInfo.toggle()
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 15, weight: .semibold))
        }
        .buttonStyle(.plain)
        .help("Show quick help")
        .popover(isPresented: $showingInfo, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Path Drop Pad")
                    .font(.headline)
                Text("Drop files, jot notes, then copy or save the combined draft.")
                Text("Use `[[1]]`, `[[2]]`, and similar codes to cite paths by number.")
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(width: 280)
        }
    }

    private var copyFormatToggle: some View {
        HStack(spacing: 6) {
            ForEach(PathDropPadModel.CopyFormat.allCases) { format in
                Button {
                    selectedCopyFormat = format
                } label: {
                    Text(copyGlyph(for: format))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .frame(width: 24, height: 24)
                        .background {
                            Circle()
                                .fill(selectedCopyFormat == format ? Color.accentColor.opacity(0.9) : Color.secondary.opacity(0.12))
                        }
                        .foregroundStyle(selectedCopyFormat == format ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .help(format.title)
            }
        }
        .help("Selected copy format: \(selectedCopyFormat.title)")
    }

    private var clearTextButton: some View {
        Group {
            if !model.trimmedNoteText.isEmpty {
                Button {
                    model.clearNoteText()
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .buttonStyle(.plain)
                .help("Clear jot text")
            }
        }
    }

    private var clearPathsButton: some View {
        Button {
            model.clearPaths()
        } label: {
            Image(systemName: "xmark.circle")
        }
        .buttonStyle(.plain)
        .help("Clear paths")
    }

    private func infoGlyph(_ helpText: String) -> some View {
        Image(systemName: "info.circle")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
            .help(helpText)
    }

    private func actionButton(
        symbol: String,
        helpText: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 36, height: 36)
                .background {
                    Circle()
                        .fill(Color.secondary.opacity(0.08))
                }
        }
        .buttonStyle(.plain)
        .help(helpText)
    }

    private func copyGlyph(for format: PathDropPadModel.CopyFormat) -> String {
        switch format {
        case .plainText:
            return "T"
        case .markdown:
            return "M"
        case .redditMarkdown:
            return "R"
        }
    }

    private var background: some View {
        LinearGradient(
            colors: backgroundColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var backgroundColors: [Color] {
        if colorScheme == .dark {
            return [
                Color(red: 0.10, green: 0.11, blue: 0.12),
                Color(red: 0.08, green: 0.13, blue: 0.16)
            ]
        }

        return [
            Color(red: 0.97, green: 0.97, blue: 0.93),
            Color(red: 0.91, green: 0.95, blue: 0.97)
        ]
    }

    private var panelFill: Color {
        if colorScheme == .dark {
            return Color(nsColor: .controlBackgroundColor).opacity(0.92)
        }
        return Color(nsColor: .windowBackgroundColor).opacity(0.9)
    }

    private var editorFill: Color {
        if colorScheme == .dark {
            return Color.white.opacity(0.05)
        }
        return Color.white.opacity(0.72)
    }

    private var panelBorder: Color {
        if colorScheme == .dark {
            return Color.white.opacity(0.09)
        }
        return Color.secondary.opacity(0.15)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let identifier = UTType.fileURL.identifier
        let group = DispatchGroup()
        var orderedURLs = Array<URL?>(repeating: nil, count: providers.count)

        for (index, provider) in providers.enumerated() {
            guard provider.hasItemConformingToTypeIdentifier(identifier) else { continue }
            group.enter()
            provider.loadDataRepresentation(forTypeIdentifier: identifier) { data, _ in
                defer { group.leave() }
                guard let data, let pathString = String(data: data, encoding: .utf8) else { return }
                let trimmed = pathString.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let url = URL(string: trimmed) else { return }
                orderedURLs[index] = url
            }
        }

        group.notify(queue: .main) {
            let urls = orderedURLs.compactMap { $0 }
            model.appendDroppedURLs(urls)
        }

        return true
    }

    private func beginDictation(target: MicTarget) {
        if highlightedMicTarget == target {
            _ = stopSystemDictation()
            highlightedMicTarget = nil
            return
        }

        highlightedMicTarget = target
        focusedField = .mainJot

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            _ = triggerSystemDictation()
        }
    }

    private func triggerSystemDictation() -> Bool {
        let selector = Selector(("startDictation:"))
        if let firstResponder = NSApp.keyWindow?.firstResponder,
           firstResponder.tryToPerform(selector, with: nil) {
            return true
        }
        return NSApp.sendAction(selector, to: nil, from: nil)
    }

    private func stopSystemDictation() -> Bool {
        let selector = Selector(("stopDictation:"))
        if let firstResponder = NSApp.keyWindow?.firstResponder,
           firstResponder.tryToPerform(selector, with: nil) {
            return true
        }
        return NSApp.sendAction(selector, to: nil, from: nil)
    }

    private func pasteFromClipboard() {
        let pasteboard = NSPasteboard.general

        if let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL], !urls.isEmpty {
            model.appendIncomingURLs(urls)
            flashFeedback(symbol: "checkmark.circle.fill")
            return
        }

        if let string = pasteboard.string(forType: .string), !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            model.appendPastedString(string)
            flashFeedback(symbol: "checkmark.circle.fill")
            return
        }

        flashFeedback(symbol: "exclamationmark.circle")
    }

    private func flashFeedback(symbol: String) {
        feedbackSymbol = symbol
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if feedbackSymbol == symbol {
                feedbackSymbol = nil
            }
        }
    }
}
