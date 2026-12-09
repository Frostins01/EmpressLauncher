 import SwiftUI

extension View {
    @ViewBuilder
    func glass(cornerRadius: CGFloat = 24, tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let base: Glass = interactive ? Glass.regular.interactive() : Glass.regular
            let g: Glass = tint == nil ? base : base.tint(tint)
            self.glassEffect(g, in: .rect(cornerRadius: cornerRadius))
        } else {
            self.frostedFallback(cornerRadius: cornerRadius, tint: tint)
        }
        #else
        self.frostedFallback(cornerRadius: cornerRadius, tint: tint)
        #endif
    }

    func frostedFallback(cornerRadius: CGFloat, tint: Color?) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill((tint ?? .clear).opacity(0.35))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.05)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1
                    )
            )
    }
}

struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.07, green: 0.03, blue: 0.22),
                         Color(red: 0.30, green: 0.10, blue: 0.55),
                         Color(red: 0.75, green: 0.25, blue: 0.60)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color.pink.opacity(0.55)).frame(width: 300).blur(radius: 80).offset(x: 130, y: -260)
            Circle().fill(Color.blue.opacity(0.50)).frame(width: 320).blur(radius: 90).offset(x: -140, y: 80)
            Circle().fill(Color.purple.opacity(0.60)).frame(width: 280).blur(radius: 80).offset(x: 120, y: 330)
        }
        .ignoresSafeArea()
    }
}

struct VersionRow: View {
    let v: VersionManifest.Entry
    let installed: Bool
    let selected: Bool

    var kind: String {
        switch v.type {
        case "release": return "Релиз"
        case "snapshot": return "Снапшот"
        default: return "Старая версия"
        }
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(v.id).font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                Text(kind).font(.caption).foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
            if installed {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            } else if selected {
                Image(systemName: "circle.inset.filled").foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glass(cornerRadius: 18, tint: selected ? Color.purple.opacity(0.7) : nil, interactive: true)
    }
}

struct GlassButton: View {
    let title: String
    let icon: String
    var tint: Color? = nil
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .glass(cornerRadius: 22, tint: tint, interactive: true)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.4)
        .disabled(!enabled)
    }
}

struct ContentView: View {
    @StateObject private var installer = Installer()
    @AppStorage("username") private var username = "Player"
    @AppStorage("server") private var server = ""
    @State private var releasesOnly = true
    @State private var selected: VersionManifest.Entry?
    @State private var showAlert = false
    @State private var launchNote = ""
    @State private var jitOn = false

    var shown: [VersionManifest.Entry] {
        installer.versions.filter { !releasesOnly || $0.type == "release" }
    }

    var canPlay: Bool {
        guard let s = selected else { return false }
        return installer.isInstalled(s.id)
    }

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "crown.fill").font(.title).foregroundStyle(.white)
                    Text("Empress")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.top, 8)

                HStack(spacing: 8) {
                    Circle()
                        .fill(jitOn ? Color.green : Color.red)
                        .frame(width: 10, height: 10)
                    Text(jitOn ? "JIT включён" : "JIT выключен")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer()
                }

                TextField("Ник", text: $username)
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .glass(cornerRadius: 18)

                TextField("Сервер (например, play.example.com:25565)", text: $server)
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .glass(cornerRadius: 18)

                Picker("", selection: $releasesOnly) {
                    Text("Релизы").tag(true)
                    Text("Все версии").tag(false)
                }
                .pickerStyle(.segmented)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { v in
                            VersionRow(v: v,
                                       installed: installer.isInstalled(v.id),
                                       selected: selected == v)
                                .onTapGesture { selected = v }
                        }
                    }
                    .padding(.vertical, 4)
                }

                VStack(spacing: 8) {
                    if installer.busy {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.18))
                                Capsule()
                                    .fill(LinearGradient(colors: [.pink, .purple],
                                                         startPoint: .leading, endPoint: .trailing))
                                    .frame(width: geo.size.width * installer.progress)
                            }
                        }
                        .frame(height: 8)
                    }
                    Text(installer.status)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.7))
                }

                HStack(spacing: 12) {
                    GlassButton(title: "Скачать", icon: "arrow.down.circle",
                                enabled: selected != nil && !installer.busy) {
                        if let s = selected { Task { await installer.install(s) } }
                    }
                    GlassButton(title: "Играть", icon: "play.fill",
                                tint: Color.purple.opacity(0.8),
                                enabled: canPlay) {
                        launchNote = Launcher.prepare(root: installer.root,
                                                      version: selected?.id ?? "",
                                                      name: username,
                                                      server: server)
                        showAlert = true
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 8)
        }
        .preferredColorScheme(.dark)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            jitOn = JIT.debuggerAttached
        }
        .task { await installer.loadVersions() }
        .alert("Запуск", isPresented: $showAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(launchNote)
        }
    }
}
