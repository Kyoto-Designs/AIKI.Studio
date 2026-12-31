import SwiftUI
import WebKit
import AVFoundation

// MARK: - Tema / vidro
struct GlassCard: ViewModifier {
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
    }
}
extension View { func glass(_ r: CGFloat = 24) -> some View { modifier(GlassCard(radius: r)) } }

struct AuroraBackground: View {
    @AppStorage("accentHex") var accentHex = "FF6FAE"
    var body: some View {
        let a = Color(hex: accentHex)
        ZStack {
            Color(red: 0.03, green: 0.04, blue: 0.09).ignoresSafeArea()
            Circle().fill(a.opacity(0.55)).frame(width: 420, height: 420).blur(radius: 110).offset(x: -140, y: -280)
            Circle().fill(Color.blue.opacity(0.45)).frame(width: 460, height: 460).blur(radius: 120).offset(x: 170, y: 60)
            Circle().fill(Color.purple.opacity(0.4)).frame(width: 380, height: 380).blur(radius: 110).offset(x: -120, y: 340)
        }.ignoresSafeArea()
    }
}
extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces); if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0; Scanner(string: s).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
    var hexString: String {
        let c = UIColor(self); var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

// MARK: - Modelos de dados
struct ChatMessage: Identifiable, Codable {
    var id = UUID(); var role: String; var text: String; var date = Date()
}
struct Conversation: Identifiable, Codable {
    var id = UUID(); var title: String; var messages: [ChatMessage] = []; var date = Date()
}
struct Persona: Identifiable, Codable {
    var id = UUID(); var name: String; var icon: String; var prompt: String
}
struct NoteItem: Identifiable, Codable { var id = UUID(); var title: String; var body: String; var date = Date() }

@MainActor final class Store: ObservableObject {
    @Published var conversations: [Conversation] = []
    @Published var personas: [Persona] = []
    @Published var notes: [NoteItem] = []
    @Published var prompts: [String] = []
    init() { load() }
    func load() {
        conversations = Self.read("conversations") ?? []
        personas = Self.read("personas") ?? [
            Persona(name: "Aiki", icon: "sparkles", prompt: "És a Aiki, assistente criativa, direta e útil. Responde em português."),
            Persona(name: "Programador", icon: "chevron.left.forwardslash.chevron.right", prompt: "És um programador sénior. Dá código completo e explica curto."),
            Persona(name: "Professor", icon: "graduationcap", prompt: "Explica como um professor paciente, com exemplos simples."),
            Persona(name: "Designer", icon: "paintpalette", prompt: "És designer de UI. Pensa em layout, cor, tipografia e Liquid Glass."),
            Persona(name: "Poeta", icon: "feather", prompt: "Respondes com poesia curta e imagens bonitas.")]
        notes = Self.read("notes") ?? []
        prompts = Self.read("prompts") ?? ["Cria um app em HTML de uma calculadora bonita",
            "Cria um SVG de um gato astronauta", "Explica buracos negros como se eu tivesse 10 anos",
            "Faz um plano de estudo de 7 dias", "Escreve um poema sobre a meia-noite"]
    }
    static func read<T: Decodable>(_ k: String) -> T? {
        guard let d = UserDefaults.standard.data(forKey: k) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }
    func save() {
        let e = JSONEncoder()
        UserDefaults.standard.set(try? e.encode(conversations), forKey: "conversations")
        UserDefaults.standard.set(try? e.encode(personas), forKey: "personas")
        UserDefaults.standard.set(try? e.encode(notes), forKey: "notes")
        UserDefaults.standard.set(try? e.encode(prompts), forKey: "prompts")
    }
}

// MARK: - Keychain simples
enum Keychain {
    static func set(_ v: String, _ k: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: k]
        SecItemDelete(q as CFDictionary)
        if v.isEmpty { return }
        var add = q; add[kSecValueData as String] = Data(v.utf8)
        SecItemAdd(add as CFDictionary, nil)
    }
    static func get(_ k: String) -> String {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: k,
                                kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data {
            return String(decoding: d, as: UTF8.self)
        }
        return ""
    }
}

// MARK: - WebView (HTML / SVG / JS)
struct WebPreview: UIViewRepresentable {
    var html: String
    func makeUIView(context: Context) -> WKWebView {
        let w = WKWebView(); w.isOpaque = false; w.backgroundColor = .clear; w.scrollView.backgroundColor = .clear
        return w
    }
    func updateUIView(_ w: WKWebView, context: Context) { w.loadHTMLString(html, baseURL: nil) }
}
func wrapHTML(_ body: String) -> String {
    "<meta name='viewport' content='width=device-width,initial-scale=1'><style>body{margin:0;font-family:-apple-system;background:#0b0e1a;color:#fff}svg{width:100%;height:auto}</style>" + body
}
func extractCode(_ text: String, lang: String) -> String? {
    guard let r = text.range(of: "```" + lang) else { return nil }
    let rest = text[r.upperBound...]
    guard let e = rest.range(of: "```") else { return String(rest) }
    return String(rest[..<e.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
}

// MARK: - Voz
final class Speaker {
    static let shared = Speaker(); let synth = AVSpeechSynthesizer()
    func speak(_ t: String) {
        let u = AVSpeechUtterance(string: t); u.voice = AVSpeechSynthesisVoice(language: "pt-PT"); u.rate = 0.52
        synth.speak(u)
    }
    func stop() { synth.stopSpeaking(at: .immediate) }
}
func shareText(_ t: String) {
    let vc = UIActivityViewController(activityItems: [t], applicationActivities: nil)
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first?.rootViewController?.present(vc, animated: true)
}
func fmtBytes(_ n: Int64) -> String { ByteCountFormatter.string(fromByteCount: n, countStyle: .file) }
