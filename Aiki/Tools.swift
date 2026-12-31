import SwiftUI
import CoreImage.CIFilterBuiltins

struct ToolsView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ZStack { AuroraBackground()
                ScrollView { LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    tool("timer", "Pomodoro", "Foco 25 min") { PomodoroView() }
                    tool("note.text", "Notas", "Bloco rápido") { NotesView() }
                    tool("qrcode", "QR Code", "Gerar código") { QRView() }
                    tool("paintpalette", "Paleta", "Cores harmónicas") { PaletteView() }
                    tool("rectangle.on.rectangle.angled", "Flashcards", "Do teu texto") { FlashcardsView() }
                    tool("text.redaction", "Resumir", "Resumo local") { SummarizeView() }
                    tool("character.bubble", "Tradutor", "PT ↔ EN rápido") { TranslateView() }
                    tool("magnifyingglass", "Pesquisa web", "DuckDuckGo") { WebSearchView() }
                    tool("person.2", "Personas", "Agentes teus") { PersonasView() }
                    tool("list.bullet.rectangle", "Prompts", "Biblioteca") { PromptsView() }
                    tool("folder", "Ficheiros", "Documentos do app") { FilesView() }
                    tool("clock", "Relógios", "Mundo ao vivo") { WorldClocksView() }
                }.padding(20).frame(maxWidth:680).frame(maxWidth:.infinity) }
            }.navigationTitle("Ferramentas")
        }
    }
    func tool<D: View>(_ icon: String, _ title: String, _ sub: String, @ViewBuilder dest: () -> D) -> some View {
        NavigationLink { dest() } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.title).foregroundStyle(Color(hex: "8B7CF6"))
                Text(title).bold().foregroundStyle(.white)
                Text(sub).font(.caption).foregroundStyle(.white.opacity(0.7))
            }.frame(maxWidth: .infinity, alignment: .leading).padding(16).glass(20)
        }
    }
}
func toolPage<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
    ZStack { AuroraBackground(); ScrollView { VStack(alignment: .leading, spacing: 14) { content() }.padding(20).frame(maxWidth:680).frame(maxWidth:.infinity) } }
        .navigationTitle(title)
}

struct PomodoroView: View {
    @State var seconds = 25 * 60; @State var running = false
    let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        toolPage("Pomodoro") {
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                .font(.system(size: 72, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .frame(maxWidth: .infinity)
            ProgressView(value: Double(25 * 60 - seconds), total: Double(25 * 60)).tint(Color(hex: "8B7CF6"))
            HStack {
                Button(running ? "Pausar" : "Começar") { running.toggle() }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
                Button("Repor") { seconds = 25 * 60; running = false }.buttonStyle(.bordered)
                Button("5 min") { seconds = 5 * 60 }.buttonStyle(.bordered)
            }
        }.onReceive(tick) { _ in if running && seconds > 0 { seconds -= 1; if seconds == 0 { running = false } } }
    }
}
struct NotesView: View {
    @EnvironmentObject var store: Store
    @State var title = ""; @State var bodyText = ""
    var body: some View {
        toolPage("Notas") {
            TextField("Título", text: $title).padding(12).glass(16)
            TextEditor(text: $bodyText).frame(height: 120).scrollContentBackground(.hidden).padding(8).glass(16)
            Button("Guardar nota") {
                store.notes.insert(NoteItem(title: title.isEmpty ? "Nota" : title, body: bodyText), at: 0)
                store.save(); title = ""; bodyText = ""
            }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
            ForEach(store.notes) { n in
                VStack(alignment: .leading) { Text(n.title).bold().foregroundStyle(.white); Text(n.body).foregroundStyle(.white.opacity(0.85)) }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).glass(16)
                    .contextMenu { Button("Partilhar") { shareText(n.title + "\n" + n.body) }
                        Button("Apagar", role: .destructive) { store.notes.removeAll { $0.id == n.id }; store.save() } }
            }
        }
    }
}
struct QRView: View {
    @State var text = "https://huggingface.co"
    var body: some View {
        toolPage("QR Code") {
            TextField("Texto ou link", text: $text).padding(12).glass(16)
            if let img = qrImage(text) {
                Image(uiImage: img).interpolation(.none).resizable().scaledToFit()
                    .frame(maxWidth: 260).aspectRatio(1, contentMode: .fit).padding().background(.white, in: RoundedRectangle(cornerRadius: 20))
                    .frame(maxWidth: .infinity)
                Button("Partilhar") { shareText(text) }.buttonStyle(.bordered)
            }
        }
    }
    func qrImage(_ s: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator(); f.message = Data(s.utf8)
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
struct PaletteView: View {
    @State var base = Color(hex: "8B7CF6")
    var body: some View {
        toolPage("Paleta") {
            ColorPicker("Cor base", selection: $base).foregroundStyle(.white).padding(12).glass(16)
            ForEach(Array(palette.enumerated()), id: \.offset) { _, c in
                HStack { RoundedRectangle(cornerRadius: 12).fill(c).frame(width: 56, height: 56)
                    Text("#" + c.hexString).font(.system(.body, design: .monospaced)).foregroundStyle(.white)
                    Spacer(); Button("Copiar") { UIPasteboard.general.string = "#" + c.hexString } }
                    .padding(10).glass(16)
            }
            Button("🎲 Aleatória") { base = Color(red: .random(in: 0...1), green: .random(in: 0...1), blue: .random(in: 0...1)) }
                .buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
        }
    }
    var palette: [Color] {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(base).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return [0, 0.08, 0.5, 0.58, 0.33].map { Color(hue: (h + $0).truncatingRemainder(dividingBy: 1), saturation: s, brightness: b) }
            + [Color(hue: h, saturation: s * 0.45, brightness: min(1, b * 1.15)), Color(hue: h, saturation: min(1, s * 1.2), brightness: b * 0.55)]
    }
}
struct FlashcardsView: View {
    @State var text = "Fotossíntese: processo das plantas que transforma luz em energia.\nGravidade: força que atrai massas."
    @State var cards: [(String, String)] = []; @State var idx = 0; @State var flipped = false
    var body: some View {
        toolPage("Flashcards") {
            Text("Uma linha por cartão, formato  frente: verso").font(.caption).foregroundStyle(.white.opacity(0.8))
            TextEditor(text: $text).frame(height: 130).scrollContentBackground(.hidden).padding(8).glass(16)
            Button("Criar cartões") {
                cards = text.components(separatedBy: "\n").compactMap { line in
                    let p = line.components(separatedBy: ":"); return p.count >= 2 ? (p[0], p.dropFirst().joined(separator: ":")) : nil
                }; idx = 0; flipped = false
            }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
            if !cards.isEmpty {
                Button { withAnimation(.spring) { flipped.toggle() } } label: {
                    Text(flipped ? cards[idx].1 : cards[idx].0).font(.title3.bold()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 170).padding().glass(24)
                        .rotation3DEffect(.degrees(flipped ? 360 : 0), axis: (0, 1, 0))
                }
                HStack {
                    Button("← Anterior") { idx = max(0, idx - 1); flipped = false }
                    Spacer(); Text("\(idx + 1)/\(cards.count)").foregroundStyle(.white); Spacer()
                    Button("Seguinte →") { idx = min(cards.count - 1, idx + 1); flipped = false }
                }.buttonStyle(.bordered)
            }
        }
    }
}
struct SummarizeView: View {
    @State var text = ""; @State var out = ""
    var body: some View {
        toolPage("Resumir (local)") {
            TextEditor(text: $text).frame(height: 200).scrollContentBackground(.hidden).padding(8).glass(16)
            Button("Resumir") { out = summarize(text) }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
            if !out.isEmpty { Text(out).foregroundStyle(.white).padding().glass(16) }
        }
    }
    func summarize(_ t: String) -> String {
        let sentences = t.components(separatedBy: ". ").filter { $0.count > 20 }
        if sentences.count <= 3 { return t }
        let words = t.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted)
        var freq: [String: Int] = [:]; words.forEach { if $0.count > 4 { freq[$0, default: 0] += 1 } }
        let scored = sentences.enumerated().map { i, s in
            (i, s, s.lowercased().components(separatedBy: " ").reduce(0) { $0 + (freq[$1] ?? 0) })
        }
        return scored.sorted { $0.2 > $1.2 }.prefix(3).sorted { $0.0 < $1.0 }.map { $0.1 }.joined(separator: ". ") + "."
    }
}
struct TranslateView: View {
    @State var text = "ola"; @State var out = ""
    var body: some View {
        toolPage("Tradutor rápido") {
            TextField("Palavra PT ou EN", text: $text).padding(12).glass(16)
                .onChange(of: text) { _ in out = dictPTEN[text.lowercased()] ?? "" }
            Text(out.isEmpty ? "— (dicionário local; para frases usa o chat)" : out)
                .font(.title2.bold()).foregroundStyle(.white).padding().glass(16)
        }
    }
}
struct WebSearchView: View {
    @State var q = ""; @State var out = ""
    var body: some View {
        toolPage("Pesquisa web") {
            HStack { TextField("Pesquisar…", text: $q).padding(12).glass(16)
                Button("Ir") { Task { await search() } }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6")) }
            if !out.isEmpty { Text(out).foregroundStyle(.white).padding().glass(16) }
        }
    }
    func search() async {
        guard let e = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let u = URL(string: "https://api.duckduckgo.com/?q=\(e)&format=json&no_html=1"),
              let (d, _) = try? await URLSession.shared.data(from: u),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { out = "Sem ligação."; return }
        let abs = j["AbstractText"] as? String ?? ""
        let topics = (j["RelatedTopics"] as? [[String: Any]] ?? []).prefix(5).compactMap { $0["Text"] as? String }
        out = ([abs] + topics).filter { !$0.isEmpty }.joined(separator: "\n\n")
        if out.isEmpty { out = "Sem resposta instantânea — tenta outra pergunta." }
    }
}
struct PersonasView: View {
    @EnvironmentObject var store: Store
    @State var name = ""; @State var prompt = ""
    var body: some View {
        toolPage("Personas / Agentes") {
            ForEach(store.personas) { p in
                VStack(alignment: .leading) { Label(p.name, systemImage: p.icon).bold().foregroundStyle(.white)
                    Text(p.prompt).font(.caption).foregroundStyle(.white.opacity(0.8)) }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).glass(16)
                    .contextMenu { Button("Apagar", role: .destructive) { store.personas.removeAll { $0.id == p.id }; store.save() } }
            }
            TextField("Nome da persona", text: $name).padding(12).glass(16)
            TextField("Instrução (system prompt)", text: $prompt, axis: .vertical).padding(12).glass(16)
            Button("Adicionar persona") {
                store.personas.append(Persona(name: name, icon: "sparkles", prompt: prompt)); store.save(); name = ""; prompt = ""
            }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6")).disabled(name.isEmpty)
        }
    }
}
struct PromptsView: View {
    @EnvironmentObject var store: Store
    @State var new = ""
    var body: some View {
        toolPage("Biblioteca de prompts") {
            ForEach(store.prompts, id: \.self) { p in
                HStack { Text(p).foregroundStyle(.white); Spacer()
                    Button { UIPasteboard.general.string = p } label: { Image(systemName: "doc.on.doc") } }
                    .padding(12).glass(16)
                    .contextMenu { Button("Apagar", role: .destructive) { store.prompts.removeAll { $0 == p }; store.save() } }
            }
            HStack { TextField("Novo prompt…", text: $new).padding(12).glass(16)
                Button("＋") { store.prompts.append(new); store.save(); new = "" }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6")) }
        }
    }
}
struct FilesView: View {
    @State var files: [(String, Int64)] = []
    var body: some View {
        toolPage("Ficheiros do app") {
            if files.isEmpty { Text("Vazio. Modelos baixados aparecem aqui.").foregroundStyle(.white.opacity(0.8)) }
            ForEach(files, id: \.0) { f in
                HStack { Text(f.0).foregroundStyle(.white).lineLimit(1); Spacer(); Text(fmtBytes(f.1)).foregroundStyle(.secondary) }
                    .padding(12).glass(16)
            }
        }.task { load() }
    }
    func load() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var out: [(String, Int64)] = []
        if let en = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let f as URL in en {
                let size = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                if size > 0 { out.append((f.path.replacingOccurrences(of: dir.path + "/", with: ""), Int64(size))) }
            }
        }
        files = out.sorted { $0.1 > $1.1 }
    }
}
struct WorldClocksView: View {
    @State var now = Date()
    let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        toolPage("Relógios do mundo") {
            ForEach(Array(cityTZ.filter { ["japao", "lisboa", "berlim", "italia", "londres", "nova york", "sao paulo", "coreia", "australia"].contains($0.0) }.enumerated()), id: \.offset) { _, c in
                AikiPreviewCard(r: PreviewResult(kind: .clock, title: c.1, tz: c.2, city: c.1))
            }
        }.onReceive(tick) { now = $0 }
    }
}
