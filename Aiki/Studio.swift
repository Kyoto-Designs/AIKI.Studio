import SwiftUI

struct StudioView: View {
    @State var tab = 0
    @State var code = "<h1 style='text-align:center;padding-top:40px'>Olá Aiki ✨</h1><button onclick=\"alert('Funciona!')\" style='display:block;margin:20px auto;padding:14px 24px;border-radius:16px;border:0;background:#FF6FAE;color:#fff;font-size:18px'>Toca</button>"
    @State var svg = "<svg viewBox='0 0 300 300' xmlns='http://www.w3.org/2000/svg'><rect width='300' height='300' fill='#0B0E1A'/><circle cx='150' cy='150' r='90' fill='#FF6FAE'/><text x='150' y='160' fill='#fff' font-size='28' text-anchor='middle' font-family='sans-serif'>Aiki</text></svg>"
    @State var js = "console.log('Olá do Aiki Studio');\n2 + 3 * 4"
    @State var jsOut = ""
    @State var md = "# Título\n\nEscreve **markdown** aqui e vê o preview.\n\n- item um\n- item dois"
    @State var imgPrompt = "um gato astronauta fofo, pixel art, fundo roxo"
    @State var imgData: Data?
    @State var imgBusy = false

    var body: some View {
        NavigationStack {
            ZStack { AuroraBackground()
                VStack(spacing: 12) {
                    Picker("", selection: $tab) {
                        Text("HTML").tag(0); Text("SVG").tag(1); Text("JS").tag(2); Text("Markdown").tag(3); Text("Imagem IA").tag(4)
                    }.pickerStyle(.segmented).padding(.horizontal)
                    ScrollView { VStack(spacing: 14) {
                        switch tab {
                        case 0: editor($code, "HTML"); WebPreview(html: wrapHTML(code)).frame(height: 380).clipShape(RoundedRectangle(cornerRadius: 20))
                        case 1: editor($svg, "SVG"); WebPreview(html: wrapHTML(svg)).frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 20))
                            HStack { ForEach(["coração", "estrela", "lua", "robô"], id: \.self) { s in
                                Button(s) { svg = svgPreset(s) }.buttonStyle(.bordered)
                            } }
                        case 2: editor($js, "JavaScript")
                            Button("▶ Executar") { runJS() }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
                            Text(jsOut).font(.system(.body, design: .monospaced)).frame(maxWidth: .infinity, alignment: .leading).padding().glass(16).foregroundStyle(.white)
                        case 3: editor($md, "Markdown"); WebPreview(html: wrapHTML(mdToHTML(md))).frame(height: 340).clipShape(RoundedRectangle(cornerRadius: 20))
                        default: imageStudio
                        }
                        HStack {
                            Button("Partilhar código") { shareText(tab == 1 ? svg : tab == 2 ? js : tab == 3 ? md : code) }
                            Button("Guardar no GitHub") { NotificationCenter.default.post(name: .aikiGitHub, object: tab == 1 ? svg : code) }
                        }.buttonStyle(.bordered)
                    }.padding(20).frame(maxWidth:680).frame(maxWidth:.infinity) }
                }
            }.navigationTitle("Studio")
        }
    }
    func editor(_ text: Binding<String>, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(label).font(.caption.bold()).foregroundStyle(.white.opacity(0.8))
            TextEditor(text: text).font(.system(.caption, design: .monospaced)).frame(height: 180)
                .scrollContentBackground(.hidden).padding(8).glass(16).foregroundStyle(.white)
        }
    }
    var imageStudio: some View {
        VStack(spacing: 12) {
            TextField("Descreve a imagem…", text: $imgPrompt, axis: .vertical).padding(12).glass(16)
            Button(imgBusy ? "A gerar…" : "🎨 Gerar imagem (HF)") { Task { await genImage() } }
                .buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6")).disabled(imgBusy)
            Text("Usa o token Hugging Face dos Ajustes (modelo FLUX.1-schnell).").font(.caption).foregroundStyle(.white.opacity(0.7))
            if let imgData, let ui = UIImage(data: imgData) {
                Image(uiImage: ui).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 20))
                Button("Guardar nas Fotos") { UIImageWriteToSavedPhotosAlbum(ui, nil, nil, nil) }.buttonStyle(.bordered)
            }
        }
    }
    func genImage() async {
        imgBusy = true; defer { imgBusy = false }
        guard let u = URL(string: "https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-schnell") else { return }
        var req = URLRequest(url: u); req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let token = Keychain.get("hfToken")
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["inputs": imgPrompt])
        if let (d, resp) = try? await URLSession.shared.data(for: req),
           (resp as? HTTPURLResponse)?.statusCode == 200 { imgData = d }
    }
    func runJS() {
        let ctx = JSRunner(); jsOut = ctx.run(js)
    }
    func svgPreset(_ s: String) -> String {
        let shape: String
        switch s {
        case "coração": shape = "<path d='M150 240 C60 170 70 70 150 110 C230 70 240 170 150 240Z' fill='#FF6FAE'/>"
        case "estrela": shape = "<polygon points='150,40 185,125 275,130 205,185 230,270 150,220 70,270 95,185 25,130 115,125' fill='#FFD166'/>"
        case "lua": shape = "<path d='M200 40 A115 115 0 1 0 200 260 A90 90 0 1 1 200 40Z' fill='#FFE9A8'/>"
        default: shape = "<rect x='80' y='90' width='140' height='120' rx='24' fill='#8EC5FF'/><circle cx='120' cy='140' r='14' fill='#0B0E1A'/><circle cx='180' cy='140' r='14' fill='#0B0E1A'/><rect x='120' y='180' width='60' height='10' rx='5' fill='#0B0E1A'/><line x1='150' y1='90' x2='150' y2='55' stroke='#8EC5FF' stroke-width='8'/><circle cx='150' cy='48' r='12' fill='#FF6FAE'/>"
        }
        return "<svg viewBox='0 0 300 300' xmlns='http://www.w3.org/2000/svg'><rect width='300' height='300' fill='#0B0E1A'/>\(shape)</svg>"
    }
}
import JavaScriptCore
final class JSRunner {
    func run(_ code: String) -> String {
        guard let ctx = JSContext() else { return "JS indisponível" }
        var logs: [String] = []
        let log: @convention(block) (String) -> Void = { logs.append($0) }
        ctx.setObject(log, forKeyedSubscript: "aikiLog" as NSString)
        _ = ctx.evaluateScript("console = { log: function(){ aikiLog(Array.from(arguments).join(' ')) } }")
        let result = ctx.evaluateScript(code)
        if let e = ctx.exception { return "Erro: \(e)" }
        var out = logs.joined(separator: "\n")
        if let r = result, !r.isUndefined { out += (out.isEmpty ? "" : "\n") + "→ \(r)" }
        return out.isEmpty ? "(sem saída)" : out
    }
}
func mdToHTML(_ md: String) -> String {
    var html = "<div style='padding:20px;line-height:1.6'>"
    for line in md.components(separatedBy: "\n") {
        var l = line.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        while let r1 = l.range(of: "**"), let r2 = l.range(of: "**", range: r1.upperBound..<l.endIndex) {
            l = l.replacingCharacters(in: r1, with: "<b>").replacingCharacters(in: r2, with: "</b>")
        }
        if l.hasPrefix("### ") { html += "<h3>\(l.dropFirst(4))</h3>" }
        else if l.hasPrefix("## ") { html += "<h2>\(l.dropFirst(3))</h2>" }
        else if l.hasPrefix("# ") { html += "<h1>\(l.dropFirst(2))</h1>" }
        else if l.hasPrefix("- ") { html += "<li>\(l.dropFirst(2))</li>" }
        else if l.isEmpty { html += "<br>" }
        else { html += "<p>\(l)</p>" }
    }
    return html + "</div>"
}
