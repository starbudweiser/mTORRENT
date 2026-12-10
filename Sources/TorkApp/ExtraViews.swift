import SwiftUI
import TorkCore

private struct SheetButton: View {
    let title: String
    var prominent = false
    let action: () -> Void

    var body: some View {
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
    }
}

/// Choix des fichiers à télécharger dans un torrent.
struct FilesSheet: View {
    @Bindable var vm: SearchViewModel
    let torrent: TransmissionTorrent
    @Environment(\.dismiss) private var dismiss
    @State private var files: [TorrentFile] = []
    @State private var loading = true

    private var lang: AppLanguage { vm.appLanguage }
    private var selectedSize: Int64 { files.filter(\.wanted).reduce(0) { $0 + $1.length } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("files.title", lang)).font(.app(size: 18, weight: .bold))
            Text(torrent.name).font(.app(size: 12)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)

            if files.isEmpty {
                VStack(spacing: 10) {
                    if loading { ProgressView() } else {
                        Text(L10n.t("files.waiting", lang)).font(.app(size: 12.5)).foregroundStyle(.secondary)
                        SheetButton(title: L10n.t("action.retry", lang)) { Task { await load() } }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List($files) { $file in
                    Toggle(isOn: $file.wanted) {
                        HStack {
                            Text(file.name).font(.app(size: 12)).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(Magnet.formatBytes(file.length)).font(.app(size: 11)).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.checkbox)
                }
                .scrollContentBackground(.hidden)
                .flatMatCard(radius: 8)
            }

            HStack(spacing: 8) {
                SheetButton(title: L10n.t("files.all", lang)) { for i in files.indices { files[i].wanted = true } }
                SheetButton(title: L10n.t("files.none", lang)) { for i in files.indices { files[i].wanted = false } }
                Text(Magnet.formatBytes(selectedSize)).font(.app(size: 12)).monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                SheetButton(title: L10n.t("action.cancel", lang)) { dismiss() }
                SheetButton(title: L10n.t("action.apply", lang), prominent: true) {
                    vm.transmission.setFiles(files, of: torrent)
                    dismiss()
                }
                .disabled(!files.contains(where: \.wanted))
                .opacity(files.contains(where: \.wanted) ? 1 : 0.45)
            }
        }
        .padding(24)
        .frame(width: Fonts.h(620), height: 460)
        .background(FlatMatTheme.floatingBg)
        .socleText()
        .task { await load() }
    }

    /// Les métadonnées d'un magnet arrivent après quelques secondes.
    private func load() async {
        loading = true
        for _ in 0..<10 {
            files = await vm.transmission.files(of: torrent)
            if !files.isEmpty || Task.isCancelled { break }
            try? await Task.sleep(for: .seconds(1))
        }
        loading = false
    }
}

/// Recherches suivies.
struct WatchesSheet: View {
    @Bindable var vm: SearchViewModel
    @Environment(\.dismiss) private var dismiss

    private var lang: AppLanguage { vm.appLanguage }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("watch.title", lang)).font(.app(size: 18, weight: .bold))
                Spacer()
                SheetButton(title: L10n.t("action.close", lang)) { dismiss() }
            }
            Text(L10n.t("watch.hint", lang))
                .font(.app(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if vm.library.watches.isEmpty {
                Text(L10n.t("watch.empty", lang))
                    .font(.app(size: 12.5))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(vm.library.watches) { watch in
                            row(watch)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                let trimmed = vm.query.trimmingCharacters(in: .whitespacesAndNewlines)
                SheetButton(title: trimmed.isEmpty ? L10n.t("watch.addEmpty", lang) : L10n.f("watch.add", lang, trimmed)) {
                    vm.followCurrentSearch()
                }
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.45 : 1)
                Spacer()
                if vm.isCheckingWatches { ProgressView().controlSize(.small) }
                SheetButton(title: L10n.t("watch.check", lang), prominent: true) {
                    Task { await vm.checkWatches() }
                }
                .disabled(vm.isCheckingWatches || vm.library.watches.isEmpty)
            }
        }
        .padding(24)
        .frame(width: Fonts.h(600), height: 440)
        .background(FlatMatTheme.floatingBg)
        .socleText()
    }

    private func row(_ watch: SavedWatch) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(watch.query).font(.app(size: 13, weight: .semibold)).lineLimit(1)
                Text(details(watch)).font(.app(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Toggle(L10n.t("watch.auto", lang), isOn: Binding(
                get: { watch.autoDownload },
                set: { value in
                    var updated = watch
                    updated.autoDownload = value
                    vm.library.update(updated)
                }
            ))
            .toggleStyle(.checkbox)
            .font(.app(size: 12))
            Button {
                vm.library.removeWatch(watch.id)
            } label: {
                Image(systemName: "trash")
                    .frame(width: 26, height: 26)
                    .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(L10n.t("dl.remove", lang))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .flatMatCard(radius: 8)
    }

    private func details(_ watch: SavedWatch) -> String {
        var parts = [L10n.scope(watch.searchScope, lang)]
        if let quality = QuickFilter(rawValue: watch.quality), quality != .all {
            parts.append(L10n.quickFilter(quality, lang))
        }
        parts += watch.languages.compactMap(LanguageFilter.init(rawValue:)).map { L10n.languageFilter($0, lang) }
        return parts.joined(separator: " • ")
    }
}

/// Dernières recherches et derniers téléchargements.
struct HistoryMenu: View {
    @Bindable var vm: SearchViewModel

    private var lang: AppLanguage { vm.appLanguage }

    var body: some View {
        Menu {
            Section(L10n.t("history.searches", lang)) {
                ForEach(vm.library.searches.prefix(10), id: \.self) { term in
                    Button(term) {
                        vm.query = term
                        vm.search()
                    }
                }
            }
            Menu(L10n.t("history.downloads", lang)) {
                ForEach(vm.library.downloads.prefix(25)) { record in
                    Button("\(record.title)  (\(record.date.formatted(date: .abbreviated, time: .omitted)))") {
                        vm.query = record.title
                        vm.search()
                    }
                }
            }
            .disabled(vm.library.downloads.isEmpty)
            Divider()
            Button(L10n.t("history.clear", lang)) { vm.library.clearHistory() }
        } label: {
            Image(systemName: "clock.arrow.circlepath")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(L10n.t("history.title", lang))
    }
}
