import AppKit
import Combine
import Foundation

@MainActor
final class PathDropPadModel: ObservableObject {
    static let shared = PathDropPadModel()

    struct Entry: Codable, Identifiable, Hashable {
        let id: UUID
        let path: String
        let kind: EntryKind

        init(id: UUID = UUID(), path: String, kind: EntryKind) {
            self.id = id
            self.path = path
            self.kind = kind
        }
    }

    enum EntryKind: String, Codable {
        case file
        case folder
        case link
        case unknown

        var symbolName: String {
            switch self {
            case .file:
                return "doc"
            case .folder:
                return "folder"
            case .link:
                return "link"
            case .unknown:
                return "questionmark.square.dashed"
            }
        }
    }

    enum ActiveTab: String, Codable, CaseIterable, Identifiable {
        case paths
        case draft

        var id: String { rawValue }

        var title: String {
            switch self {
            case .paths:
                return "Path Pad"
            case .draft:
                return "Jot Spot"
            }
        }

        var symbolName: String {
            switch self {
            case .paths:
                return "paperclip"
            case .draft:
                return "note.text"
            }
        }

        var glyph: String {
            switch self {
            case .paths:
                return "🖇"
            case .draft:
                return "🗒"
            }
        }
    }

    enum MenuBarIconState {
        case empty
        case collected
        case drafting

        var symbolName: String {
            switch self {
            case .empty:
                return "paperclip"
            case .collected:
                return "link"
            case .drafting:
                return "note.text"
            }
        }

        var glyph: String {
            switch self {
            case .empty:
                return "📎"
            case .collected:
                return "🖇"
            case .drafting:
                return "🗒"
            }
        }
    }

    enum CopyFormat: String, CaseIterable, Identifiable {
        case plainText
        case markdown
        case redditMarkdown

        var id: String { rawValue }

        var title: String {
            switch self {
            case .plainText:
                return "Plain Text"
            case .markdown:
                return "Markdown"
            case .redditMarkdown:
                return "Reddit Markdown"
            }
        }
    }

    private struct PersistedState: Codable {
        var entries: [Entry]
        var noteText: String
    }

    @Published var entries: [Entry] = []
    @Published var noteText = "" {
        didSet {
            guard noteText != oldValue else { return }
            save()
        }
    }
    @Published var activeTab: ActiveTab = .paths {
        didSet {
            guard activeTab != oldValue else { return }
            save()
        }
    }
    @Published var dropTargetActive = false
    @Published var statusMessage = "Drop files or folders here."
    @Published var lastSavedNoteTitle: String?

    private let fileManager = FileManager.default
    private let saveURL: URL

    init() {
        self.saveURL = Self.makeSaveURL(fileManager: fileManager)
        load()
    }

    var pathList: String {
        entries.map(\.path).joined(separator: "\n")
    }

    var trimmedNoteText: String {
        noteText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasPaths: Bool {
        !entries.isEmpty
    }

    var hasDraftText: Bool {
        !trimmedNoteText.isEmpty
    }

    var combinedExportHTML: String {
        makeHTMLExport()
    }

    var canExport: Bool {
        hasPaths || hasDraftText
    }

    var menuBarIconState: MenuBarIconState {
        switch activeTab {
        case .draft:
            return .drafting
        case .paths:
            return hasPaths ? .collected : .empty
        }
    }

    var itemCountSummary: String {
        let files = entries.filter { $0.kind == .file }.count
        let folders = entries.filter { $0.kind == .folder }.count
        let total = entries.count
        let hasNote = !trimmedNoteText.isEmpty

        if total == 0 && !hasNote {
            return "No paths yet"
        }

        var parts: [String] = []
        if total > 0 {
            parts.append("\(total) item" + (total == 1 ? "" : "s"))
            parts.append("\(files) file" + (files == 1 ? "" : "s"))
            parts.append("\(folders) folder" + (folders == 1 ? "" : "s"))
        }
        if hasNote {
            parts.append("draft text")
        }
        return parts.joined(separator: " • ")
    }

    func appendDroppedURLs(_ urls: [URL]) {
        appendIncomingURLs(urls)
    }

    func appendIncomingURLs(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let newEntries = urls.map { url in
            if url.isFileURL {
                return Entry(path: url.path, kind: classify(url))
            }
            return Entry(path: url.absoluteString, kind: .link)
        }
        entries.append(contentsOf: newEntries)
        statusMessage = "Added \(newEntries.count) item" + (newEntries.count == 1 ? "" : "s") + "."
        save()
    }

    func appendPastedString(_ string: String) {
        let lines = string
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else { return }

        let parsedURLs = lines.compactMap(parsePastedURL)
        let nonURLLines = lines.filter { parsePastedURL($0) == nil }

        if !parsedURLs.isEmpty {
            appendIncomingURLs(parsedURLs)
        }

        if !nonURLLines.isEmpty {
            let textToAppend = nonURLLines.joined(separator: "\n")
            if trimmedNoteText.isEmpty {
                noteText = textToAppend
            } else {
                noteText += "\n" + textToAppend
            }
            statusMessage = parsedURLs.isEmpty ? "Pasted text into Jot Spot." : "Added links and kept the rest in Jot Spot."
        }
    }

    func appendFinderSelection() -> Bool {
        let source = """
        tell application "Finder"
            set selectedItems to selection
            if (count of selectedItems) is 0 then return ""
            set outputLines to {}
            repeat with anItem in selectedItems
                set end of outputLines to POSIX path of (anItem as alias)
            end repeat
            return outputLines as string
        end tell
        """

        guard let output = runAppleScript(source), !output.isEmpty else {
            statusMessage = "No Finder selection found."
            return false
        }

        let urls = output
            .split(whereSeparator: { $0 == "\n" || $0 == "," })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { URL(fileURLWithPath: $0) }

        guard !urls.isEmpty else {
            statusMessage = "No Finder selection found."
            return false
        }

        appendIncomingURLs(urls)
        return true
    }

    func appendLinksFromFrontBrowserSelection() -> Bool {
        guard let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else {
            statusMessage = "No front browser found."
            return false
        }

        let script: String?
        switch bundleID {
        case "com.apple.Safari":
            script = safariLinkSelectionScript
        case "com.google.Chrome",
             "company.thebrowser.Browser",
             "com.brave.Browser",
             "com.microsoft.edgemac",
             "com.vivaldi.Vivaldi",
             "com.operasoftware.Opera",
             "com.operasoftware.OperaGX":
            script = chromiumLinkSelectionScript(bundleID: bundleID)
        default:
            script = nil
        }

        guard let script else {
            statusMessage = "Front app is not a supported browser."
            return false
        }

        guard let output = runAppleScript(script), !output.isEmpty else {
            statusMessage = "No selected links found in the front browser."
            return false
        }

        appendPastedString(output)
        return true
    }

    func appendLaunchArgumentsIfNeeded() {
        let launchURLs: [URL] = CommandLine.arguments.dropFirst().compactMap { argument -> URL? in
            let expanded = (argument as NSString).expandingTildeInPath
            guard fileManager.fileExists(atPath: expanded) else { return nil }
            return URL(fileURLWithPath: expanded)
        }
        guard !launchURLs.isEmpty else { return }
        appendIncomingURLs(launchURLs)
    }

    func clearAll() {
        entries.removeAll()
        noteText = ""
        statusMessage = "Cleared all paths and text."
        save()
    }

    func clearPaths() {
        entries.removeAll()
        statusMessage = "Cleared all paths."
        save()
    }

    func clearNoteText() {
        noteText = ""
        statusMessage = "Cleared draft text."
    }

    func setStatus(_ message: String) {
        statusMessage = message
    }

    func remove(_ entry: Entry) {
        entries.removeAll { $0.id == entry.id }
        statusMessage = "Removed 1 item."
        save()
    }

    func copyToClipboard(as format: CopyFormat) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let text = exportText(for: format)
        pasteboard.setString(text, forType: .string)
        if format == .plainText, let htmlData = combinedExportHTML.data(using: .utf8) {
            pasteboard.setData(htmlData, forType: .html)
        }
        statusMessage = "Copied as \(format.title)."
    }

    func saveToNotes() {
        let noteTitle = makeNoteTitle()
        let noteBody = combinedExportHTML
        let escapedTitle = appleScriptEscaped(noteTitle)
        let escapedBody = appleScriptEscaped(noteBody)

        let source = """
        tell application "Notes"
            activate
            if not (exists default account) then error "No Notes account is available."
            tell default account
                if not (exists folder "Notes") then
                    make new folder with properties {name:"Notes"}
                end if
                tell folder "Notes"
                    make new note with properties {name:"\(escapedTitle)", body:"\(escapedBody)"}
                end tell
            end tell
        end tell
        """

        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            statusMessage = "Could not create the Notes script."
            return
        }

        script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Unknown Notes error."
            statusMessage = "Notes export failed: \(message)"
            return
        }

        lastSavedNoteTitle = noteTitle
        statusMessage = "Saved to Notes as “\(noteTitle)”."
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL) else { return }
        guard let state = try? JSONDecoder().decode(PersistedState.self, from: data) else { return }
        entries = state.entries
        noteText = state.noteText
        activeTab = .paths
        if entries.isEmpty && trimmedNoteText.isEmpty {
            statusMessage = "Drop files or folders here."
        } else {
            statusMessage = "Restored your saved draft."
        }
    }

    private func save() {
        let state = PersistedState(entries: entries, noteText: noteText)
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? fileManager.createDirectory(at: saveURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: saveURL, options: .atomic)
    }

    private func classify(_ url: URL) -> EntryKind {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
        if values?.isDirectory == true {
            return .folder
        }
        if values?.isDirectory == false {
            return .file
        }
        return .unknown
    }

    private func parsePastedURL(_ string: String) -> URL? {
        guard let url = URL(string: string) else { return nil }
        guard let scheme = url.scheme?.lowercased(), ["http", "https", "file"].contains(scheme) else { return nil }
        return url
    }

    private func runAppleScript(_ source: String) -> String? {
        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let descriptor = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Unknown AppleScript error."
            statusMessage = message
            return nil
        }
        return descriptor.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var selectedLinksJavaScript: String {
        """
        (function() {
            var s = window.getSelection();
            if (!s || !s.rangeCount) return '';
            var r = s.getRangeAt(0);
            var c = r.cloneContents();
            var links = [];
            c.querySelectorAll('a').forEach(function(a) {
                if (a.href) links.push(a.href);
            });
            return links.join('\\n');
        })();
        """
    }

    private var safariLinkSelectionScript: String {
        let js = selectedLinksJavaScript.replacingOccurrences(of: "\"", with: "\\\"")
        return """
        tell application id "com.apple.Safari"
            if not (exists front document) then return ""
            return do JavaScript "\(js)" in front document
        end tell
        """
    }

    private func chromiumLinkSelectionScript(bundleID: String) -> String {
        let js = selectedLinksJavaScript.replacingOccurrences(of: "\"", with: "\\\"")
        return """
        tell application id "\(bundleID)"
            if not (exists front window) then return ""
            return execute active tab of front window javascript "\(js)"
        end tell
        """
    }

    private func exportText(for format: CopyFormat) -> String {
        switch format {
        case .plainText:
            return makePlainTextExport()
        case .markdown:
            return makeMarkdownExport(linkStyle: .inlineMarkdown)
        case .redditMarkdown:
            return makeMarkdownExport(linkStyle: .redditBare)
        }
    }

    private func makePlainTextExport() -> String {
        let references = referencedEntries()

        if hasDraftText && !references.isEmpty {
            let body = replaceReferenceTokensInPlainText(trimmedNoteText, references: references)
            let refs = makePlainTextReferences(for: references)
            return [body, refs].joined(separator: "\n\n")
        }

        if hasDraftText && hasPaths {
            let numberedPaths = makePlainTextReferences(for: enumeratedEntries())
            return [trimmedNoteText, numberedPaths].joined(separator: "\n\n")
        }

        if hasDraftText {
            return trimmedNoteText
        }

        return makePlainTextReferences(for: enumeratedEntries())
    }

    private enum LinkStyle {
        case inlineMarkdown
        case redditBare
    }

    private func makeMarkdownExport(linkStyle: LinkStyle) -> String {
        let references = referencedEntries()

        if hasDraftText && !references.isEmpty {
            let body = replaceReferenceTokensInMarkdown(trimmedNoteText, references: references)
            let refs = makeMarkdownReferences(for: references, linkStyle: linkStyle)
            return [body, refs].joined(separator: "\n\n")
        }

        if hasDraftText && hasPaths {
            let numberedPaths = makeMarkdownReferences(for: enumeratedEntries(), linkStyle: linkStyle)
            return [trimmedNoteText, numberedPaths].joined(separator: "\n\n")
        }

        if hasDraftText {
            return trimmedNoteText
        }

        return makeMarkdownReferences(for: enumeratedEntries(), linkStyle: linkStyle)
    }

    private func makeHTMLExport() -> String {
        let references = referencedEntries()

        if hasDraftText && !references.isEmpty {
            let draftHTML = replaceReferenceTokensInHTML(trimmedNoteText, references: references)
            let refsHTML = makeHTMLReferences(for: references)
            return """
            <html>
            <body>
            <h1>Agent Info Draft</h1>
            <p>\(escapeHTML(itemCountSummary))</p>
            <p>\(draftHTML)</p>
            \(refsHTML)
            </body>
            </html>
            """
        }

        let noteSection: String
        if hasDraftText {
            let escapedNote = escapeHTML(trimmedNoteText)
                .replacingOccurrences(of: "\n", with: "<br/>")
            noteSection = "<h2>Draft</h2><p>\(escapedNote)</p>"
        } else {
            noteSection = ""
        }

        let pathSection: String
        if hasPaths {
            pathSection = makeHTMLReferences(for: enumeratedEntries(), title: "Paths")
        } else {
            pathSection = ""
        }

        return """
        <html>
        <body>
        <h1>Agent Info Draft</h1>
        <p>\(escapeHTML(itemCountSummary))</p>
        \(noteSection)
        \(pathSection)
        </body>
        </html>
        """
    }

    private func makeNoteTitle() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        return "Agent Info Paths \(formatter.string(from: Date()))"
    }

    private func appleScriptEscaped(_ string: String) -> String {
        string
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    private func escapeHTML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private func referencedEntries() -> [(index: Int, entry: Entry)] {
        let requestedIndices = extractReferenceIndices(from: trimmedNoteText)
        var seen: Set<Int> = []

        return requestedIndices.compactMap { referenceIndex in
            guard referenceIndex >= 1, referenceIndex <= entries.count else { return nil }
            guard seen.insert(referenceIndex).inserted else { return nil }
            return (index: referenceIndex, entry: entries[referenceIndex - 1])
        }
    }

    private func enumeratedEntries() -> [(index: Int, entry: Entry)] {
        entries.enumerated().map { offset, entry in
            (index: offset + 1, entry: entry)
        }
    }

    private func extractReferenceIndices(from text: String) -> [Int] {
        let pattern = #"\[\[(\d+)\]\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)

        return regex.matches(in: text, range: range).compactMap { match in
            guard let captureRange = Range(match.range(at: 1), in: text) else { return nil }
            return Int(text[captureRange])
        }
    }

    private func replaceReferenceTokensInPlainText(_ text: String, references: [(index: Int, entry: Entry)]) -> String {
        var output = text
        for reference in references {
            output = output.replacingOccurrences(of: "[[\(reference.index)]]", with: "[\(reference.index)]")
        }
        return output
    }

    private func replaceReferenceTokensInMarkdown(_ text: String, references: [(index: Int, entry: Entry)]) -> String {
        replaceReferenceTokensInPlainText(text, references: references)
    }

    private func replaceReferenceTokensInHTML(_ text: String, references: [(index: Int, entry: Entry)]) -> String {
        var output = escapeHTML(text).replacingOccurrences(of: "\n", with: "<br/>")
        for reference in references {
            let replacement = "<sup><a href=\"#ref-\(reference.index)\">[\(reference.index)]</a></sup>"
            output = output.replacingOccurrences(of: "[[\(reference.index)]]", with: replacement)
        }
        return output
    }

    private func makePlainTextReferences(for references: [(index: Int, entry: Entry)]) -> String {
        let lines = references.map { "[\($0.index)] \($0.entry.path)" }
        return (hasDraftText ? "References\n" : "") + lines.joined(separator: "\n")
    }

    private func makeMarkdownReferences(for references: [(index: Int, entry: Entry)], linkStyle: LinkStyle) -> String {
        let lines = references.map { reference in
            let urlText = reference.entry.path
            switch linkStyle {
            case .inlineMarkdown:
                return "\(reference.index). [\(urlText)](\(urlText))"
            case .redditBare:
                return "\(reference.index). \(urlText)"
            }
        }
        return (hasDraftText ? "References\n\n" : "") + lines.joined(separator: "\n")
    }

    private func makeHTMLReferences(for references: [(index: Int, entry: Entry)], title: String = "References") -> String {
        let items = references.map { reference in
            "<li id=\"ref-\(reference.index)\"><code>[\(reference.index)] \(escapeHTML(reference.entry.path))</code></li>"
        }.joined()
        return "<h2>\(title)</h2><ol>\(items)</ol>"
    }

    private static func makeSaveURL(fileManager: FileManager) -> URL {
        let baseDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        return baseDirectory
            .appendingPathComponent("PathDropPad", isDirectory: true)
            .appendingPathComponent("paths.json", isDirectory: false)
    }
}
