import Foundation
import SimpleTileCore

public enum ConfigSource {
    case loaded(URL)
    case defaultsWritten(URL)
    case defaultsFallback(error: ConfigError, URL)
}

public func resolveConfigPath() -> (path: URL, existed: Bool) {
    let fm = FileManager.default

    let candidates: [URL] = {
        var urls: [URL] = []

        if let xdg = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"], !xdg.isEmpty {
            let xdgBase = URL(fileURLWithPath: xdg)
            urls.append(xdgBase.appendingPathComponent("mac-simple-tile/config.toml"))
        }

        let home = URL(fileURLWithPath: NSHomeDirectory())
        urls.append(home.appendingPathComponent(".config/mac-simple-tile/config.toml"))
        urls.append(home.appendingPathComponent(".mac-simple-tile.toml"))

        return urls
    }()

    for url in candidates {
        if fm.fileExists(atPath: url.path) {
            return (url, true)
        }
    }

    // Default write target: $HOME/.config/mac-simple-tile/config.toml
    let home = URL(fileURLWithPath: NSHomeDirectory())
    return (home.appendingPathComponent(".config/mac-simple-tile/config.toml"), false)
}

public func loadConfig() -> (config: Config, source: ConfigSource) {
    let (path, existed) = resolveConfigPath()

    if existed {
        do {
            let toml = try String(contentsOf: path, encoding: .utf8)
            switch Config.parse(toml: toml) {
            case .success(let cfg):
                return (cfg, .loaded(path))
            case .failure(let err):
                return (Config.default, .defaultsFallback(error: err, path))
            }
        } catch {
            let parseErr = ConfigError.parse(message: error.localizedDescription, line: nil)
            return (Config.default, .defaultsFallback(error: parseErr, path))
        }
    }

    // No config exists — write starter file and return defaults
    do {
        let dir = path.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Config.defaultTOMLText.write(to: path, atomically: true, encoding: .utf8)
    } catch {
        // Can't write — still run from defaults, no crash
    }
    return (Config.default, .defaultsWritten(path))
}
