import Foundation
import CryptoKit

struct LaunchPlan: Codable {
    var mainClass: String
    var jvmArgs: [String]
    var classpath: [String]
    var gameArgs: [String]
}

enum Launcher {
    static func offlineUUID(_ name: String) -> String {
        var d = Array(Insecure.MD5.hash(data: Data("OfflinePlayer:\(name)".utf8)))
        d[6] = (d[6] & 0x0f) | 0x30
        d[8] = (d[8] & 0x3f) | 0x80
        let c = Array(d.map { String(format: "%02x", $0) }.joined())
        func s(_ a: Int, _ b: Int) -> String { String(c[a..<b]) }
        return "\(s(0,8))-\(s(8,12))-\(s(12,16))-\(s(16,20))-\(s(20,32))"
    }

    static func validName(_ n: String) -> Bool {
        n.count >= 3 && n.count <= 16 &&
        n.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
    }

    static func plan(root: URL, version: String, name: String, server: String) throws -> LaunchPlan {
        let vdir = root.appendingPathComponent("versions/\(version)")
        let data = try Data(contentsOf: vdir.appendingPathComponent("\(version).json"))
        let detail = try JSONDecoder().decode(VersionDetail.self, from: data)
        let raw = (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]

        var cp: [String] = []
        for lib in detail.libraries where lib.allowed {
            if let p = lib.downloads?.artifact?.path {
                cp.append(root.appendingPathComponent("libraries/\(p)").path)
            }
        }
        cp.append(vdir.appendingPathComponent("\(version).jar").path)

        var tokens: [String] = []
        if let args = raw["arguments"] as? [String: Any], let game = args["game"] as? [Any] {
            tokens = game.compactMap { $0 as? String }
        } else if let legacy = raw["minecraftArguments"] as? String {
            tokens = legacy.split(separator: " ").map(String.init)
        }

        let gameDir = root.appendingPathComponent("game")
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        let vars: [String: String] = [
            "auth_player_name": name,
            "version_name": version,
            "game_directory": gameDir.path,
            "assets_root": root.appendingPathComponent("assets").path,
            "game_assets": root.appendingPathComponent("assets").path,
            "assets_index_name": detail.assetIndex.id,
            "auth_uuid": offlineUUID(name),
            "auth_access_token": "0",
            "auth_session": "0",
            "auth_xuid": "0",
            "clientid": "0",
            "user_type": "legacy",
            "version_type": "release",
            "user_properties": "{}"
        ]
        tokens = tokens.map { t in
            var r = t
            for (k, v) in vars { r = r.replacingOccurrences(of: "${\(k)}", with: v) }
            return r
        }

        let s = server.trimmingCharacters(in: .whitespaces)
        if !s.isEmpty {
            let parts = s.split(separator: ":", maxSplits: 1).map(String.init)
            let host = parts[0]
            let port = parts.count > 1 ? parts[1] : "25565"
            let minor = Int(version.split(separator: ".").dropFirst().first ?? "") ?? 0
            if minor >= 20 {
                tokens += ["--quickPlayMultiplayer", "\(host):\(port)"]
            } else {
                tokens += ["--server", host, "--port", port]
            }
        }

        let mainClass = detail.mainClass ?? (raw["mainClass"] as? String) ?? "net.minecraft.client.main.Main"
        return LaunchPlan(
            mainClass: mainClass,
            jvmArgs: ["-Xmx1536M", "-Djava.library.path=\(root.path)/natives"],
            classpath: cp,
            gameArgs: tokens
        )
    }

    static func prepare(root: URL, version: String, name: String, server: String) -> String {
        guard validName(name) else { return "Ник: 3–16 символов, латиница, цифры и _." }
        do {
            let p = try plan(root: root, version: version, name: name, server: server)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted]
            try enc.encode(p).write(to: root.appendingPathComponent("versions/\(version)/launch.json"))
            return "Команда запуска для \(name) готова. Сам Minecraft заработает, когда подключим Java и графику."
        } catch {
            return "Ошибка: \(error.localizedDescription)"
        }
    }
}
