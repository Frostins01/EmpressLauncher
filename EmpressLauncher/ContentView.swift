import SwiftUI

struct ContentView: View {
    @StateObject private var installer = Installer()
    @AppStorage("username") private var username = "Player"
    @State private var releasesOnly = true
    @State private var selected: VersionManifest.Entry?
    @State private var alert = false

    var shown: [VersionManifest.Entry] {
        installer.versions.filter { !releasesOnly || $0.type == "release" }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TextField("Ник", text: $username)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Toggle("Только релизы", isOn: $releasesOnly)

                List(shown, selection: $selected) { v in
                    HStack {
                        Text(v.id)
                        Spacer()
                        if installer.isInstalled(v.id) {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                        }
                    }
                    .tag(v)
                }
                .listStyle(.plain)

                if installer.busy { ProgressView(value: installer.progress) }
                Text(installer.status).font(.footnote).foregroundColor(.secondary)

                HStack {
                    Button("Скачать") {
                        if let s = selected { Task { await installer.install(s) } }
                    }
                    .buttonStyle(.bordered)
                    .disabled(selected == nil || installer.busy)

                    Button("Играть") { alert = true }
                        .buttonStyle(.borderedProminent)
                        .disabled(selected == nil || !(selected.map { installer.isInstalled($0.id) } ?? false))
                }
            }
            .padding()
            .navigationTitle("Empress Launcher")
            .task { await installer.loadVersions() }
            .alert("Запуск", isPresented: $alert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Java-рантайм и графический слой подключим следующим шагом.")
            }
        }
    }
}
