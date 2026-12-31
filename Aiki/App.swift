import SwiftUI
import AppIntents

@main struct AikiApp: App {
    @StateObject var store = Store()
    var body: some Scene {
        WindowGroup { RootView().environmentObject(store).preferredColorScheme(.dark) }
    }
}
struct RootView: View {
    var body: some View {
        TabView {
            ChatView().tabItem { Label("Chat", systemImage: "sparkles") }
            ModelsView().tabItem { Label("Modelos", systemImage: "cpu") }
            StudioView().tabItem { Label("Studio", systemImage: "paintbrush.pointed") }
            GitHubView().tabItem { Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right") }
            ToolsView().tabItem { Label("Ferramentas", systemImage: "wrench.and.screwdriver") }
            SettingsView().tabItem { Label("Ajustes", systemImage: "gearshape") }
        }.tint(.pink)
    }
}
struct SettingsView: View {
    @AppStorage("previewOn") var previewOn = true
    @AppStorage("provider") var provider = "local"
    @AppStorage("modelName") var modelName = "meta-llama/Llama-3.1-8B-Instruct"
    @AppStorage("endpoint") var endpoint = "https://router.huggingface.co/v1/chat/completions"
    @AppStorage("accentHex") var accentHex = "FF6FAE"
    @State var hfToken = Keychain.get("hfToken")
    @State var apiKey = Keychain.get("apiKey")
    @State var accent = Color.pink
    var body: some View {
        NavigationStack {
            ZStack { AuroraBackground()
                ScrollView { VStack(alignment: .leading, spacing: 16) {
                    Text("⚙️ Ajustes").font(.largeTitle.bold()).foregroundStyle(.white)
                    Group {
                        Toggle("AIki Preview em tempo real", isOn: $previewOn)
                        Text("IA local de regras (~0 MB): relógio mundial com dia/noite, tempo, cálculos, conversões enquanto escreves.")
                            .font(.caption).foregroundStyle(.white.opacity(0.75))
                    }.padding(14).glass(18).foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Motor de chat").bold().foregroundStyle(.white)
                        Picker("", selection: $provider) {
                            Text("Local (0 MB)").tag("local")
                            Text("Hugging Face").tag("hf")
                            Text("API compatível").tag("api")
                        }.pickerStyle(.segmented)
                        TextField("Modelo", text: $modelName).padding(10).glass(14)
                        if provider == "api" { TextField("Endpoint", text: $endpoint).padding(10).glass(14) }
                        SecureField("Token Hugging Face (hf_…)", text: $hfToken).padding(10).glass(14)
                        SecureField("Chave API (OpenAI etc.)", text: $apiKey).padding(10).glass(14)
                        Button("Guardar chaves no Keychain") { Keychain.set(hfToken, "hfToken"); Keychain.set(apiKey, "apiKey") }
                            .buttonStyle(.borderedProminent).tint(.pink)
                    }.padding(14).glass(18)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Aparência Liquid Glass").bold().foregroundStyle(.white)
                        ColorPicker("Cor de destaque (aurora)", selection: $accent)
                            .onChange(of: accent) { _ in accentHex = accent.hexString }
                        HStack { ForEach(["FF6FAE", "7C4DFF", "00C79E", "FF8A3D", "64D2FF"], id: \.self) { h in
                            Button { accentHex = h; accent = Color(hex: h) } label: {
                                Circle().fill(Color(hex: h)).frame(width: 38, height: 38)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: accentHex == h ? 3 : 0))
                            } } }
                    }.padding(14).glass(18).foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { AikiLogo(size: 44); Text("Aiki Studio 1.0").bold() }.foregroundStyle(.white)
                        Text("Chat IA · AIki Preview · Hugging Face · HTML/SVG/JS ao vivo · GitHub · 20+ ferramentas. Feito para o Pan 🖤")
                            .font(.caption).foregroundStyle(.white.opacity(0.8))
                        Link("huggingface.co", destination: URL(string: "https://huggingface.co")!)
                        Link("github.com/Kyoto-Designs/AIKI.Studio", destination: URL(string: "https://github.com/Kyoto-Designs/AIKI.Studio")!)
                    }.padding(14).glass(18)
                }.padding() }
            }.navigationTitle("Ajustes")
            .onAppear { accent = Color(hex: accentHex) }
        }
    }
}
// Atalho Siri / Atalhos: "Perguntar à Aiki"
struct AskAikiIntent: AppIntent {
    static var title: LocalizedStringResource = "Perguntar à Aiki"
    @Parameter(title: "Pergunta") var question: String
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: localAnswer(question))
    }
}
struct AikiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskAikiIntent(), phrases: ["Perguntar à \(.applicationName)"], shortTitle: "Perguntar à Aiki", systemImageName: "sparkles")
    }
}
