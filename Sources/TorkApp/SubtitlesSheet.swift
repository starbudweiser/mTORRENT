import SwiftUI
import TorkCore

/// Recherche de sous-titres pour les vidéos d'un téléchargement (maquette `sous-titres.html`).
struct SubtitlesSheet: View {
    @Bindable var vm: SearchViewModel
    let torrent: TransmissionTorrent
    @Environment(\.dismiss) private var dismiss

    /// Chemins des vidéos, relatifs au dossier de téléchargement.
    @State private var videos: [String] = []
    /// Vide : tous les épisodes.
    @State private var video = ""
    @State private var languages = SubtitlesSheet.savedLanguages()
    @State private var results: [String: [Subtitle]] = [:]
    @State private var picked: Set<String> = []
    @State private var searching = true
    @State private var failure: String?
    @State private var note: String?
    @State private var downloading = false

    private var lang: AppLanguage { vm.appLanguage }

    private static func savedLanguages() -> [String] {
        if let saved = UserDefaults.standard.stringArray(forKey: "subs.languages") { return saved }
        let own = SubtitleLanguage.main.first { $0.code == AppLanguage.systemDefault.rawValue }?.id ?? "eng"
        return own == "eng" ? ["eng"] : [own, "eng"]
    }

    private var targets: [String] { video.isEmpty ? videos : [video] }
    private static func key(_ video: String, _ language: String) -> String { "\(video)|\(language)" }
    private static func pick(_ video: String, _ subtitle: Subtitle) -> String { "\(video)|\(subtitle.id)" }

    private var chosen: [(video: String, subtitle: Subtitle)] {
        targets.flatMap { path in
            languages.flatMap { language in
                (results[Self.key(path, language)] ?? [])
                    .filter { picked.contains(Self.pick(path, $0)) }
                    .map { (path, $0) }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("subs.title", lang)).font(.app(size: 18, weight: .bold))

            Picker("", selection: $video) {
                ForEach(videos, id: \.self) { Text(($0 as NSString).lastPathComponent).tag($0) }
                if videos.count > 1 { Text(L10n.t("subs.allVideos", lang)).tag("") }
            }
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)

            chips

            list
                .frame(maxWidth: .infinity)
                .frame(height: 262)
                .flatMatCard(radius: 8)

            HStack(spacing: 8) {
                Text(note ?? L10n.t("subs.note", lang))
                    .font(.app(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if downloading { ProgressView().controlSize(.small) }
                button(L10n.t("action.close", lang)) { dismiss() }
                button(chosen.isEmpty ? L10n.t("action.download", lang) : "\(L10n.t("action.download", lang)) (\(chosen.count))", prominent: true) {
                    Task { await download() }
                }
                .disabled(chosen.isEmpty || downloading)
                .opacity(chosen.isEmpty || downloading ? 0.45 : 1)
            }
        }
        .padding(24)
        .frame(width: Fonts.h(660))
        .background(FlatMatTheme.floatingBg)
        .socleText()
        .task { await loadVideos() }
        .task(id: "\(video)#\(languages.joined())#\(videos.count)") { await search() }
    }

    private var chips: some View {
        let shown = SubtitleLanguage.main + SubtitleLanguage.others.filter { languages.contains($0.id) }
        return CatalogFlowLayout(spacing: 6) {
            ForEach(shown) { language in
                button(language.name, prominent: languages.contains(language.id)) { toggle(language.id) }
            }
            Menu(L10n.t("subs.otherLanguage", lang)) {
                ForEach(SubtitleLanguage.others.filter { !languages.contains($0.id) }) { language in
                    Button(language.name) { toggle(language.id) }
                }
            }
            .fixedSize()
        }
    }

    @ViewBuilder
    private var list: some View {
        if searching {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let message = failure ?? (videos.isEmpty ? L10n.t("subs.noVideo", lang) : (languages.isEmpty ? L10n.t("subs.pickLanguage", lang) : nil)) {
            Text(message)
                .font(.app(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(targets, id: \.self) { path in
                        ForEach(languages, id: \.self) { language in
                            section(path, language)
                        }
                    }
                }
                .padding(4)
            }
        }
    }

    @ViewBuilder
    private func section(_ path: String, _ language: String) -> some View {
        let name = SubtitleLanguage.all.first { $0.id == language }?.name ?? language
        let found = results[Self.key(path, language)] ?? []
        let episode = video.isEmpty ? WatchMatcher.episodeKey(path)?.uppercased() ?? (path as NSString).lastPathComponent : nil
        Text(episode.map { "\(name) • \($0)" } ?? name)
            .font(.app(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.top, 8)
        if found.isEmpty {
            Text(L10n.t("subs.none", lang))
                .font(.app(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
        }
        // Tous les épisodes : le meilleur de chaque langue suffit.
        ForEach(video.isEmpty ? Array(found.prefix(1)) : found) { subtitle in
            row(path, subtitle)
        }
    }

    private func row(_ path: String, _ subtitle: Subtitle) -> some View {
        let id = Self.pick(path, subtitle)
        return Toggle(isOn: Binding(
            get: { picked.contains(id) },
            set: { if $0 { picked.insert(id) } else { picked.remove(id) } }
        )) {
            HStack(spacing: 8) {
                Text(subtitle.name).font(.app(size: 12)).lineLimit(1).truncationMode(.middle).help(subtitle.name)
                Spacer(minLength: 4)
                if subtitle.matchesFile { badge(L10n.t("subs.matches", lang), color: FlatMatTheme.success) }
                if subtitle.hearingImpaired { badge("SDH", color: FlatMatTheme.text) }
                Text(L10n.f("subs.downloads", lang, subtitle.downloads))
                    .font(.app(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.app(size: 10.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }

    private func button(_ title: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.app(size: 12.5, weight: .medium))
                .foregroundStyle(prominent ? Color.white : FlatMatTheme.text)
                .padding(.horizontal, 14)
                .frame(height: Fonts.h(30))
                .background(prominent ? FlatMatTheme.accent : FlatMatTheme.fillHover,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    private func toggle(_ language: String) {
        if let index = languages.firstIndex(of: language) {
            languages.remove(at: index)
        } else {
            languages.append(language)
        }
        UserDefaults.standard.set(languages, forKey: "subs.languages")
    }

    private func loadVideos() async {
        var names = await vm.transmission.files(of: torrent).filter(\.wanted).map(\.name)
        if names.isEmpty { names = [torrent.name] }
        videos = names
            .filter { SubtitleService.isVideo($0) && !$0.lowercased().contains("sample") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        video = videos.first ?? ""
        if videos.isEmpty { searching = false }
    }

    private func url(of path: String) -> URL {
        URL(fileURLWithPath: torrent.downloadDir).appendingPathComponent(path)
    }

    private func search() async {
        guard !videos.isEmpty else { return }
        searching = true
        failure = nil
        note = nil
        for path in targets {
            for language in languages where results[Self.key(path, language)] == nil {
                let file = url(of: path)
                do {
                    results[Self.key(path, language)] = try await SubtitleService.search(
                        fileName: path,
                        // L'empreinte n'a de sens que sur un fichier complet.
                        file: torrent.percentDone >= 1 ? file : nil,
                        language: language
                    )
                } catch {
                    if Task.isCancelled { return }
                    failure = L10n.f("subs.failed", lang, error.localizedDescription)
                }
            }
        }
        if Task.isCancelled { return }
        // Coché d'avance : le meilleur de la première langue, ou de chaque épisode et langue.
        for path in targets {
            for language in video.isEmpty ? languages : Array(languages.prefix(1)) {
                if let best = results[Self.key(path, language)]?.first,
                   !(results[Self.key(path, language)] ?? []).contains(where: { picked.contains(Self.pick(path, $0)) }) {
                    picked.insert(Self.pick(path, best))
                }
            }
        }
        // Un échec sur une langue ne masque pas les résultats des autres.
        if let message = failure, targets.contains(where: { path in languages.contains { results[Self.key(path, $0)]?.isEmpty == false } }) {
            note = message
            failure = nil
        }
        searching = false
    }

    private func download() async {
        downloading = true
        defer { downloading = false }
        var saved = 0
        var message: String?
        for item in chosen {
            do {
                _ = try await SubtitleService.download(item.subtitle, for: url(of: item.video))
                picked.remove(Self.pick(item.video, item.subtitle))
                saved += 1
            } catch {
                message = L10n.f("subs.failed", lang, error.localizedDescription)
            }
        }
        note = message ?? L10n.f("subs.saved", lang, saved)
    }
}
