import Foundation

/// Édition en cours : la version de développement (`….dev`) a son propre moteur, port et dossiers,
/// ne prend pas le focus au lancement et ne se met jamais à jour seule.
enum AppEnvironment {
    static let isDev = Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true
    static let name = isDev ? "mTORRENT Dev" : "mTORRENT"
    static let supportFolder = isDev ? "mTORRENT-dev" : "mTORRENT"
    static let rpcPort = isDev ? 19092 : 19091
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0" }
}
