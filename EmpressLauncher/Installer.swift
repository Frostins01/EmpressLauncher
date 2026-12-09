import Foundation

@MainActor
final class Installer: ObservableObject {
    @Published var versions: [VersionManifest.Entry] = []
    @Published var status = ""
    @Published var progress = 0.0
    @Published var busy = false

    static let manifestURL = URL(string: "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json")!

    var root: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Empress", isDirectory: true)
    }

    func loadVersions() async {
        do {
            let (data, _) = try await URLSession.shared.data(from: Self.manifestURL)
            versions = try JSONDecoder().decode(VersionManifest.self, from: data).versions
            status = "Версий: \(versions.count)"
        } catch {
            status = "Ошибка: \(error.localizedDescription)"
        }
    }

    func isInstalled(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: root.appendingPathComponent("versions/\(id)/\(id).jar").path)
    }

    private func download(_ url: URL, to dest: URL) async throws {
        if FileManager.default.fileExists(atPath: dest.path) { return }
        try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        let (tmp, resp) = try await URLSession.shared.download(from: url)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            throw URLError(.badServerResponse)
        }
        try FileManager.default.moveItem(at: tmp, to: dest)
    }

    func install(_ entry: VersionManifest.Entry) async {
        busy = true
        progress = 0
        defer { busy = false }
        do {
            let vdir = root.appendingPathComponent("versions/\(entry.id)")
            status = "Метаданные версии…"
            let jsonURL = vdir.appendingPathComponent("\(entry.id).json")
            try await download(entry.url, to: jsonURL)
            let detail = try JSONDecoder().decode(VersionDetail.self, from: Data(contentsOf: jsonURL))

            let libs = detail.libraries.filter { $0.allowed }.compactMap { $0.downloads?.artifact }
            let assetIdx = root.appendingPathComponent("assets/indexes/\(detail.assetIndex.id).json")
            try await download(detail.assetIndex.url, to: assetIdx)
            let index = try JSONDecoder().decode(AssetIndexFile.self, from: Data(contentsOf: assetIdx))

            let total = Double(libs.count + index.objects.count + 1)
            var done = 0.0

            status = "Клиент…"
            try await download(detail.downloads.client.url, to: vdir.appendingPathComponent("\(entry.id).jar"))
            done += 1; progress = done / total

            status = "Библиотеки…"
            for lib in libs {
                guard let path = lib.path else { continue }
                try await download(lib.url, to: root.appendingPathComponent("libraries/\(path)"))
                done += 1; progress = done / total
            }

            status = "Ассеты…"
            var batch: [(String, URL)] = []
            for (_, o) in index.objects {
                let p = String(o.hash.prefix(2)) + "/" + o.hash
                batch.append((p, URL(string: "https://resources.download.minecraft.net/\(p)")!))
            }
            for chunk in stride(from: 0, to: batch.count, by: 16) {
                let slice = batch[chunk..<min(chunk + 16, batch.count)]
                try await withThrowingTaskGroup(of: Void.self) { group in
                    for (p, u) in slice {
                        let dest = root.appendingPathComponent("assets/objects/\(p)")
                        group.addTask { try await self.download(u, to: dest) }
                    }
                    try await group.waitForAll()
                }
                done += Double(slice.count); progress = done / total
            }
            status = "Готово: \(entry.id)"
        } catch {
            status = "Ошибка: \(error.localizedDescription)"
        }
    }
}
