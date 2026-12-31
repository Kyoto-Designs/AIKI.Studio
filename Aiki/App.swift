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
        ChatView()
            .tint(Color(hex: "8B7CF6"))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
struct SettingsView: View {
    @AppStorage("previewOn") var previewOn = true
    @AppStorage("provider") var provider = "local"
    @AppStorage("modelName") var modelName = "meta-llama/Llama-3.1-8B-Instruct"
    @AppStorage("endpoint") var endpoint = "https://router.huggingface.co/v1/chat/completions"
    @AppStorage("accentHex") var accentHex = "8B7CF6"
    @State var hfToken = Keychain.get("hfToken")
    @State var apiKey = Keychain.get("apiKey")
    @State var accent = Color(hex: "8B7CF6")
    var body: some View {
        NavigationStack {
            ZStack { AuroraBackground()
                ScrollView { VStack(alignment: .leading, spacing: 16) {
                    Text("Ajustes").font(.title2.weight(.semibold)).foregroundStyle(.white)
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
                            .buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
                    }.padding(14).glass(18)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Aparência").bold().foregroundStyle(.white)
                        ColorPicker("Cor de destaque", selection: $accent)
                            .onChange(of: accent) { _ in accentHex = accent.hexString }
                        HStack { ForEach(["8B7CF6", "7C4DFF", "00C79E", "FF8A3D", "64D2FF"], id: \.self) { h in
                            Button { accentHex = h; accent = Color(hex: h) } label: {
                                Circle().fill(Color(hex: h)).frame(width: 38, height: 38)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: accentHex == h ? 3 : 0))
                            } } }
                    }.padding(14).glass(18).foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Aiki 2.0").bold().foregroundStyle(.white)
                        Text("Um único workspace: chat, modelos, Studio, GitHub e ferramentas.")
                            .font(.caption).foregroundStyle(.white.opacity(0.8))
                        Link("huggingface.co", destination: URL(string: "https://huggingface.co")!)
                        Link("github.com/Kyoto-Designs/AIKI.Studio", destination: URL(string: "https://github.com/Kyoto-Designs/AIKI.Studio")!)
                    }.padding(14).glass(18)
                }.padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity) }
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
