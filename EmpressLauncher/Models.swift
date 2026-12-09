import Foundation

struct VersionManifest: Codable {
    struct Entry: Codable, Identifiable, Hashable {
        let id: String
        let type: String
        let url: URL
    }
    let versions: [Entry]
}

struct FileInfo: Codable {
    let url: URL
    let sha1: String?
    let size: Int?
    let path: String?
}

struct VersionDetail: Codable {
    struct Downloads: Codable { let client: FileInfo }
    struct AssetIndex: Codable { let id: String; let url: URL }
    struct Library: Codable {
        struct Dl: Codable { let artifact: FileInfo? }
        struct Rule: Codable {
            struct OS: Codable { let name: String? }
            let action: String
            let os: OS?
        }
        let name: String
        let downloads: Dl?
        let rules: [Rule]?

        var allowed: Bool {
            guard let rules = rules else { return true }
            var ok = false
            for r in rules where r.os == nil || r.os?.name == "osx" {
                ok = (r.action == "allow")
            }
            return ok
        }
    }
    let id: String
    let mainClass: String?
    let downloads: Downloads
    let assetIndex: AssetIndex
    let libraries: [Library]
}

struct AssetIndexFile: Codable {
    struct Obj: Codable { let hash: String; let size: Int }
    let objects: [String: Obj]
}
