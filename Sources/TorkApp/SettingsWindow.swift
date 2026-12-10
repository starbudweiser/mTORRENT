import AppKit
import SwiftUI
import TorkCore

/// Réglages : mises à jour. Fenêtre unique aux couleurs de l'appli (règle Socle « Fenêtres secondaires »).
@MainActor
enum SettingsWindow {
    private static var window: NSWindow?

    static func show(_ viewModel: SearchViewModel) {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(vm: viewModel).tint(FlatMatTheme.accent))
            host.sizingOptions = [.preferredContentSize]
            let created = NSWindow(contentViewController: host)
            created.styleMask = [.titled, .closable, .fullSizeContentView]
            created.isReleasedWhenClosed = false
            created.titlebarAppearsTransparent = true
            created.titleVisibility = .hidden
            created.backgroundColor = FlatMatTheme.windowBgNS
            created.layoutIfNeeded()
            window = created
        }
        guard let window else { return }
        window.title = L10n.t("settings.title", viewModel.appLanguage)
        window.appearance = viewModel.appearance.nsAppearance
        SecondaryWindow.center(window)
        window.makeKeyAndOrderFront(nil)
    }
}

private struct SettingsView: View {
    @Bindable var vm: SearchViewModel
    @Bindable private var updater = Updater.shared

    private var lang: AppLanguage { vm.appLanguage }

    private var status: String {
        switch updater.state {
        case .idle: return String(format: L10n.t("upd.version", lang), AppEnvironment.version)
        case .checking: return L10n.t("upd.checking", lang)
        case .upToDate: return String(format: L10n.t("upd.uptodate", lang), AppEnvironment.version)
        case .available(let version): return String(format: L10n.t("upd.available", lang), version)
        case .downloading: return L10n.t("upd.downloading", lang)
        case .failed(let key): return String(format: L10n.t("upd.failed", lang), L10n.t(key, lang))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(L10n.t("settings.display", lang))
                .font(.app(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)

            VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(L10n.t("settings.legibleFont", lang))
                    .font(.app(size: 13))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Toggle("", isOn: $vm.legibleFont)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                    .tint(FlatMatTheme.success)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 42)
            .overlay(alignment: .bottom) { separator }
            picker("settings.textSize", value: $vm.textScale, values: Fonts.scales) { "\(Int(($0 * 100).rounded())) %" }
            }
            .background(FlatMatTheme.cardBg, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(FlatMatTheme.separator, lineWidth: 0.5))
            .padding(.bottom, 9)

            section("settings.downloads") {
                picker("limits.down", value: limit(\.downKBs), values: [0, 500, 1000, 2500, 5000, 10000]) { speed($0) }
                separator
                picker("limits.up", value: limit(\.upKBs), values: [0, 50, 100, 500, 1000, 5000]) { speed($0) }
                separator
                picker("limits.ratio", value: limit(\.seedRatio), values: [-1, 0, 1, 2, 3]) {
                    $0 < 0 ? L10n.t("limits.none", lang) : ($0 == 0 ? L10n.t("limits.stopAtEnd", lang) : String(Int($0)))
                }
                separator
                picker("limits.idle", value: limit(\.idleMinutes), values: [0, 30, 60, 240]) {
                    $0 == 0 ? L10n.t("limits.none", lang) : "\($0) min"
                }
            }

            section("settings.after") {
                toggle("auto.mkv", $vm.autoConvertMkv)
                separator
                toggle("auto.books", $vm.autoSendBooks)
            }

            Text(L10n.t("upd.title", lang))
                .font(.app(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text(L10n.t("upd.auto", lang))
                        .font(.app(size: 13))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Toggle("", isOn: $updater.autoUpdate)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                        .tint(FlatMatTheme.success)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 42)

                Rectangle().fill(FlatMatTheme.separator).frame(height: 0.5)

                HStack(spacing: 10) {
                    Text(status)
                        .font(.app(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if case .available(let version) = updater.state {
                        capsule(String(format: L10n.t("upd.install", lang), version), prominent: true) {
                            Task { await updater.install() }
                        }
                        .disabled(updater.busy || AppEnvironment.isDev)
                    } else {
                        capsule(L10n.t("upd.check", lang), prominent: false) {
                            Task { await updater.check() }
                        }
                        .disabled(updater.state == .checking || updater.state == .downloading)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(minHeight: 42)
            }
            .background(FlatMatTheme.cardBg, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(FlatMatTheme.separator, lineWidth: 0.5))

            if case .available = updater.state, updater.busy {
                Text(L10n.t("upd.busy", lang))
                    .font(.app(size: 12))
                    .foregroundStyle(FlatMatTheme.warning)
                    .padding(.horizontal, 8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 38)
        .padding(.bottom, 22)
        .frame(width: Fonts.h(520))
        .fixedSize(horizontal: false, vertical: true)
        .socleText()
        .background(FlatMatTheme.windowBg)
        .ignoresSafeArea()
        .preferredColorScheme(vm.appearance.colorScheme)
        .appFont(vm.legibleFont, vm.textScale)
    }

    private var separator: some View {
        Rectangle().fill(FlatMatTheme.separator).frame(height: 0.5)
    }

    private func section(_ key: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(L10n.t(key, lang))
                .font(.app(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
            VStack(spacing: 0, content: content)
                .background(FlatMatTheme.cardBg, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(FlatMatTheme.separator, lineWidth: 0.5))
        }
        .padding(.bottom, 9)
    }

    private func line(_ key: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            Text(L10n.t(key, lang))
                .font(.app(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            control()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(minHeight: 38)
    }

    private func toggle(_ key: String, _ value: Binding<Bool>) -> some View {
        line(key) {
            Toggle("", isOn: value)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
                .tint(FlatMatTheme.success)
        }
    }

    private func picker<V: Hashable>(_ key: String, value: Binding<V>, values: [V], label: @escaping (V) -> String) -> some View {
        line(key) {
            Picker("", selection: value) {
                ForEach(values, id: \.self) { Text(label($0)).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private func limit<V>(_ path: WritableKeyPath<TransferLimits, V>) -> Binding<V> {
        Binding(
            get: { vm.transmission.limits[keyPath: path] },
            set: { vm.transmission.limits[keyPath: path] = $0 }
        )
    }

    private func speed(_ value: Int) -> String {
        if value == 0 { return L10n.t("limits.none", lang) }
        return value < 1000 ? "\(value) kB/s" : String(format: "%g MB/s", Double(value) / 1000)
    }

    private func capsule(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.app(size: 12, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(prominent ? Color.white : FlatMatTheme.text)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(prominent ? FlatMatTheme.accent : FlatMatTheme.fillHover, in: Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}
