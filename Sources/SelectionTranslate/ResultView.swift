import AppKit
import SwiftUI
import Translation

private let target = Locale.Language(identifier: "zh-Hans")

private func availableCodes() async -> [String] {
    await LanguageAvailability().supportedLanguages.map { $0.minimalIdentifier }
}

struct ResultView: View {
    let original: String
    let openSettings: () -> Void
    @State private var source: String
    @State private var languages: [String] = []
    @State private var output = ""
    @State private var issue = ""
    @State private var working = true
    @State private var copied = false
    @State private var attempt = UUID()
    @State private var progress = ""

    init(_ text: String, openSettings: @escaping () -> Void) {
        self.openSettings = openSettings
        original = text
        _source = State(initialValue: Passage.language(text))
    }

    func name(_ id: String) -> String {
        if id == "zh" { return "简体中文" }
        if id == "zh-TW" { return "繁体中文" }
        return Locale(identifier: "zh-Hans").localizedString(forIdentifier: id) ?? id
    }
    func retry() {
        output = ""
        issue = ""
        copied = false
        working = true
        progress = ""
        attempt = UUID()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "translate").font(.title2).foregroundStyle(.teal)
                Menu {
                    ForEach(languages, id: \.self) { code in
                        Button {
                            source = code
                            retry()
                        } label: {
                            if source == code { Label(name(code), systemImage: "checkmark") }
                            else { Text(name(code)) }
                        }
                    }
                } label: { Text(name(source)).fontWeight(.medium) }
                .menuStyle(.borderlessButton).fixedSize().help("选择原文语言")
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                Text("简体中文").fontWeight(.semibold)
                Spacer()
                Button(action: openSettings) {
                    Image(systemName: "gearshape").imageScale(.large)
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .help("划词翻译设置").accessibilityLabel("划词翻译设置")
            }.padding(.bottom, 14)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !output.isEmpty {
                        Text(verbatim: output)
                            .font(.system(size: original.count <= 24 ? 21 : 17, weight: .medium))
                            .lineSpacing(5).textSelection(.enabled)
                    }
                    if working {
                        HStack(spacing: 9) {
                            ProgressView().controlSize(.small)
                            Text(progress.isEmpty ? "正在翻译…" : progress)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !issue.isEmpty {
                        Label(issue, systemImage: "exclamationmark.circle").foregroundStyle(.secondary)
                    }
                    Text(verbatim: original).font(.system(size: 14)).foregroundStyle(.secondary)
                        .textSelection(.enabled).lineSpacing(4)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 16)
            }.id(attempt)
            Divider()
            HStack {
                Label("本机翻译", systemImage: "lock").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if !issue.isEmpty { Button("重试", action: retry) }
                Button {
                    let board = NSPasteboard.general
                    board.clearContents()
                    copied = board.setString(output, forType: .string)
                    let token = attempt
                    DispatchQueue.main.asyncAfter(deadline: .now()+1.6) {
                        if attempt == token { copied = false }
                    }
                } label: {
                    Label(copied ? "已复制" : "复制译文", systemImage: copied ? "checkmark" : "doc.on.doc")
                }.buttonStyle(.borderedProminent).disabled(output.isEmpty || working || !issue.isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
            }.padding(.top, 12)
        }
        .padding(.horizontal, 20).padding(.bottom, 16).padding(.top, 5)
        .frame(minWidth: 340, minHeight: 185)
        .task {
            let codes = await availableCodes()
            languages = Array(Set(codes + [source, "en"])).sorted { name($0) < name($1) }
        }
        .background {
            let token = attempt
            let code = source
            Color.clear
                .translationTask(source: Locale.Language(identifier: code), target: target) { @Sendable session in
                    await run(session, code: code, token: token)
                }.id(token)
        }
    }

    @MainActor
    private func update(_ token: UUID, progress: String? = nil, output: String? = nil,
                        error: String? = nil, finished: Bool = false) {
        guard attempt == token, !Task.isCancelled else { return }
        if let progress { self.progress = progress }
        if let output { self.output = output }
        if let error { issue = error }
        if error != nil || finished { working = false }
    }

    // Keep the non-Sendable translation session on its task. Only UI updates cross to MainActor.
    nonisolated private func run(_ session: TranslationSession, code: String, token: UUID) async {
        let language = Locale.Language(identifier: code)
        if language.maximalIdentifier == target.maximalIdentifier {
            await update(token, error: "已识别为简体中文。识别有误时，可在上方更改原文语言。")
            return
        }
        do {
            let status = await LanguageAvailability().status(from: language, to: target)
            try Task.checkCancellation()
            if status == .unsupported {
                await update(token, error: "系统暂不支持此语言组合，请在上方选择原文语言。")
                return
            }
            if status == .supported {
                await update(token, progress: "首次使用，请按系统提示下载翻译语言。")
                try await session.prepareTranslation()
            }
            let pieces = Passage.chunks(original)
            var translated = [String]()
            for (i, piece) in pieces.enumerated() {
                try Task.checkCancellation()
                let progress = pieces.count > 1 ? "正在翻译  \(i + 1) / \(pieces.count)" : ""
                await update(token, progress: progress)
                let clean = piece.trimmingCharacters(in: .whitespacesAndNewlines)
                if clean.rangeOfCharacter(from: .letters) == nil {
                    translated.append(clean)
                } else {
                    let response = try await session.translate(clean)
                    translated.append(response.targetText)
                }
                await update(token, output: translated.joined(separator: "\n"), finished: i == pieces.count - 1)
            }
        } catch {
            await update(token, error: "未能完成翻译。请在「系统设置 → 通用 → 语言与地区 → 翻译语言」检查所需语言包，然后重试。\n" + error.localizedDescription)
        }
    }
}
