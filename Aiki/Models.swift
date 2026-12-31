import SwiftUI

struct HFModel: Identifiable {
    var id: String; var downloads: Int; var likes: Int; var pipeline: String
}
struct LocalModel: Identifiable { var id: String { name }; var name: String; var size: Int64; var url: URL }

struct ModelsView: View {
    @AppStorage("modelName") var modelName = "meta-llama/Llama-3.1-8B-Instruct"
    @AppStorage("provider") var provider = "local"
    @State var query = ""
    @State var pipeline = "text-generation"
    @State var models: [HFModel] = []
    @State var loading = false
    @State var local: [LocalModel] = []
    @State var progress: [String: Double] = [:]
    let pipelines = ["text-generation", "text-to-image", "automatic-speech-recognition", "translation", "summarization", "image-classification"]
    let featured = ["meta-llama/Llama-3.1-8B-Instruct", "Qwen/Qwen2.5-7B-Instruct", "mistralai/Mistral-7B-Instruct-v0.3",
                    "google/gemma-2-9b-it", "microsoft/Phi-3.5-mini-instruct", "HuggingFaceTB/SmolLM2-1.7B-Instruct",
                    "black-forest-labs/FLUX.1-schnell", "stabilityai/stable-diffusion-xl-base-1.0"]

    var body: some View {
        NavigationStack {
            ZStack { AuroraBackground()
                ScrollView { VStack(alignment: .leading, spacing: 16) {
                    Text("Hugging Face").font(.title2.weight(.semibold)).foregroundStyle(.white)
                    Text("Pesquisa, usa na nuvem ou baixa ficheiros (GGUF etc.) para o iPhone. Modelo ativo: \(modelName)")
                        .foregroundStyle(.white.opacity(0.8))
                    HStack {
                        TextField("Pesquisar modelos…", text: $query).padding(12).glass(16)
                        Button { Task { await search() } } label: { Image(systemName: "magnifyingglass.circle.fill").font(.system(size: 34)).foregroundStyle(Color(hex: "8B7CF6")) }
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { ForEach(pipelines, id: \.self) { p in
                            Button(p) { pipeline = p; Task { await search() } }
                                .font(.caption.bold()).padding(8)
                                .background(pipeline == p ? Color(hex: "8B7CF6") : Color.white.opacity(0.12), in: Capsule()).foregroundStyle(.white)
                        } }
                    }
                    if loading { ProgressView().tint(.white) }
                    Text("Em destaque").font(.headline).foregroundStyle(.white)
                    ForEach(featured, id: \.self) { id in modelRow(HFModel(id: id, downloads: 0, likes: 0, pipeline: pipeline)) }
                    if !models.isEmpty { Text("Resultados").font(.headline).foregroundStyle(.white) }
                    ForEach(models) { modelRow($0) }
                    Text("No iPhone (\(fmtBytes(local.reduce(0) { $0 + $1.size })))").font(.headline).foregroundStyle(.white)
                    if local.isEmpty { Text("Nenhum modelo baixado ainda.").foregroundStyle(.white.opacity(0.7)) }
                    ForEach(local) { m in
                        HStack { VStack(alignment: .leading) { Text(m.name).foregroundStyle(.white).lineLimit(1); Text(fmtBytes(m.size)).font(.caption).foregroundStyle(.secondary) }
                            Spacer()
                            Button(role: .destructive) { try? FileManager.default.removeItem(at: m.url); refreshLocal() } label: { Image(systemName: "trash") }
                        }.padding(12).glass(16)
                    }
                }.padding(20).frame(maxWidth:680).frame(maxWidth:.infinity) }
            }
            .navigationTitle("Modelos")
            .task { refreshLocal(); await search() }
        }
    }
    func modelRow(_ m: HFModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(m.id).bold().foregroundStyle(.white)
            if m.downloads > 0 { Text("⬇ \(m.downloads) · ❤ \(m.likes) · \(m.pipeline)").font(.caption).foregroundStyle(.white.opacity(0.7)) }
            if let p = progress[m.id] { ProgressView(value: p).tint(Color(hex: "8B7CF6")) }
            HStack {
                Button("Usar no chat") { modelName = m.id; provider = "hf" }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
                Button("Baixar ficheiros") { Task { await download(m.id) } }.buttonStyle(.bordered)
                Link("HF ↗", destination: URL(string: "https://huggingface.co/\(m.id)")!).font(.caption.bold())
            }
        }.padding(14).glass(20)
    }
    func search() async {
        loading = true; defer { loading = false }
        let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let u = URL(string: "https://huggingface.co/api/models?search=\(q)&pipeline_tag=\(pipeline)&sort=downloads&direction=-1&limit=25"),
              let (d, _) = try? await URLSession.shared.data(from: u),
              let arr = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return }
        models = arr.compactMap { o in
            guard let id = o["id"] as? String else { return nil }
            return HFModel(id: id, downloads: o["downloads"] as? Int ?? 0, likes: o["likes"] as? Int ?? 0,
                           pipeline: o["pipeline_tag"] as? String ?? "")
        }
    }
    func download(_ id: String) async {
        progress[id] = 0.05
        guard let u = URL(string: "https://huggingface.co/api/models/\(id)"),
              let (d, _) = try? await URLSession.shared.data(from: u),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let sibs = j["siblings"] as? [[String: Any]] else { progress[id] = nil; return }
        let files = sibs.compactMap { $0["rfilename"] as? String }
            .filter { $0.hasSuffix(".gguf") || $0.hasSuffix(".json") || $0.hasSuffix(".txt") || $0.hasSuffix(".md") }
            .sorted { $0.hasSuffix(".gguf") && !$1.hasSuffix(".gguf") }
        let dir = docsDir().appendingPathComponent(id.replacingOccurrences(of: "/", with: "_"))
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (i, f) in files.prefix(6).enumerated() {
            if let fu = URL(string: "https://huggingface.co/\(id)/resolve/main/\(f)"),
               let (data, _) = try? await URLSession.shared.data(from: fu) {
                try? data.write(to: dir.appendingPathComponent((f as NSString).lastPathComponent))
            }
            progress[id] = Double(i + 1) / Double(min(files.count, 6))
        }
        progress[id] = nil; refreshLocal()
    }
    func docsDir() -> URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Models") }
    func refreshLocal() {
        let dir = docsDir(); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var out: [LocalModel] = []
        if let en = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let f as URL in en {
                let size = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                if size > 0 { out.append(LocalModel(name: f.lastPathComponent, size: Int64(size), url: f)) }
            }
        }
        local = out.sorted { $0.size > $1.size }
    }
}
