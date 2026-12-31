import SwiftUI
import PhotosUI
import Vision
import Speech

struct ChatView: View {
    @EnvironmentObject var store: Store
    @AppStorage("previewOn") var previewOn = true
    @AppStorage("provider") var provider = "local"
    @AppStorage("modelName") var modelName = "meta-llama/Llama-3.1-8B-Instruct"
    @AppStorage("endpoint") var endpoint = "https://router.huggingface.co/v1/chat/completions"
    @State var convId: UUID?
    @State var input = ""
    @State var busy = false
    @State var persona = "Aiki"
    @State var showHistory = false
    @State var photo: PhotosPickerItem?
    @State var listening = false
    @State var sheet: String?

    var conv: Conversation? { store.conversations.first { $0.id == convId } }
    var preview: PreviewResult { previewOn ? aikiPreview(input) : PreviewResult() }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                VStack(spacing: 0) {
                    modelBar
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                if conv == nil || conv!.messages.isEmpty { welcome }
                                ForEach(conv?.messages ?? []) { m in bubble(m).id(m.id) }
                                if busy { HStack { ProgressView(); Text("A pensar…").foregroundStyle(.secondary); Spacer() }.padding(.horizontal) }
                            }.padding(.horizontal,20).padding(.vertical,16).frame(maxWidth:680).frame(maxWidth:.infinity)
                        }
                        .onChange(of: conv?.messages.count) { _ in
                            if let last = conv?.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                        }
                    }
                    if preview.kind != .none { AikiPreviewCard(r: preview).padding(.horizontal,20).frame(maxWidth:680).animation(.spring, value: preview.title + preview.value) }
                    composer
                }
            }
            .navigationTitle("Aiki").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { showHistory = true } label: { Image(systemName: "clock.arrow.circlepath") } }
                ToolbarItem(placement: .topBarTrailing) { Button { sheet = "settings" } label: { Image(systemName: "gearshape") } }
                ToolbarItem(placement: .topBarTrailing) { Button { newChat() } label: { Image(systemName: "square.and.pencil") } }
            }
            .sheet(isPresented: $showHistory) { historySheet }
            .sheet(item: Binding(get: { sheet.map { SheetID(id: $0) } }, set: { sheet = $0?.id })) { item in
                Group {
                    switch item.id {
                    case "local": LocalSpikeView()
                    case "models": ModelsView()
                    case "studio": StudioView()
                    case "github": GitHubView()
                    case "tools": ToolsView()
                    default: SettingsView()
                    }
                }.presentationDragIndicator(.visible)
            }
            .onChange(of: photo) { _ in Task { await ocrPhoto() } }
        }
    }
    var modelBar: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(store.personas) { p in Button { persona = p.name } label: { Label(p.name, systemImage: p.icon) } }
                Divider()
                Button { sheet = "models" } label: { Label("Modelos Hugging Face", systemImage: "cpu") }
            } label: {
                HStack(spacing: 6) {
                    Circle().fill(Color(hex: "8B7CF6")).frame(width: 7, height: 7)
                    Text(provider == "local" ? "AIki Preview · local" : modelName).font(.caption.weight(.medium)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption2)
                }.foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color(white: 0.11), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
            }
            Text(persona).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
        }.padding(.horizontal, 20).padding(.vertical, 10).frame(maxWidth: 680)
    }
    var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 48)
            Text("Olá, Pan.").font(.title.weight(.semibold)).foregroundStyle(.white)
            Text("Pergunta, cria HTML ou SVG, escolhe um modelo ou guarda no GitHub — tudo aqui, sem sair da conversa.")
                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) {
                ForEach(store.prompts.prefix(4), id: \.self) { p in
                    Button { input = p } label: {
                        HStack { Text(p).font(.subheadline).multilineTextAlignment(.leading); Spacer(); Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary) }
                        .foregroundStyle(.white).padding(14).frame(maxWidth: .infinity, alignment: .leading).glass(16)
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    func bubble(_ m: ChatMessage) -> some View {
        HStack {
            if m.role == "user" { Spacer(minLength: 48) }
            VStack(alignment: .leading, spacing: 8) {
                Text(m.text).textSelection(.enabled).foregroundStyle(.white)
                if let html = extractCode(m.text, lang: "html") {
                    WebPreview(html: wrapHTML(html)).frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 16))
                    HStack {
                        Button("Partilhar HTML") { shareText(html) }
                        Button("Guardar no GitHub") { NotificationCenter.default.post(name: .aikiGitHub, object: html) }
                    }.font(.caption.bold())
                }
                if let svg = extractCode(m.text, lang: "svg") {
                    WebPreview(html: wrapHTML(svg)).frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 16))
                    Button("Partilhar SVG") { shareText(svg) }.font(.caption.bold())
                }
                if m.role != "user" {
                    HStack(spacing: 16) {
                        Button { UIPasteboard.general.string = m.text } label: { Image(systemName: "doc.on.doc") }
                        Button { Speaker.shared.speak(m.text) } label: { Image(systemName: "speaker.wave.2") }
                        Button { shareText(m.text) } label: { Image(systemName: "square.and.arrow.up") }
                        Text("\(m.text.count / 4) tokens ≈").font(.caption2).foregroundStyle(.secondary)
                    }.foregroundStyle(.white.opacity(0.8))
                }
            }
            .padding(14)
            .background(m.role == "user" ? AnyShapeStyle(LinearGradient(colors: [.pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                                         : AnyShapeStyle(.ultraThinMaterial),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.18)))
            if m.role != "user" { Spacer(minLength: 48) }
        }
    }
    var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button { sheet = "local" } label: { Label("IA Local · Etapa 0", systemImage: "brain") }
                Button { sheet = "models" } label: { Label("Modelos", systemImage: "cpu") }
                Button { sheet = "studio" } label: { Label("Studio HTML / SVG / JS", systemImage: "paintbrush.pointed") }
                Button { sheet = "github" } label: { Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right") }
                Button { sheet = "tools" } label: { Label("Ferramentas", systemImage: "wrench.and.screwdriver") }
                Divider()
                PhotosPicker(selection: $photo, matching: .images) { Label("Foto (ler texto)", systemImage: "photo") }
                Button { Task { await dictate() } } label: { Label(listening ? "A ouvir…" : "Ditar por voz", systemImage: "mic") }
            } label: {
                Image(systemName: "plus").font(.body.weight(.semibold)).foregroundStyle(.white)
                    .frame(width: 38, height: 38).background(Color(white: 0.13), in: Circle())
            }
            TextField("Mensagem para a Aiki", text: $input, axis: .vertical).lineLimit(1...5)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.08)))
            Button { Task { await send() } } label: {
                Image(systemName: "arrow.up").font(.body.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(input.trimmingCharacters(in: .whitespaces).isEmpty ? Color(white: 0.18) : Color(hex: "8B7CF6"), in: Circle())
            }.disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || busy)
        }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: 680)
    }
    var historySheet: some View {
        NavigationStack {
            List {
                ForEach(store.conversations) { c in
                    Button { convId = c.id; showHistory = false } label: {
                        VStack(alignment: .leading) { Text(c.title).bold(); Text("\(c.messages.count) mensagens").font(.caption).foregroundStyle(.secondary) }
                    }
                }.onDelete { idx in idx.forEach { store.conversations.remove(at: $0) }; store.save() }
            }.navigationTitle("Conversas")
            .toolbar { Button("Exportar tudo") {
                if let d = try? JSONEncoder().encode(store.conversations) { shareText(String(decoding: d, as: UTF8.self)) }
            } }
        }
    }
    func newChat() { convId = nil; input = "" }
    func ensureConv(_ first: String) -> UUID {
        if let id = convId { return id }
        let c = Conversation(title: String(first.prefix(40)))
        store.conversations.insert(c, at: 0); convId = c.id; return c.id
    }
    func append(_ m: ChatMessage, to id: UUID) {
        if let i = store.conversations.firstIndex(where: { $0.id == id }) {
            store.conversations[i].messages.append(m); store.save()
        }
    }
    func send() async {
        let q = input.trimmingCharacters(in: .whitespacesAndNewlines); if q.isEmpty { return }
        input = ""; let id = ensureConv(q)
        append(ChatMessage(role: "user", text: q), to: id)
        busy = true; defer { busy = false }
        // pedidos locais de HTML/SVG geram preview mesmo sem modelo
        let low = q.lowercased()
        if provider == "local" && (low.contains("html") || low.contains("svg")) {
            append(ChatMessage(role: "assistant", text: localCreate(q)), to: id); return
        }
        if provider == "local" { append(ChatMessage(role: "assistant", text: localAnswer(q)), to: id); return }
        let sys = store.personas.first { $0.name == persona }?.prompt ?? ""
        let history = (conv?.messages ?? []).suffix(12).map { ["role": $0.role, "content": $0.text] }
        let answer = await callModel(system: sys, history: Array(history))
        append(ChatMessage(role: "assistant", text: answer), to: id)
    }
    func callModel(system: String, history: [[String: String]]) async -> String {
        let key = provider == "hf" ? Keychain.get("hfToken") : Keychain.get("apiKey")
        let urlStr = provider == "hf" ? "https://router.huggingface.co/v1/chat/completions" : endpoint
        guard let url = URL(string: urlStr) else { return "Endpoint inválido em Ajustes." }
        var req = URLRequest(url: url); req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !key.isEmpty { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let body: [String: Any] = ["model": modelName, "messages": [["role": "system", "content": system]] + history,
                                   "max_tokens": 1200, "temperature": 0.7]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (d, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any]
            if let choices = j?["choices"] as? [[String: Any]],
               let msg = choices.first?["message"] as? [String: Any],
               let content = msg["content"] as? String { return content }
            return "O modelo respondeu \(code). Verifica chave/modelo em Ajustes.\n" + String(decoding: d.prefix(300), as: UTF8.self)
        } catch { return "Sem ligação ao modelo: \(error.localizedDescription)" }
    }
    func ocrPhoto() async {
        guard let photo, let data = try? await photo.loadTransferable(type: Data.self),
              let img = UIImage(data: data), let cg = img.cgImage else { return }
        let req = VNRecognizeTextRequest(); req.recognitionLevel = .accurate; req.recognitionLanguages = ["pt-PT", "en-US"]
        try? VNImageRequestHandler(cgImage: cg).perform([req])
        let text = (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        input = text.isEmpty ? "Não consegui ler texto na imagem." : "Lê isto da imagem:\n" + text
    }
    func dictate() async {
        let auth = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        guard auth == .authorized, let rec = SFSpeechRecognizer(locale: Locale(identifier: "pt-PT")) else { return }
        listening = true
        let engine = AVAudioEngine(); let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        let inputNode = engine.inputNode
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputNode.outputFormat(forBus: 0)) { buf, _ in request.append(buf) }
        engine.prepare(); try? engine.start()
        rec.recognitionTask(with: request) { result, error in
            if let r = result { Task { @MainActor in input = r.bestTranscription.formattedString } }
            if error != nil || result?.isFinal == true {
                engine.stop(); inputNode.removeTap(onBus: 0); Task { @MainActor in listening = false }
            }
        }
        try? await Task.sleep(nanoseconds: 8_000_000_000)
        if listening { engine.stop(); inputNode.removeTap(onBus: 0); listening = false }
    }
}
extension Notification.Name { static let aikiGitHub = Notification.Name("aikiGitHub") }

func localCreate(_ q: String) -> String {
    let low = q.lowercased()
    if low.contains("svg") {
        return "Aqui está o teu SVG com preview ao vivo 🎨\n```svg\n<svg viewBox='0 0 300 300' xmlns='http://www.w3.org/2000/svg'><defs><linearGradient id='g' x1='0' y1='0' x2='1' y2='1'><stop offset='0' stop-color='#8B7CF6'/><stop offset='1' stop-color='#5B4BC4'/></linearGradient></defs><rect width='300' height='300' fill='#111114'/><circle cx='150' cy='140' r='80' fill='url(#g)'/><circle cx='120' cy='125' r='12' fill='#fff'/><circle cx='180' cy='125' r='12' fill='#fff'/><path d='M110 175 Q150 205 190 175' stroke='#fff' stroke-width='8' fill='none' stroke-linecap='round'/><text x='150' y='265' fill='#fff' font-size='22' text-anchor='middle' font-family='sans-serif'>Aiki</text></svg>\n```"
    }
    return "Aqui está o teu app HTML com preview ao vivo 📱\n```html\n<!doctype html><html><head><meta name='viewport' content='width=device-width,initial-scale=1'><style>body{font-family:-apple-system;background:#111114;color:#fff;display:grid;place-items:center;height:100vh;margin:0}button{font-size:22px;padding:16px 28px;border:0;border-radius:20px;background:rgba(255,255,255,.25);color:#fff;backdrop-filter:blur(10px)}</style></head><body><div style='text-align:center'><h1 id='n'>0</h1><button onclick='n.textContent=++c'>Toca-me ✨</button></div><script>let c=0</script></body></html>\n```"
}

struct SheetID: Identifiable { var id: String }
