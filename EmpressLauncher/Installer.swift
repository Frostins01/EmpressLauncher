import Foundation

enum Net {
    static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.httpMaximumConnectionsPerHost = 64
        c.timeoutIntervalForRequest = 30
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.urlCache = nil
        return URLSession(configuration: c)
    }()

    static func fetch(_ url: URL, to dest: URL) async throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: dest.path) { return }
        try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        var lastError: Error = URLError(.unknown)
        for _ in 0..<3 {
            do {
                let (tmp, resp) = try await session.download(from: url)
                if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
                    throw URLError(.badServerResponse)
                }
                try? fm.removeItem(at: dest)
                try fm.moveItem(at: tmp, to: dest)
                return
            } catch {
                lastError = error
            }
        }
        throw lastError
    }
}

@MainActor
final class Installer: ObservableObject {
    @Published var versions: [VersionManifest.Entry] = []
    @Published var status = ""
    @Published var progress = 0.0
    @Published var busy = false

    static let manifestURL = URL(string: "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json")!
    private let concurrency = 64

    var root: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Empress", isDirectory: true)
    }

    func loadVersions() async {
        do {
            let (data, _) = try await Net.session.data(from: Self.manifestURL)
            versions = try JSONDecoder().decode(VersionManifest.self, from: data).versions
            status = "Версий: \(versions.count)"
        } catch {
            status = "Ошибка: \(error.localizedDescription)"
        }
    }

    func isInstalled(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: root.appendingPathComponent("versions/\(id)/\(id).jar").path)
    }

    func install(_ entry: VersionManifest.Entry) async {
        busy = true
        progress = 0
        defer { busy = false }
        do {
            let root = self.root
            let vdir = root.appendingPathComponent("versions/\(entry.id)")
            status = "Метаданные версии…"
            let jsonURL = vdir.appendingPathComponent("\(entry.id).json")
            try await Net.fetch(entry.url, to: jsonURL)
            let detail = try JSONDecoder().decode(VersionDetail.self, from: Data(contentsOf: jsonURL))

            let assetIdx = root.appendingPathComponent("assets/indexes/\(detail.assetIndex.id).json")
            try await Net.fetch(detail.assetIndex.url, to: assetIdx)
            let index = try JSONDecoder().decode(AssetIndexFile.self, from: Data(contentsOf: assetIdx))

            var jobs: [(URL, URL)] = []
            jobs.append((detail.downloads.client.url, vdir.appendingPathComponent("\(entry.id).jar")))
            for lib in detail.libraries where lib.allowed {
                if let art = lib.downloads?.artifact, let path = art.path {
                    jobs.append((art.url, root.appendingPathComponent("libraries/\(path)")))
                }
            }
            for obj in index.objects.values {
                let p = String(obj.hash.prefix(2)) + "/" + obj.hash
                if let u = URL(string: "https://resources.download.minecraft.net/\(p)") {
                    jobs.append((u, root.appendingPathComponent("assets/objects/\(p)")))
                }
            }

            let total = jobs.count
            var done = 0
            status = "Скачивание…"

            try await withThrowingTaskGroup(of: Void.self) { group in
                var it = jobs.makeIterator()
                for _ in 0..<concurrency {
                    guard let j = it.next() else { break }
                    group.addTask { try await Net.fetch(j.0, to: j.1) }
                }
                while try await group.next() != nil {
                    done += 1
                    if done % 25 == 0 || done == total {
                        progress = Double(done) / Double(total)
                        status = "Скачано \(done) из \(total)"
                    }
                    if let j = it.next() {
                        group.addTask { try await Net.fetch(j.0, to: j.1) }
                    }
                }
            }
            progress = 1
            status = "Готово: \(entry.id)"
        } catch {
            status = "Ошибка: \(error.localizedDescription)"
        }
    }
}
