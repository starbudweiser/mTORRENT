import AVKit
import SwiftUI
import TorkCore
import UniformTypeIdentifiers
import WebKit

struct ContentView: View {
    @Bindable var vm: SearchViewModel
    @State private var hoveredScope: SearchScope?
    @State private var hoveredFilter: QuickFilter?
    @State private var hoveredResultID: TorrentResult.ID?

    var body: some View {
        ZStack {
            FlatMatTheme.windowBg
                .ignoresSafeArea()

            HStack(spacing: 8) {
                sidebarPanel
                    .frame(width: 260)
                    .clipped()

                GeometryReader { geo in
                    let showInspectorWithCatalog = !vm.showCatalogPanel || geo.size.width >= 980
                    VStack(spacing: 8) {
                        topToolBar
                        HStack(spacing: 8) {
                            contentCard(showInspector: showInspectorWithCatalog)
                                .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)

                            if vm.showCatalogPanel {
                                let catalogW = min(380, max(300, geo.size.width * 0.36))
                                CatalogSidePanel(vm: vm)
                                    .frame(width: catalogW)
                                    .frame(maxHeight: .infinity)
                                    .clipped()
                                    .transition(.move(edge: .trailing).combined(with: .opacity))
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .animation(.easeInOut(duration: 0.2), value: vm.showCatalogPanel)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(8)

            if vm.showTrailerPlayer {
                TrailerPlayerOverlay(vm: vm)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(50)
            }
        }
        .socleText()
        .ignoresSafeArea(.container, edges: .top)
        .animation(.easeInOut(duration: 0.22), value: vm.showTrailerPlayer)
        .overlay(alignment: .bottom) {
            if let toast = vm.toastMessage {
                Text(toast)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .flatMatSurface(radius: 8, strong: true)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.15), value: vm.toastMessage)
        .sheet(isPresented: $vm.showDoctorSheet) {
            DoctorSheet(vm: vm)
        }
        .sheet(isPresented: $vm.showConverterSheet) {
            EpubConverterSheet(vm: vm)
        }
        .sheet(isPresented: $vm.showMkvConverterSheet) {
            MkvConverterSheet(vm: vm)
                .socleText()
        }
    }

    // MARK: - Sidebar Panel (280 px, --solid, 8 px radius)

    private var sidebarPanel: some View {
        VStack(spacing: 0) {
            BrandTitleText(font: .system(size: 15, weight: .bold))
                .frame(maxWidth: .infinity)
                .frame(height: 46)

            // Search field (34 px, 8 px radius)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField(searchPlaceholder, text: $vm.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .onSubmit { vm.search() }
                if !vm.query.isEmpty {
                    Button {
                        vm.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .padding(.horizontal, 10)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    sectionHeader(L10n.t("sidebar.sections", vm.appLanguage))
                        .padding(.top, 2)

                    ForEach(SearchScope.allCases) { scope in
                        scopeRow(scope)
                    }

                    sectionHeader(L10n.t("sidebar.languages", vm.appLanguage))
                        .padding(.top, 12)

                    HStack(spacing: 6) {
                        ForEach(LanguageFilter.allCases) { language in
                            languagePill(language)
                        }
                    }
                    .padding(.bottom, 4)

                    sectionHeader(L10n.t("sidebar.filters", vm.appLanguage))
                        .padding(.top, 10)

                    ForEach(vm.availableFilters) { filter in
                        filterRow(filter)
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 6)

            // Footer: Converters (EPUB + MKV→MP4) + Source Doctor + Theme switcher (34 px, 8 px radius)
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        vm.openConverter()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "book.pages")
                                .font(.system(size: 12))
                                .foregroundStyle(FlatMatTheme.brandAccent)
                            Text("→ EPUB")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.openMkvConverter()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "film.stack")
                                .font(.system(size: 12))
                                .foregroundStyle(FlatMatTheme.warning)
                            Text("MKV → MP4")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    Button {
                        vm.runDoctor()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "stethoscope")
                                .font(.system(size: 12))
                                .foregroundStyle(FlatMatTheme.accent)
                            Text(L10n.t("sidebar.doctor", vm.appLanguage))
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Menu {
                        ForEach(AppLanguage.allCases) { lang in
                            Button {
                                vm.setAppLanguage(lang)
                            } label: {
                                if vm.appLanguage == lang {
                                    Label(lang.displayName, systemImage: "checkmark")
                                } else {
                                    Text(lang.displayName)
                                }
                            }
                        }
                    } label: {
                        Text(vm.appLanguage.shortCode)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 34, height: 34)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()

                    Button {
                        vm.cycleAppearance()
                    } label: {
                        Image(systemName: appearanceIcon)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .frame(width: 34, height: 34)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(vm.appearance.rawValue)

                    Button {
                        SettingsWindow.show(vm)
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .frame(width: 34, height: 34)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.t("settings.title", vm.appLanguage))
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .flatMatSurface(radius: 8)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
    }

    private func scopeRow(_ scope: SearchScope) -> some View {
        let isSelected = vm.searchScope == scope
        let isHovered = hoveredScope == scope

        return Button {
            vm.selectScope(scope)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: iconForScope(scope))
                    .font(.system(size: 12.5))
                    .foregroundStyle(isSelected ? FlatMatTheme.brandAccent : FlatMatTheme.textSecondary)
                    .frame(width: 16)
                Text(L10n.scope(scope, vm.appLanguage))
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? FlatMatTheme.fillSelected : (isHovered ? FlatMatTheme.fillHover : .clear))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredScope = hovering ? scope : (hoveredScope == scope ? nil : hoveredScope)
        }
    }

    private func languagePill(_ language: LanguageFilter) -> some View {
        let isSelected = vm.selectedLanguages.contains(language)
        let count = countForLanguage(language)

        return Button {
            vm.toggleLanguage(language)
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(isSelected ? FlatMatTheme.brandAccent : FlatMatTheme.textSecondary.opacity(0.45))
                    .frame(width: 7, height: 7)
                Text(L10n.languageFilter(language, vm.appLanguage))
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if !vm.results.isEmpty {
                    Text("\(count)")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? FlatMatTheme.fillSelected : FlatMatTheme.fillHover)
            )
        }
        .buttonStyle(.plain)
    }

    private func filterRow(_ filter: QuickFilter) -> some View {
        let isSelected = vm.quickFilter == filter
        let isHovered = hoveredFilter == filter
        let count = countForFilter(filter)

        return Button {
            vm.quickFilter = filter
        } label: {
            HStack(spacing: 9) {
                Image(systemName: iconForFilter(filter))
                    .font(.system(size: 12.5))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .frame(width: 16)
                Text(L10n.quickFilter(filter, vm.appLanguage))
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer()
                if !vm.results.isEmpty {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? FlatMatTheme.fillSelected : (isHovered ? FlatMatTheme.fillHover : .clear))
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredFilter = hovering ? filter : (hoveredFilter == filter ? nil : hoveredFilter)
        }
    }

    // MARK: - Top Tool Bar (44 px, 8 px radius)

    private var topToolBar: some View {
        HStack(spacing: 8) {
            // Status / query box
            HStack(spacing: 10) {
                Group {
                    if vm.isSearching {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(FlatMatTheme.brandAccent)
                    }
                }
                .frame(width: 22, height: 22)
                .background(
                    FlatMatTheme.brandAccent.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(
                        vm.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? headerTitleForEmptyQuery
                            : vm.query
                    )
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(statusSubtitle)
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer(minLength: 0)

                if vm.sortColumn != .score {
                    Button {
                        vm.sortColumn = .score
                        vm.sortAscending = false
                    } label: {
                        Text(L10n.t("toolbar.relevance", vm.appLanguage))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(FlatMatTheme.accent)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Revenir au tri par score de pertinence")
                }
            }
            .padding(.horizontal, 12)
            .frame(minWidth: 160, maxWidth: .infinity)
            .frame(height: 44)
            .flatMatSurface(radius: 8)

            // Primary action button (44 px, 8 px radius)
            Button {
                vm.search()
            } label: {
                Text(vm.isSearching ? "…" : L10n.t("toolbar.search", vm.appLanguage))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(
                        (vm.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.isSearching)
                            ? FlatMatTheme.accent.opacity(0.45)
                            : FlatMatTheme.accent,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
            .disabled(vm.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.isSearching)

            // Integrated Downloads drawer toggle (44 px, 8 px radius)
            Button {
                vm.toggleDownloadsDrawer()
            } label: {
                HStack(spacing: 6) {
                    Text(L10n.t("toolbar.downloads", vm.appLanguage))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !vm.transmission.torrents.isEmpty {
                        Text(downloadsBadgeText)
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(FlatMatTheme.brandAccent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                FlatMatTheme.brandAccent.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                            )
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(
                    vm.showDownloadsDrawer ? FlatMatTheme.fillSelected : FlatMatTheme.solidBg,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(FlatMatTheme.separator, lineWidth: 0.5)
                )
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)

            // Sliding Portals / Category Catalog toggle (44 px, 8 px radius)
            Button {
                vm.toggleCatalogPanel()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 12))
                        .foregroundStyle(vm.showCatalogPanel ? FlatMatTheme.brandAccent : FlatMatTheme.textSecondary)
                    Text(L10n.t("toolbar.portals", vm.appLanguage))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(
                    vm.showCatalogPanel ? FlatMatTheme.fillSelected : FlatMatTheme.solidBg,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(FlatMatTheme.separator, lineWidth: 0.5)
                )
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
            .help("Explorer les torrents par catégorie et par portail")
        }
        .frame(height: 44)
    }

    // MARK: - Main Content Card (--win, 8 px radius, with Integrated Downloads Drawer)

    private func contentCard(showInspector: Bool) -> some View {
        VStack(spacing: 0) {
            if !vm.providerErrors.isEmpty {
                errorBanner
                Rectangle()
                    .fill(FlatMatTheme.separator)
                    .frame(height: 0.5)
            }

            HStack(spacing: 0) {
                resultsPane
                    .frame(minWidth: 320, maxWidth: .infinity, maxHeight: .infinity)

                if showInspector {
                    Rectangle()
                        .fill(FlatMatTheme.separator)
                        .frame(width: 0.5)

                    inspectorPane
                        .frame(width: 290)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if vm.showDownloadsDrawer {
                Rectangle()
                    .fill(FlatMatTheme.separator)
                    .frame(height: 0.5)

                DownloadsDrawer(
                    engine: vm.transmission,
                    language: vm.appLanguage,
                    onConvert: { url in vm.openConverter(with: url) },
                    onClose: {
                        vm.showDownloadsDrawer = false
                        vm.transmission.showDownloadsSheet = false
                    }
                )
                .frame(height: downloadsDrawerHeight)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.16), value: vm.showDownloadsDrawer)
        .animation(.easeInOut(duration: 0.16), value: vm.transmission.torrents.count)
        .flatMatCard(radius: 8)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var errorBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundStyle(FlatMatTheme.warning)
            Text(
                vm.providerErrors
                    .sorted(by: { $0.key < $1.key })
                    .map { "\($0.key) : \($0.value)" }
                    .joined(separator: "  •  ")
            )
            .font(.system(size: 12))
            .foregroundStyle(.primary)
            .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(FlatMatTheme.warning.opacity(0.12))
    }

    @ViewBuilder
    private var resultsPane: some View {
        if vm.isSearching && vm.results.isEmpty {
            VStack(spacing: 12) {
                ProgressView()
                Text(searchingMessage)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.filteredResults.isEmpty {
            VStack(spacing: 12) {
                if vm.searchScope == .all {
                    BrandTitleText(font: .system(size: 22, weight: .bold))
                } else {
                    Image(systemName: iconForScope(vm.searchScope))
                        .font(.system(size: 28))
                        .foregroundStyle(FlatMatTheme.brandAccent)
                    Text(vm.searchScope.rawValue)
                        .font(.system(size: 18, weight: .bold))
                }

                Text(emptyStateMessage)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)

                if vm.searchScope == .books && vm.results.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(["epub", "pdf", "cbz", "cbr", "mp3", "m4b", "mobi"], id: \.self) { fmt in
                            Button {
                                vm.applyFormatHint(fmt)
                            } label: {
                                Text(fmt.uppercased())
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 10)
                                    .frame(height: 26)
                                    .background(
                                        FlatMatTheme.fillHover,
                                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            GeometryReader { paneGeo in
                let compactColumns = paneGeo.size.width < 460
                VStack(spacing: 0) {
                    // Clickable sortable column headers
                    HStack(spacing: 10) {
                        sortableHeader(L10n.t("table.title", vm.appLanguage), column: .title, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        sortableHeader(L10n.t("table.seeds", vm.appLanguage), column: .seeders, alignment: .trailing)
                            .frame(width: 54, alignment: .trailing)
                        if !compactColumns {
                            sortableHeader(L10n.t("table.peers", vm.appLanguage), column: .leechers, alignment: .trailing)
                                .frame(width: 48, alignment: .trailing)
                        }
                        sortableHeader(L10n.t("table.size", vm.appLanguage), column: .size, alignment: .trailing)
                            .frame(width: 78, alignment: .trailing)
                        if !compactColumns {
                            sortableHeader(L10n.t("table.sources", vm.appLanguage), column: .sources, alignment: .trailing)
                                .frame(width: 84, alignment: .trailing)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 30)

                    Rectangle()
                        .fill(FlatMatTheme.separator)
                        .frame(height: 0.5)

                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(vm.filteredResults) { item in
                                resultRow(item, compact: compactColumns)
                            }
                        }
                        .padding(6)
                    }
                }
            }
        }
    }

    private func sortableHeader(_ title: String, column: SortColumn, alignment: Alignment) -> some View {
        let isActive = vm.sortColumn == column
        return Button {
            vm.toggleSort(column)
        } label: {
            HStack(spacing: 4) {
                if alignment == .trailing, isActive {
                    Image(systemName: vm.sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(FlatMatTheme.accent)
                }
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isActive ? .primary : .secondary)
                if alignment == .leading, isActive {
                    Image(systemName: vm.sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(FlatMatTheme.accent)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func resultRow(_ item: TorrentResult, compact: Bool = false) -> some View {
        let isSelected = vm.selectedID == item.id
        let isHovered = hoveredResultID == item.id

        return Button {
            vm.selectedID = item.id
        } label: {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    if item.trusted {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(FlatMatTheme.success)
                    }
                    Text(item.title)
                        .font(.system(size: 13))
                        .foregroundStyle((isHovered || isSelected) ? FlatMatTheme.warning : FlatMatTheme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .layoutPriority(1)
                        .help(item.title)

                    ForEach(item.tags.prefix(compact ? 1 : 2), id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                            )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text("\(item.seeders)")
                    .font(.system(size: 12.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(item.seeders > 0 ? FlatMatTheme.success : FlatMatTheme.textSecondary)
                    .frame(width: 54, alignment: .trailing)

                if !compact {
                    Text("\(item.leechers)")
                        .font(.system(size: 12.5))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 48, alignment: .trailing)
                }

                Text(Magnet.formatBytes(item.sizeBytes))
                    .font(.system(size: 12.5))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .frame(width: 78, alignment: .trailing)

                if !compact {
                    Text(item.sources.joined(separator: ", "))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(width: 84, alignment: .trailing)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? FlatMatTheme.fillSelected : (isHovered ? FlatMatTheme.fillHover : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredResultID = hovering ? item.id : (hoveredResultID == item.id ? nil : hoveredResultID)
        }
        .contextMenu {
            Button(L10n.t("action.download", vm.appLanguage)) { vm.downloadResult(item) }
            if TrailerService.isLikelyMovie(item, scope: vm.searchScope) {
                Button(L10n.t("action.trailer", vm.appLanguage)) {
                    vm.watchTrailer(for: item)
                }
            }
            Button(L10n.t("action.openExternal", vm.appLanguage)) { vm.openMagnet(item.magnet) }
            Divider()
            Button(L10n.t("action.copyMagnet", vm.appLanguage)) { vm.copyToPasteboard(item.magnet, label: "Magnet") }
            Button(L10n.t("action.copyInfoHash", vm.appLanguage)) { vm.copyToPasteboard(item.infoHash, label: "InfoHash") }
        }
    }

    @ViewBuilder
    private var inspectorPane: some View {
        if let item = vm.selectedResult {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .textSelection(.enabled)
                        if item.trusted {
                            Label(L10n.t("inspector.verifiedSource", vm.appLanguage), systemImage: "checkmark.seal.fill")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(FlatMatTheme.success)
                        }
                    }

                    if !item.tags.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(item.tags, id: \.self) { tag in
                                Text(tag)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        FlatMatTheme.fillHover,
                                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    )
                            }
                        }
                    }

                    VStack(spacing: 7) {
                        detailRow(L10n.t("inspector.size", vm.appLanguage), value: Magnet.formatBytes(item.sizeBytes))
                        detailRow(L10n.t("inspector.seeders", vm.appLanguage), value: "\(item.seeders)", color: FlatMatTheme.success)
                        detailRow(L10n.t("inspector.leechers", vm.appLanguage), value: "\(item.leechers)")
                        if let catLabel = categoryLabel(for: item.category) {
                            detailRow(L10n.t("inspector.category", vm.appLanguage), value: catLabel)
                        }
                        detailRow(L10n.t("inspector.sources", vm.appLanguage), value: item.sources.joined(separator: ", "))
                        detailRow(L10n.t("inspector.score", vm.appLanguage), value: String(format: "%.1f", item.score))
                    }
                    .padding(12)
                    .flatMatSurface(radius: 8)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("InfoHash")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(item.infoHash)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flatMatSurface(radius: 8)

                    VStack(spacing: 8) {
                        Button {
                            vm.downloadResult(item)
                        } label: {
                            Label(L10n.t("action.download", vm.appLanguage), systemImage: "arrow.down.circle")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 34)
                                .background(
                                    FlatMatTheme.accent,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 8) {
                            Button {
                                vm.copyToPasteboard(item.magnet, label: "Magnet")
                            } label: {
                                Label(L10n.t("inspector.copyMagnetShort", vm.appLanguage), systemImage: "doc.on.doc")
                                    .font(.system(size: 12, weight: .medium))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 32)
                                    .background(
                                        FlatMatTheme.fillHover,
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.openMagnet(item.magnet)
                            } label: {
                                Label(L10n.t("inspector.extClientShort", vm.appLanguage), systemImage: "arrow.up.right.square")
                                    .font(.system(size: 12, weight: .medium))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 32)
                                    .background(
                                        FlatMatTheme.fillHover,
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    DisclosureGroup("Trackers (\(item.trackers.count))") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(item.trackers, id: \.self) { tr in
                                Text(tr)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(.top, 6)
                    }
                    .font(.system(size: 12, weight: .medium))
                }
                .padding(14)
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
                Text(L10n.t("inspector.empty.title", vm.appLanguage))
                    .font(.system(size: 13, weight: .medium))
                Text(L10n.t("inspector.empty.subtitle", vm.appLanguage))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 220)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func detailRow(_ label: String, value: String, color: Color = FlatMatTheme.text) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 12.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }

    // MARK: - Helpers

    private var appearanceIcon: String {
        switch vm.appearance {
        case .dark: return "moon.fill"
        case .light: return "sun.max.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    private var searchPlaceholder: String {
        vm.searchScope == .books
            ? L10n.t("sidebar.search.books", vm.appLanguage)
            : L10n.t("sidebar.search.default", vm.appLanguage)
    }

    private var headerTitleForEmptyQuery: String {
        vm.searchScope == .all
            ? L10n.t("toolbar.search.title", vm.appLanguage)
            : L10n.scope(vm.searchScope, vm.appLanguage)
    }

    private var searchingMessage: String {
        switch vm.searchScope {
        case .all: return "Interrogation de Knaben, Torrent9, TPB, YTS et Nyaa…"
        case .movies: return "Interrogation de Knaben, Torrent9, TPB et YTS…"
        case .series: return "Interrogation de Knaben, Torrent9 et TPB (Séries TV)…"
        case .documentaries: return "Interrogation de Knaben, Torrent9 et TPB (Documentaires)…"
        case .tvShows: return "Interrogation de Knaben, Torrent9 et TPB (Émissions TV)…"
        case .pcGames: return "Interrogation de Knaben, Torrent9 et TPB (Jeux PC)…"
        case .macGames: return "Interrogation de Knaben, Torrent9 et TPB (Jeux Mac)…"
        case .books: return "Interrogation de Knaben, Torrent9, TPB et Nyaa (Livres/BD/Audio)…"
        }
    }

    private var emptyStateMessage: String {
        if !vm.results.isEmpty {
            return "Aucun résultat ne correspond à ce filtre."
        }
        switch vm.searchScope {
        case .all:
            return "Saisissez un titre ou un mot-clé pour lancer la recherche."
        case .movies:
            return "Recherche ciblée pour les films (HD, 4K/UHD, BluRay, WEB-DL…)."
        case .series:
            return "Recherche ciblée pour les séries TV (saisons, épisodes, HD/4K…)."
        case .documentaries:
            return "Recherche ciblée pour les documentaires (films et séries TV)."
        case .tvShows:
            return "Recherche ciblée pour les émissions TV."
        case .pcGames:
            return "Recherche ciblée pour les jeux PC."
        case .macGames:
            return "Recherche ciblée pour les jeux Mac."
        case .books:
            return "Recherche ciblée pour e-books, BD/comics et livres audio numériques (EPUB, PDF, CBZ, CBR, MP3, M4B…)."
        }
    }

    private var statusSubtitle: String {
        if vm.isSearching { return "Recherche en cours…" }
        if vm.results.isEmpty {
            switch vm.searchScope {
            case .all: return "Knaben • Torrent9 • TPB • YTS • Nyaa"
            case .movies: return "Knaben • Torrent9 • TPB • YTS"
            case .series: return "Knaben • Torrent9 • TPB"
            case .documentaries: return "Knaben • Torrent9 • TPB"
            case .tvShows: return "Knaben • Torrent9 • TPB"
            case .pcGames: return "Knaben • Torrent9"
            case .macGames: return "Knaben • Torrent9"
            case .books: return "Knaben • Torrent9 • Nyaa"
            }
        }
        return "\(vm.filteredResults.count) sur \(vm.results.count) résultats • \(vm.durationMs) ms"
    }

    private func iconForScope(_ scope: SearchScope) -> String {
        switch scope {
        case .all: return "globe"
        case .movies: return "film"
        case .series: return "tv"
        case .documentaries: return "binoculars"
        case .tvShows: return "play.tv"
        case .pcGames: return "desktopcomputer"
        case .macGames: return "apple.logo"
        case .books: return "books.vertical"
        }
    }

    private func iconForFilter(_ filter: QuickFilter) -> String {
        switch filter {
        case .all: return "tray.full"
        case .uhd: return "4k.tv"
        case .fhd: return "tv"
        case .hevc: return "film"
        case .epub: return "book.closed"
        case .pdf: return "doc.richtext"
        case .comics: return "book.pages"
        case .audiobook: return "headphones"
        case .trusted: return "checkmark.seal"
        }
    }

    private func countForLanguage(_ language: LanguageFilter) -> Int {
        vm.results.filter {
            vm.quickFilter.matches($0) && Ranker.matchesLanguages($0, selected: [language])
        }.count
    }

    private func countForFilter(_ filter: QuickFilter) -> Int {
        vm.results.filter {
            filter.matches($0) && Ranker.matchesLanguages($0, selected: vm.selectedLanguages)
        }.count
    }

    private var downloadsDrawerHeight: CGFloat {
        let count = vm.transmission.torrents.count
        let errorExtra: CGFloat = vm.transmission.lastError == nil ? 0 : 28
        if count == 0 {
            return 104 + errorExtra
        }
        let headerAndPadding: CGFloat = 39 + 16
        let rowHeight: CGFloat = 60
        let rowSpacing: CGFloat = 6
        let contentHeight = headerAndPadding + CGFloat(count) * rowHeight + CGFloat(max(0, count - 1)) * rowSpacing + errorExtra
        return min(contentHeight, 360)
    }

    private var downloadsBadgeText: String {
        if vm.transmission.totalDownloadRate > 0 {
            return "↓ \(Magnet.formatBytes(vm.transmission.totalDownloadRate))/s"
        }
        return "\(vm.transmission.torrents.count)"
    }

    private func categoryLabel(for category: String?) -> String? {
        switch category {
        case "201", "202", "207", "209", "211": return "Film"
        case "205", "208", "212": return "Série / TV"
        case "401": return "Jeu PC"
        case "402": return "Jeu Mac"
        case "601": return "E-book"
        case "602": return "BD / Comics"
        case "102": return "Livre audio"
        case "literature": return "Littérature"
        case "anime": return "Anime"
        case "movies": return "Films"
        default: return nil
        }
    }
}

// MARK: - Integrated Downloads Drawer (--solid, 8 px cards)

private struct DownloadsDrawer: View {
    @Bindable var engine: TransmissionEngine
    let language: AppLanguage
    let onConvert: (URL) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("\(L10n.t("toolbar.downloads", language)) (\(engine.torrents.count))")
                    .font(.system(size: 12.5, weight: .semibold))

                if engine.totalDownloadRate > 0 {
                    Text("• ↓ \(Magnet.formatBytes(engine.totalDownloadRate))/s")
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(FlatMatTheme.brandAccent)
                }

                Spacer()

                Text(engine.engineVersion.isEmpty || engine.engineVersion == "0" ? "Transmission" : "Transmission \(engine.engineVersion)")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)

                if engine.isUpdatingEngine {
                    HStack(spacing: 5) {
                        ProgressView().controlSize(.mini)
                        Text(L10n.t("dl.updating", language))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                } else if let nextVersion = engine.availableEngineUpdate {
                    Button {
                        Task { await engine.updateEngine() }
                    } label: {
                        Text("MàJ → \(nextVersion)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(FlatMatTheme.accent)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    engine.chooseDownloadFolder()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "folder")
                            .font(.system(size: 11))
                        Text(URL(fileURLWithPath: engine.downloadDirectory).lastPathComponent)
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(
                        FlatMatTheme.fillHover,
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .help(engine.downloadDirectory)

                Button(action: onClose) {
                    Text(L10n.t("action.hide", language))
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(
                            FlatMatTheme.fillHover,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .frame(height: 38)

            Rectangle()
                .fill(FlatMatTheme.separator)
                .frame(height: 0.5)

            if let err = engine.lastError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(FlatMatTheme.warning)
                    Text(err)
                        .font(.system(size: 11.5))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(FlatMatTheme.warning.opacity(0.12))
            }

            if engine.torrents.isEmpty {
                VStack(spacing: 6) {
                    Text(L10n.t("dl.empty.title", language))
                        .font(.system(size: 12.5, weight: .medium))
                    Text(L10n.t("dl.empty.subtitle", language))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(engine.torrents) { torrent in
                            drawerTorrentRow(torrent)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(FlatMatTheme.solidBg)
    }

    private func drawerTorrentRow(_ torrent: TransmissionTorrent) -> some View {
        let hasError = !torrent.errorString.isEmpty
        let isCompletedCleanly = !hasError
            && (torrent.status == .seed
                || torrent.status == .seedWait
                || (torrent.percentDone >= 1.0 && torrent.status != .check && torrent.status != .checkWait))
        let barColor: Color = hasError
            ? FlatMatTheme.warning
            : (isCompletedCleanly ? FlatMatTheme.success : (torrent.status == .stopped ? FlatMatTheme.textSecondary.opacity(0.55) : FlatMatTheme.accent))

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(torrent.name)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)

                    HStack(spacing: 6) {
                        Text(isCompletedCleanly && torrent.status == .stopped ? "Terminé" : torrent.status.label)
                            .foregroundStyle(isCompletedCleanly ? FlatMatTheme.success : (hasError ? FlatMatTheme.warning : FlatMatTheme.textSecondary))
                        Text("•")
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f%%", torrent.percentDone * 100))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        if torrent.totalSize > 0 {
                            Text("•")
                                .foregroundStyle(.secondary)
                            Text(Magnet.formatBytes(torrent.totalSize))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        if torrent.rateDownload > 0 {
                            Text("•")
                                .foregroundStyle(.secondary)
                            Text("↓ \(Magnet.formatBytes(torrent.rateDownload))/s")
                                .monospacedDigit()
                                .foregroundStyle(FlatMatTheme.brandAccent)
                        }
                        if torrent.rateUpload > 0 {
                            Text("↑ \(Magnet.formatBytes(torrent.rateUpload))/s")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        if torrent.peersConnected > 0 {
                            Text("• \(torrent.peersConnected) \(L10n.t("dl.peers", language))")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        if !torrent.errorString.isEmpty {
                            Text("• \(torrent.errorString)")
                                .foregroundStyle(FlatMatTheme.warning)
                                .lineLimit(1)
                        }
                    }
                    .font(.system(size: 11))
                }

                Spacer()

                HStack(spacing: 6) {
                    if torrent.percentDone >= 1.0 {
                        Button {
                            let target = URL(fileURLWithPath: torrent.downloadDir).appendingPathComponent(torrent.name)
                            onConvert(target)
                        } label: {
                            Text("EPUB")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(FlatMatTheme.brandAccent)
                                .padding(.horizontal, 7)
                                .frame(height: 26)
                                .background(
                                    FlatMatTheme.fillHover,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Convertir en EPUB pour liseuse")
                    }

                    Button {
                        engine.togglePause(torrent)
                    } label: {
                        Image(systemName: torrent.status == .stopped ? "play.fill" : "pause.fill")
                            .font(.system(size: 11))
                            .frame(width: 26, height: 26)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(torrent.status == .stopped ? "Reprendre" : "Mettre en pause")

                    Button {
                        engine.revealInFinder(torrent)
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 11))
                            .frame(width: 26, height: 26)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Afficher dans le Finder")

                    Button {
                        engine.remove(torrent)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .medium))
                            .frame(width: 26, height: 26)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Retirer")
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(FlatMatTheme.fillHover)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(barColor)
                        .frame(width: max(4, geo.size.width * min(1, max(0, torrent.percentDone))))
                        .animation(.easeInOut(duration: 0.25), value: isCompletedCleanly)
                }
            }
            .frame(height: 3)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .flatMatCard(radius: 8)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contextMenu {
            let target = URL(fileURLWithPath: torrent.downloadDir).appendingPathComponent(torrent.name)
            if torrent.percentDone >= 1.0 {
                Button(L10n.t("dl.convertEpub", language)) {
                    onConvert(target)
                }
                Divider()
            }
            Button(torrent.status == .stopped ? "▶" : "⏸") {
                engine.togglePause(torrent)
            }
            Button(L10n.t("action.showFinder", language)) {
                engine.revealInFinder(torrent)
            }
            Divider()
            Button(L10n.t("action.removeList", language)) {
                engine.remove(torrent)
            }
        }
    }
}

// MARK: - Doctor Sheet (Opaque Matte --solid2, 8 px radius)

private struct DoctorSheet: View {
    @Bindable var vm: SearchViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.t("doctor.title", vm.appLanguage))
                    .font(.system(size: 19, weight: .bold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text(L10n.t("action.close", vm.appLanguage))
                        .font(.system(size: 12.5, weight: .medium))
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(
                            FlatMatTheme.fillHover,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }

            if vm.isRunningDoctor {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(L10n.t("doctor.checking", vm.appLanguage))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 20)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(vm.doctorChecks.enumerated()), id: \.element.provider) { idx, check in
                        HStack(spacing: 10) {
                            Image(systemName: check.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(check.ok ? FlatMatTheme.success : FlatMatTheme.danger)
                            Text(check.provider)
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 72, alignment: .leading)
                            Text("\(check.latencyMs) ms")
                                .font(.system(size: 12.5))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Spacer()
                            if check.ok {
                                Text("\(check.sampleCount) résultats")
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(check.error ?? "Erreur")
                                    .font(.system(size: 12))
                                    .foregroundStyle(FlatMatTheme.danger)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 42)

                        if idx < vm.doctorChecks.count - 1 {
                            Rectangle()
                                .fill(FlatMatTheme.separator)
                                .frame(height: 0.5)
                        }
                    }
                }
                .flatMatCard(radius: 8)
            }
        }
        .padding(24)
        .frame(width: 460)
        .background(FlatMatTheme.floatingBg)
        .socleText()
    }
}

// MARK: - EPUB Converter Sheet (Socle Flat Mat, 8 px radius)

private struct EpubConverterSheet: View {
    @Bindable var vm: SearchViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var isTargeted: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.t("epub.title", vm.appLanguage))
                    .font(.system(size: 18, weight: .bold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Fermer")
                        .font(.system(size: 12.5, weight: .medium))
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(
                            FlatMatTheme.fillHover,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }

            // Dropzone / file picker (8 px radius)
            Button {
                vm.pickFileToConvert()
            } label: {
                VStack(spacing: 8) {
                    Image(systemName: vm.converterInputURL == nil ? "doc.badge.plus" : "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(vm.converterInputURL == nil ? FlatMatTheme.brandAccent : FlatMatTheme.success)
                    Text(vm.converterInputURL?.lastPathComponent ?? "Glisser-déposer ou choisir un fichier / dossier")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("BD : CBZ, CBR, CB7, CBT, PDF, dossier d'images  •  Livres : PDF, TXT, MD, HTML, RTF, DOCX, FB2")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .padding(.horizontal, 14)
                .background(
                    isTargeted ? FlatMatTheme.fillSelected : FlatMatTheme.fillHover,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isTargeted ? FlatMatTheme.accent : FlatMatTheme.separator, lineWidth: isTargeted ? 1.5 : 0.5)
                )
            }
            .buttonStyle(.plain)
            .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
                guard let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    if let url {
                        Task { @MainActor in
                            vm.converterInputURL = url
                            vm.converterTitle = url.deletingPathExtension().lastPathComponent
                            vm.conversionResult = nil
                            vm.conversionError = nil
                        }
                    }
                }
                return true
            }

            // Metadata & Options
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Titre")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField("Titre du livre / BD", text: $vm.converterTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Auteur")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField("Inconnu", text: $vm.converterAuthor)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .frame(width: 170)
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Mode de mise en page")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Picker("", selection: $vm.converterMode) {
                            ForEach(EpubConversionMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Langue")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Picker("", selection: $vm.converterLanguage) {
                            Text("Français (fr)").tag("fr")
                            Text("English (en)").tag("en")
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }
                }

                Toggle(isOn: $vm.converterGrayscale) {
                    Text("Optimiser pour liseuse e-ink (niveaux de gris, fichier allégé)")
                        .font(.system(size: 12.5))
                }
                .toggleStyle(.switch)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)

                if EpubConverter.isKepubifyAvailable {
                    Toggle(isOn: $vm.converterConvertToKepub) {
                        Text("Format KEPUB (.kepub.epub) recommandé pour Kobo")
                            .font(.system(size: 12.5))
                    }
                    .toggleStyle(.switch)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(14)
            .flatMatCard(radius: 8)

            // E-reader (Kobo / USB) card
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(vm.ereader.canSend ? FlatMatTheme.success : FlatMatTheme.textSecondary.opacity(0.45))
                        .frame(width: 8, height: 8)

                    if let device = vm.ereader.device {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(device.model) • \(Magnet.formatBytes(device.freeBytes)) libres")
                                .font(.system(size: 12.5, weight: .semibold))
                            Text("Destination : \(vm.ereader.customDestination?.path ?? device.volume.path)")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    } else if let custom = vm.ereader.customDestination {
                        Text("Dossier : \(custom.path)")
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Text("Aucune liseuse Kobo détectée (branchez en USB)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if vm.ereader.customDestination != nil && vm.ereader.device != nil {
                        Button("Défaut") {
                            vm.ereader.clearCustomDestination()
                        }
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .buttonStyle(.plain)
                    }

                    Button("Dossier liseuse…") {
                        vm.ereader.chooseCustomDestination()
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .buttonStyle(.plain)
                }

                if vm.ereader.device != nil {
                    Toggle(isOn: $vm.converterEjectAfter) {
                        Text("Éjecter la Kobo automatiquement après l'envoi")
                            .font(.system(size: 12))
                    }
                    .toggleStyle(.switch)
                }

                if let err = vm.ereader.sendError {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundStyle(FlatMatTheme.danger)
                }
            }
            .padding(12)
            .flatMatCard(radius: 8)

            if vm.isConverting {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(vm.conversionStatus)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(vm.conversionProgress * 100))%")
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(FlatMatTheme.fillHover)
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(FlatMatTheme.accent)
                                .frame(width: max(4, geo.size.width * min(1, max(0, vm.conversionProgress))))
                        }
                    }
                    .frame(height: 4)
                }
            }

            if let err = vm.conversionError {
                Text(err)
                    .font(.system(size: 12))
                    .foregroundStyle(FlatMatTheme.danger)
            }

            if let res = vm.conversionResult {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(FlatMatTheme.success)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(res.batchOutputURLs.count > 1 ? "\(res.batchOutputURLs.count) fichiers convertis dans \(res.outputURL.lastPathComponent)/" : res.outputURL.lastPathComponent)
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                        Text("\(res.pageOrChapterCount) \(res.resolvedMode == .comicFixedLayout ? "pages" : "chapitres") • \(Magnet.formatBytes(res.outputSizeBytes))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Afficher dans le Finder") {
                        vm.revealConvertedFile()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .buttonStyle(.plain)
                }
                .padding(12)
                .flatMatCard(radius: 8)
            }

            HStack(spacing: 10) {
                Spacer()

                if vm.readyEPUBURL != nil && vm.ereader.canSend {
                    Button {
                        vm.sendConvertedToEReader()
                    } label: {
                        HStack(spacing: 6) {
                            if vm.ereader.isSending {
                                ProgressView().controlSize(.mini)
                            }
                            Text(vm.ereader.isSending ? "Envoi…" : "Envoyer sur \(vm.ereader.activeDestinationName ?? "liseuse")")
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(
                            FlatMatTheme.fillSelected,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.ereader.isSending || vm.isConverting)
                }

                Button {
                    vm.runConversion()
                } label: {
                    Text(vm.isConverting ? "Conversion…" : (vm.converterInputURL?.pathExtension.lowercased() == "epub" ? "Convertir en KEPUB" : "Convertir en EPUB"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(height: 34)
                        .background(
                            (vm.converterInputURL == nil || vm.isConverting)
                                ? FlatMatTheme.accent.opacity(0.45)
                                : FlatMatTheme.accent,
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(vm.converterInputURL == nil || vm.isConverting)
            }
        }
        .padding(24)
        .frame(width: 560)
        .background(FlatMatTheme.floatingBg)
        .socleText()
    }
}

// MARK: - Sliding Portals / Category Catalog Panel (--solid, 8 px radius)

private struct CatalogSidePanel: View {
    @Bindable var vm: SearchViewModel
    @State private var hoveredCatalogID: TorrentResult.ID?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 12.5))
                    .foregroundStyle(FlatMatTheme.brandAccent)
                Text(L10n.t("portals.title", vm.appLanguage))
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                if !vm.isLoadingCatalog && !vm.filteredCatalogResults.isEmpty {
                    Text("\(vm.filteredCatalogResults.count) • \(vm.catalogDurationMs) ms")
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Button {
                    vm.loadCatalog()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5))
                        .frame(width: 26, height: 26)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(vm.isLoadingCatalog)
                .help("Actualiser")

                Button {
                    vm.showCatalogPanel = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 26, height: 26)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 40)

            Rectangle()
                .fill(FlatMatTheme.separator)
                .frame(height: 0.5)

            // Portals row
            HStack(spacing: 4) {
                ForEach(PortalSource.allCases) { portal in
                    let active = vm.selectedPortal == portal
                    Button {
                        vm.selectPortal(portal)
                    } label: {
                        Text(portal.displayName)
                            .font(.system(size: 11, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(
                                active ? FlatMatTheme.fillSelected : FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // Categories wrapping flow (all categories visible without clipping)
            CatalogFlowLayout(spacing: 5) {
                ForEach(vm.selectedPortal.supportedScopes) { scope in
                    let active = vm.selectedCatalogScope == scope
                    Button {
                        vm.selectCatalogScope(scope)
                    } label: {
                        Text(scope.rawValue)
                            .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? .white : .primary)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(
                                active ? FlatMatTheme.accent : FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)

            Rectangle()
                .fill(FlatMatTheme.separator)
                .frame(height: 0.5)

            // Body
            if vm.isLoadingCatalog {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Chargement \(vm.selectedPortal.displayName) — \(vm.selectedCatalogScope.rawValue)…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = vm.catalogError, vm.filteredCatalogResults.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 22))
                        .foregroundStyle(FlatMatTheme.warning)
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                    Button("Réessayer") {
                        vm.loadCatalog()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vm.filteredCatalogResults.isEmpty {
                VStack(spacing: 6) {
                    Text(L10n.t("portals.empty.title", vm.appLanguage))
                        .font(.system(size: 13, weight: .medium))
                    Text(L10n.t("portals.empty.subtitle", vm.appLanguage))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(vm.filteredCatalogResults) { item in
                            catalogRow(item)
                        }

                        if vm.canLoadMoreCatalog {
                            Button {
                                vm.loadMoreCatalog()
                            } label: {
                                HStack(spacing: 6) {
                                    if vm.isLoadingMoreCatalog {
                                        ProgressView().controlSize(.small)
                                    }
                                    Text(vm.isLoadingMoreCatalog ? "…" : L10n.t("portals.more", vm.appLanguage))
                                        .font(.system(size: 12, weight: .medium))
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 32)
                                .background(
                                    FlatMatTheme.fillHover,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(vm.isLoadingMoreCatalog)
                            .padding(.top, 4)
                        }
                    }
                    .padding(8)
                }
            }
        }
        .flatMatSurface(radius: 8)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func catalogRow(_ item: TorrentResult) -> some View {
        let isHovered = hoveredCatalogID == item.id
        let isSelected = vm.selectedID == item.id

        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 12.5, weight: (isHovered || isSelected) ? .semibold : .medium))
                    .foregroundStyle((isHovered || isSelected) ? FlatMatTheme.warning : FlatMatTheme.text)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(item.title)

                HStack(spacing: 6) {
                    Text("▲ \(item.seeders)")
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(item.seeders > 0 ? FlatMatTheme.success : FlatMatTheme.textSecondary)
                    Text("•")
                        .foregroundStyle(.secondary)
                    Text(Magnet.formatBytes(item.sizeBytes))
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    ForEach(item.tags.prefix(2), id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                FlatMatTheme.fillHover,
                                in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                            )
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                vm.downloadResult(item)
            } label: {
                Image(systemName: "arrow.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(FlatMatTheme.accent, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Télécharger")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            isSelected ? FlatMatTheme.fillSelected : (isHovered ? FlatMatTheme.fillHover : FlatMatTheme.cardBg),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(FlatMatTheme.separator, lineWidth: 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { hovering in
            hoveredCatalogID = hovering ? item.id : (hoveredCatalogID == item.id ? nil : hoveredCatalogID)
        }
        .onTapGesture {
            vm.inspectCatalogResult(item)
        }
        .contextMenu {
            Button(L10n.t("action.download", vm.appLanguage)) { vm.downloadResult(item) }
            if TrailerService.isLikelyMovie(item, scope: vm.selectedCatalogScope) {
                Button(L10n.t("action.trailer", vm.appLanguage)) {
                    vm.watchTrailer(for: item)
                }
            }
            Button(L10n.t("action.inspect", vm.appLanguage)) { vm.inspectCatalogResult(item) }
            Divider()
            Button(L10n.t("action.copyMagnet", vm.appLanguage)) { vm.copyToPasteboard(item.magnet, label: "Magnet") }
        }
    }
}

private struct CatalogFlowLayout: Layout {
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 380
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Integrated Sliding Trailer Player (MPlayer-style, Socle Flat Mat 8 px)

private struct TrailerPlayerOverlay: View {
    @Bindable var vm: SearchViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Spacer().frame(width: 72)

                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(FlatMatTheme.warning)

                Text("\(L10n.t("trailer.titlePrefix", vm.appLanguage)) • \(vm.trailerTitle)")
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer()

                if let watchURL = vm.trailerWatchURL {
                    Button {
                        NSWorkspace.shared.open(watchURL)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.up.right.square")
                                .font(.system(size: 11.5))
                            Text(watchURL.host?.contains("dailymotion") == true ? "Dailymotion" : (watchURL.host?.contains("youtube") == true ? "YouTube" : "Ouvrir"))
                                .font(.system(size: 12, weight: .medium))
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    vm.closeTrailerPlayer()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                        Text(L10n.t("action.close", vm.appLanguage))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(FlatMatTheme.fillSelected, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .frame(height: 54)
            .background(FlatMatTheme.solidBg)

            Rectangle()
                .fill(FlatMatTheme.separator)
                .frame(height: 0.5)

            ZStack {
                Color.black

                if vm.isLoadingTrailer {
                    VStack(spacing: 10) {
                        ProgressView()
                        Text(L10n.t("trailer.searching", vm.appLanguage))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                } else if let streamURL = vm.trailerStreamURL {
                    NativeTrailerPlayer(url: streamURL, headers: vm.trailerStreamHeaders)
                } else if let embedURL = vm.trailerEmbedURL {
                    TrailerWebView(url: embedURL, html: vm.trailerEmbedHTML, baseURL: vm.trailerBaseURL)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "film")
                            .font(.system(size: 28))
                            .foregroundStyle(.secondary)
                        Text("Aucune bande-annonce disponible")
                            .font(.system(size: 13.5, weight: .medium))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(FlatMatTheme.windowBg)
    }
}

private struct NativeTrailerPlayer: NSViewRepresentable {
    let url: URL
    let headers: [String: String]

    final class Coordinator {
        var lastURL: String = ""
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .inline
        view.showsFullScreenToggleButton = true
        view.allowsPictureInPicturePlayback = true
        load(in: view, coordinator: context.coordinator)
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        load(in: view, coordinator: context.coordinator)
    }

    static func dismantleNSView(_ view: AVPlayerView, coordinator: Coordinator) {
        view.player?.pause()
        view.player?.replaceCurrentItem(with: nil)
        view.player = nil
        coordinator.lastURL = ""
    }

    private func load(in view: AVPlayerView, coordinator: Coordinator) {
        let key = url.absoluteString
        guard coordinator.lastURL != key else { return }
        coordinator.lastURL = key

        let options: [String: Any] = headers.isEmpty ? [:] : ["AVURLAssetHTTPHeaderFieldsKey": headers]
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: item)
        view.player?.pause()
        view.player = player
        player.play()
    }
}

private struct TrailerWebView: NSViewRepresentable {
    let url: URL
    let html: String?
    let baseURL: URL?

    final class Coordinator {
        var lastKey: String = ""
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        loadContent(in: webView, coordinator: context.coordinator)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        loadContent(in: webView, coordinator: context.coordinator)
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        stopMedia(in: webView)
        coordinator.lastKey = ""
    }

    private static func stopMedia(in webView: WKWebView) {
        webView.stopLoading()
        webView.pauseAllMediaPlayback()
        webView.evaluateJavaScript(
            "document.querySelectorAll('video,audio').forEach(m=>{try{m.pause();m.src='';}catch(e){}});document.querySelectorAll('iframe').forEach(f=>{try{f.src='about:blank';}catch(e){}});"
        )
        webView.loadHTMLString("", baseURL: nil)
    }

    private func loadContent(in webView: WKWebView, coordinator: Coordinator) {
        let key = "\(url.absoluteString)|\(html != nil)"
        guard coordinator.lastKey != key else { return }
        coordinator.lastKey = key
        if let html {
            webView.loadHTMLString(html, baseURL: baseURL)
        } else {
            webView.load(URLRequest(url: url))
        }
    }
}

// MARK: - MKV → MP4 Converter Sheet

private struct MkvConverterSheet: View {
    @Bindable var vm: SearchViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var isDropTargeted = false

    private var completedCount: Int {
        vm.mkvQueue.filter { $0.status == .completed }.count
    }

    private var pendingCount: Int {
        vm.mkvQueue.filter {
            switch $0.status {
            case .queued, .failed: return true
            case .converting, .completed: return false
            }
        }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "film.stack")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(FlatMatTheme.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("mkv.title", vm.appLanguage))
                        .font(.system(size: 15, weight: .semibold))
                    Text(L10n.t("mkv.subtitle", vm.appLanguage))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(L10n.t("action.close", vm.appLanguage)) { dismiss() }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .padding(16)

            Rectangle().fill(FlatMatTheme.separator).frame(height: 0.5)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("mkv.mode.label", vm.appLanguage))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Picker("", selection: $vm.mkvMode) {
                            ForEach(MkvConversionMode.allCases) { mode in
                                Text(L10n.mkvModeLabel(mode, vm.appLanguage)).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .disabled(vm.isConvertingMkvQueue)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("mkv.sub.label", vm.appLanguage))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Picker("", selection: $vm.mkvSubtitleMode) {
                            ForEach(MkvSubtitleMode.allCases) { subMode in
                                Text(L10n.mkvSubLabel(subMode, vm.appLanguage)).tag(subMode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .disabled(vm.isConvertingMkvQueue)
                    }
                }

                Text(L10n.mkvModeDesc(vm.mkvMode, vm.appLanguage))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Text(L10n.t("mkv.outFolder", vm.appLanguage))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(vm.mkvOutputFolder?.path ?? L10n.t("mkv.sameFolder", vm.appLanguage))
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    if vm.mkvOutputFolder != nil {
                        Button(L10n.t("mkv.default", vm.appLanguage)) {
                            vm.mkvOutputFolder = nil
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    Button(L10n.t("mkv.choose", vm.appLanguage)) {
                        vm.pickMkvOutputFolder()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .medium))
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }

                Toggle(L10n.t("mkv.deleteSource", vm.appLanguage), isOn: $vm.mkvDeleteSourceAfterConversion)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))
                    .disabled(vm.isConvertingMkvQueue)

                // Queue container with drag & drop
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Text("\(L10n.t("mkv.queue", vm.appLanguage)) (\(vm.mkvQueue.count))")
                            .font(.system(size: 12, weight: .semibold))
                        if completedCount > 0 {
                            Text("• \(completedCount) \(L10n.t("mkv.done", vm.appLanguage))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(FlatMatTheme.success)
                        }
                        Spacer()
                        if completedCount > 0 {
                            Button(L10n.t("mkv.clearDone", vm.appLanguage)) {
                                vm.clearCompletedMkvItems()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        }
                        if !vm.mkvQueue.isEmpty && !vm.isConvertingMkvQueue {
                            Button(L10n.t("mkv.clearAll", vm.appLanguage)) {
                                vm.clearAllMkvItems()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        }
                        Button {
                            vm.pickMkvFiles()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(L10n.t("mkv.addFiles", vm.appLanguage))
                                    .font(.system(size: 11.5, weight: .medium))
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(FlatMatTheme.fillSelected, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    Rectangle().fill(FlatMatTheme.separator).frame(height: 0.5)

                    if vm.mkvQueue.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "arrow.down.doc")
                                .font(.system(size: 26))
                                .foregroundStyle(.secondary)
                            Text(L10n.t("mkv.dropTitle", vm.appLanguage))
                                .font(.system(size: 13, weight: .medium))
                            Text(L10n.t("mkv.dropSubtitle", vm.appLanguage))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(vm.mkvQueue) { item in
                                    mkvQueueRow(item)
                                }
                            }
                            .padding(10)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isDropTargeted ? FlatMatTheme.fillSelected : FlatMatTheme.fillHover)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            isDropTargeted ? FlatMatTheme.accent : FlatMatTheme.separator,
                            lineWidth: isDropTargeted ? 1.5 : 1
                        )
                )
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    for provider in providers {
                        _ = provider.loadObject(ofClass: URL.self) { url, _ in
                            guard let url else { return }
                            Task { @MainActor in
                                vm.addMkvFiles([url])
                            }
                        }
                    }
                    return true
                }
            }
            .padding(16)

            Rectangle().fill(FlatMatTheme.separator).frame(height: 0.5)

            HStack {
                if MkvConverter.locateBinary("ffmpeg") == nil {
                    Label(L10n.t("mkv.ffmpegMissing", vm.appLanguage), systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(FlatMatTheme.warning)
                } else {
                    Text(L10n.t("mkv.losslessNote", vm.appLanguage))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if vm.isConvertingMkvQueue {
                    Button {
                        vm.cancelMkvQueue()
                    } label: {
                        Text(L10n.t("mkv.stopQueue", vm.appLanguage))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 32)
                            .background(FlatMatTheme.danger, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        vm.startMkvQueue()
                    } label: {
                        Text(pendingCount > 0 ? "\(L10n.t("mkv.convert", vm.appLanguage)) (\(pendingCount))" : L10n.t("mkv.convert", vm.appLanguage))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: 32)
                            .background(
                                pendingCount > 0 ? FlatMatTheme.accent : FlatMatTheme.fillSelected,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(pendingCount == 0)
                }
            }
            .padding(16)
        }
        .frame(width: 720, height: 540)
        .background(FlatMatTheme.solidBg)
    }

    @ViewBuilder
    private func mkvQueueRow(_ item: SearchViewModel.MkvQueueItem) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                statusIcon(for: item.status)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.inputURL.lastPathComponent)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if case .failed(let msg) = item.status {
                        Text(msg)
                            .font(.system(size: 11))
                            .foregroundStyle(FlatMatTheme.danger)
                            .lineLimit(1)
                    } else if let out = item.outputURL {
                        Text("→ \(out.lastPathComponent)")
                            .font(.system(size: 11))
                            .foregroundStyle(FlatMatTheme.success)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if item.status == .converting {
                    Text("\(Int((item.progress * 100).rounded()))%")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(FlatMatTheme.accent)
                }
                if let out = item.outputURL, item.status == .completed {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([out])
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 11.5))
                            .frame(width: 24, height: 24)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Afficher dans le Finder")
                }
                if item.status != .converting {
                    Button {
                        vm.removeMkvItem(item.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(FlatMatTheme.fillHover, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if item.status == .converting || item.status == .completed {
                GeometryReader { barGeo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(FlatMatTheme.separator)
                        Capsule()
                            .fill(item.status == .completed ? FlatMatTheme.success : FlatMatTheme.accent)
                            .frame(width: max(4, barGeo.size.width * CGFloat(item.progress)))
                    }
                }
                .frame(height: 3)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(FlatMatTheme.solidBg, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    @ViewBuilder
    private func statusIcon(for status: SearchViewModel.MkvQueueItem.Status) -> some View {
        switch status {
        case .queued:
            Image(systemName: "clock")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        case .converting:
            ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(FlatMatTheme.success)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(FlatMatTheme.danger)
        }
    }
}
