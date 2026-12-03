import Foundation

// MARK: - Versión
//
// La versión vive en el archivo VERSION de la raíz del repositorio. build.sh la copia
// al Info.plist (CFBundleShortVersionString), pone como número de build el número de
// commits y guarda el commit en CopitoCommit. Aquí solo se lee.

enum AppVersion {
    private static let info = Bundle.main.infoDictionary ?? [:]

    /// "1.2.0"
    static var short: String { info["CFBundleShortVersionString"] as? String ?? "0.0.0" }
    /// Número de build: commits en el repo cuando se compiló.
    static var build: String { info["CFBundleVersion"] as? String ?? "0" }
    /// Commit corto ("a1b2c3d"), o "" si se compiló fuera de git.
    static var commit: String { info["CopitoCommit"] as? String ?? "" }

    /// "1.2.0 (34)" para el usuario.
    static var display: String { "\(short) (\(build))" }
    /// "1.2.0 (34, a1b2c3d)" para diagnósticos.
    static var full: String { commit.isEmpty ? display : "\(short) (\(build), \(commit))" }

    static let repoURL = URL(string: "https://github.com/santipgv/copito")!
    static var releaseNotesURL: URL {
        URL(string: "https://github.com/santipgv/copito/releases/tag/v\(short)")!
    }
    static var changelogURL: URL {
        URL(string: "https://github.com/santipgv/copito/blob/main/CHANGELOG.md")!
    }

    /// Versión con la que se abrió Copito la última vez ("" la primera vez).
    static var lastLaunched: String {
        get { UserDefaults.standard.string(forKey: "lastVersion") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "lastVersion") }
    }

    /// true si esta es la primera vez que se abre esta versión tras actualizar desde otra.
    static func checkUpdated() -> Bool {
        let previous = lastLaunched
        lastLaunched = short
        return !previous.isEmpty && previous != short
    }
}
