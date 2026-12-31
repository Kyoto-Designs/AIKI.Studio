import SwiftUI
import Foundation
import Darwin
import CryptoKit
import Network
import LlamaKit

// MARK: - Catálogo (manifesto extensível; metadados verificados na API HF em 2026-12-31)

struct ModelSpec: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let name: String
    let params: String
    let quant: String
    let repo: String
    let revision: String
    let file: String
    let bytes: Int64
    let sha256: String
    let license: String
    let minRAMGB: Double
    let note: String
    var url: URL { URL(string: "https://huggingface.co/\(repo)/resolve/\(revision)/\(file)")! }
    var sizeText: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
}

enum ModelCatalog {
    static let all: [ModelSpec] = [
        ModelSpec(id: "qwen3-1.7b-q4km", name: "Qwen3 1.7B", params: "1.7B", quant: "Q4_K_M",
                  repo: "bartowski/Qwen_Qwen3-1.7B-GGUF", revision: "dcb19155b962dbb6389f4691a982043a8e651022",
                  file: "Qwen_Qwen3-1.7B-Q4_K_M.gguf", bytes: 1_282_439_584,
                  sha256: "72c5c3cb38fa32d5256e2fe30d03e7a64c6c79e668ad84057e3bd66e250b24fb",
                  license: "Apache-2.0", minRAMGB: 6, note: "Padrão da Etapa 0. Contexto 2048 no iPhone 14."),
        ModelSpec(id: "qwen3-0.6b-q4km", name: "Qwen3 0.6B", params: "0.6B", quant: "Q4_K_M",
                  repo: "bartowski/Qwen_Qwen3-0.6B-GGUF", revision: "60b85c0e3d8fe0f6474f406922a26d12aca4550d",
                  file: "Qwen_Qwen3-0.6B-Q4_K_M.gguf", bytes: 484_220_320,
                  sha256: "9acfc1e001311f34b4252001b626f2e466d592a42065f66571bff3790d4e1b14",
                  license: "Apache-2.0", minRAMGB: 4, note: "Leve e rápido; qualidade menor."),
        ModelSpec(id: "llama32-3b-q4km", name: "Llama 3.2 3B Instruct", params: "3B", quant: "Q4_K_M",
                  repo: "bartowski/Llama-3.2-3B-Instruct-GGUF", revision: "5ab33fa94d1d04e903623ae72c95d1696f09f9e8",
                  file: "Llama-3.2-3B-Instruct-Q4_K_M.gguf", bytes: 2_019_377_696,
                  sha256: "6c1a2b41161032677be168d354123594c0e6e67d2b9227c84f296ad037c728ff",
                  license: "Llama 3.2 Community", minRAMGB: 8, note: "Só iPhones com ≥8 GB RAM. Não recomendado no iPhone 14.")
    ]
}

// MARK: - Armazenamento + verificação

enum ModelStore {
    static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let d = base.appendingPathComponent("Models", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func fileURL(_ m: ModelSpec) -> URL { dir.appendingPathComponent(m.file) }
    static func resumeURL(_ m: ModelSpec) -> URL { dir.appendingPathComponent(m.id + ".resume") }
    static func localBytes(_ m: ModelSpec) -> Int64 {
        (try? FileManager.default.attributesOfItem(atPath: fileURL(m).path)[.size] as? NSNumber)?.int64Value ?? 0
    }
    static func isComplete(_ m: ModelSpec) -> Bool { localBytes(m) == m.bytes }
    /// SHA-256 em streaming (nunca o ficheiro inteiro em RAM).
    static func verify(_ m: ModelSpec) async -> Bool {
        await Task.detached(priority: .utility) {
            guard let h = try? FileHandle(forReadingFrom: fileURL(m)) else { return false }
            defer { try? h.close() }
            var hasher = SHA256()
            while true {
                let chunk = h.readData(ofLength: 4 << 20)
                if chunk.isEmpty { break }
                hasher.update(data: chunk)
            }
            return hasher.finalize().map { String(format: "%02x", $0) }.joined() == m.sha256
        }.value
    }
    static func delete(_ m: ModelSpec) {
        try? FileManager.default.removeItem(at: fileURL(m))
        try? FileManager.default.removeItem(at: resumeURL(m))
    }
}

// MARK: - Download retomável/cancelável com progresso real em bytes

@MainActor
final class ModelDownloader: NSObject, ObservableObject {
    @Published var progress: Double = 0
    @Published var downloading = false
    @Published var error: String?
    private var task: URLSessionDownloadTask?
    private var session: URLSession!
    private var current: ModelSpec?
    var onDone: ((ModelSpec) -> Void)?

    override init() {
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }
    func start(_ m: ModelSpec) {
        guard !downloading else { return }
        current = m; error = nil; progress = 0; downloading = true
        if let data = try? Data(contentsOf: ModelStore.resumeURL(m)), !data.isEmpty {
            task = session.downloadTask(withResumeData: data)
        } else {
            task = session.downloadTask(with: m.url)
        }
        task?.resume()
    }
    func pause() { // guarda resume data para continuar depois
        task?.cancel { [weak self] data in
            Task { @MainActor in
                if let data, let m = self?.current { try? data.write(to: ModelStore.resumeURL(m)) }
                self?.downloading = false
            }
        }
        task = nil
    }
    func cancel() {
        task?.cancel(); task = nil; downloading = false
        if let m = current { try? FileManager.default.removeItem(at: ModelStore.resumeURL(m)) }
    }
}

extension ModelDownloader: URLSessionDownloadDelegate {
    nonisolated func urlSession(_ s: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData written: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite expected: Int64) {
        let p = expected > 0 ? Double(totalBytesWritten) / Double(expected) : 0
        Task { @MainActor in self.progress = p }
    }
    nonisolated func urlSession(_ s: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        Task { @MainActor in
            guard let m = self.current else { return }
            let dest = ModelStore.fileURL(m)
            try? FileManager.default.removeItem(at: dest)
            do {
                try FileManager.default.moveItem(at: location, to: dest)
                try? FileManager.default.removeItem(at: ModelStore.resumeURL(m))
                self.progress = 1
                self.onDone?(m)
            } catch { self.error = "Mover ficheiro: \(error.localizedDescription)" }
            self.downloading = false
        }
    }
    nonisolated func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, (error as NSError).code != NSURLErrorCancelled else { return }
        Task { @MainActor in
            self.error = error.localizedDescription
            self.downloading = false
        }
    }
}

// MARK: - Memória

enum MemoryInfo {
    static var availableMB: Int { Int(os_proc_available_memory()) / 1_048_576 }
    static var physicalGB: Double { Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824 }
    static var footprintMB: Int {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return kr == KERN_SUCCESS ? Int(info.resident_size) / 1_048_576 : -1
    }
}

// MARK: - Motor llama.cpp (actor dono dos ponteiros C)

enum LlamaError: LocalizedError {
    case notDownloaded, alreadyLoaded, loadFailed, contextFailed, tokenizeFailed, decodeFailed, lowMemory(Int), frameworkUnavailable
    var errorDescription: String? {
        switch self {
        case .notDownloaded: return "Modelo não descarregado ou incompleto."
        case .alreadyLoaded: return "Já há um modelo carregado. Descarrega primeiro."
        case .loadFailed: return "llama_model_load_from_file falhou (ficheiro corrompido?)."
        case .contextFailed: return "llama_init_from_model falhou (memória?)."
        case .tokenizeFailed: return "Tokenização falhou."
        case .decodeFailed: return "llama_decode falhou."
        case .lowMemory(let mb): return "Memória livre insuficiente: \(mb) MB. Fecha outras apps e tenta de novo."
        case .frameworkUnavailable: return "llama.framework não carregou (assinatura do KSign?). A app abre, mas a IA local fica indisponível nesta instalação."
        }
    }
}

enum LlamaAvailability {
    // Weak-link: se o KSign não assinar a framework aninhada, o dyld deixa a
    // app abrir com os símbolos a null em vez de a matar no arranque.
    // Nunca chamar llama_* sem passar por aqui.
    static var isAvailable: Bool { dlsym(UnsafeMutableRawPointer(bitPattern: -2), "llama_version") != nil }
}

actor LlamaEngine {
    static let shared = LlamaEngine()
    private var model: OpaquePointer?
    private var ctx: OpaquePointer?
    private(set) var loadedID: String?
    private var cancelFlag = false
    private static var backendReady = false

    var isLoaded: Bool { model != nil }

    func load(_ m: ModelSpec, contextTokens: UInt32 = 2048) throws -> String {
        guard LlamaAvailability.isAvailable else { throw LlamaError.frameworkUnavailable }
        guard model == nil else { throw LlamaError.alreadyLoaded }
        guard ModelStore.isComplete(m) else { throw LlamaError.notDownloaded }
        // Gate: modelo mmap + KV q8_0 (2048) + buffers Metal + UI. Sem entitlement
        // de memória aumentada (certificado enterprise), exigimos folga real.
        let needMB = Int(m.bytes / 1_048_576) / 2 + 700
        let avail = MemoryInfo.availableMB
        if avail > 0 && avail < needMB { throw LlamaError.lowMemory(avail) }
        if !Self.backendReady { llama_backend_init(); Self.backendReady = true }
        var mp = llama_model_default_params()
        mp.n_gpu_layers = -1 // todas as camadas no Metal
        mp.load_mode = LLAMA_LOAD_MODE_MMAP
        guard let mdl = llama_model_load_from_file(ModelStore.fileURL(m).path, mp) else {
            throw LlamaError.loadFailed
        }
        var cp = llama_context_default_params()
        cp.n_ctx = contextTokens
        cp.n_batch = 512
        cp.n_ubatch = 256
        cp.type_k = GGML_TYPE_Q8_0
        cp.type_v = GGML_TYPE_Q8_0
        cp.flash_attn_type = LLAMA_FLASH_ATTN_TYPE_ENABLED
        cp.offload_kqv = true
        guard let c = llama_init_from_model(mdl, cp) else {
            llama_model_free(mdl)
            throw LlamaError.contextFailed
        }
        model = mdl; ctx = c; loadedID = m.id
        return "carregado · ctx \(llama_n_ctx(c)) · camadas \(llama_model_n_layer(mdl)) · llama.cpp \(LlamaKit.version)"
    }

    func unload() {
        cancelFlag = true
        guard LlamaAvailability.isAvailable else { ctx = nil; model = nil; loadedID = nil; return }
        if let ctx { llama_free(ctx) }
        if let model { llama_model_free(model) }
        ctx = nil; model = nil; loadedID = nil
    }

    func cancel() { cancelFlag = true }

    /// Streaming token a token. Sem nenhuma chamada de rede por construção.
    func generate(prompt: String, maxTokens: Int = 256) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do { try await self.run(prompt: prompt, maxTokens: maxTokens) { continuation.yield($0) }
                     continuation.finish()
                } catch { continuation.finish(throwing: error) }
            }
            continuation.onTermination = { _ in task.cancel(); Task { await self.cancel() } }
        }
    }

    private func run(prompt: String, maxTokens: Int, emit: (String) -> Void) throws {
        guard LlamaAvailability.isAvailable else { throw LlamaError.frameworkUnavailable }
        guard let model, let ctx else { throw LlamaError.notDownloaded }
        cancelFlag = false
        let vocab = llama_model_get_vocab(model)
        // Template do próprio GGUF; fallback ChatML (Qwen).
        var text = prompt
        if let tmpl = llama_model_chat_template(model, nil) {
            let sys = strdup("És a Aiki, assistente local no iPhone. Responde em português, curto e direto. /no_think")
            let usr = strdup(prompt)
            defer { free(sys); free(usr) }
            var msgs = [llama_chat_message(role: "system", content: sys),
                        llama_chat_message(role: "user", content: usr)]
            var buf = [CChar](repeating: 0, count: 8192)
            let n = llama_chat_apply_template(tmpl, &msgs, msgs.count, true, &buf, Int32(buf.count))
            if n > 0 { text = String(cString: buf) }
        }
        var tokens = [llama_token](repeating: 0, count: 4096)
        let nTok = llama_tokenize(vocab, text, Int32(text.utf8.count), &tokens, Int32(tokens.count), true, true)
        guard nTok > 0 else { throw LlamaError.tokenizeFailed }
        tokens = Array(tokens.prefix(Int(nTok)))
        llama_memory_clear(llama_get_memory(ctx), true)

        let sp = llama_sampler_chain_default_params()
        let sampler = llama_sampler_chain_init(sp)
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(0.9, 1))
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.7))
        llama_sampler_chain_add(sampler, llama_sampler_init_dist(42))
        defer { llama_sampler_free(sampler) }

        var current = tokens
        var batch = llama_batch_get_one(&current, Int32(current.count))
        var produced = 0
        var pending = Data()
        while produced < maxTokens {
            if cancelFlag || Task.isCancelled { break }
            guard llama_decode(ctx, batch) == 0 else { throw LlamaError.decodeFailed }
            let tok = llama_sampler_sample(sampler, ctx, -1)
            if llama_vocab_is_eog(vocab, tok) { break }
            var piece = [CChar](repeating: 0, count: 64)
            let pn = llama_token_to_piece(vocab, tok, &piece, Int32(piece.count), 0, false)
            if pn > 0 {
                pending.append(Data(bytes: piece, count: Int(pn)))
                if let s = String(data: pending, encoding: .utf8) { emit(s); pending.removeAll() }
            }
            produced += 1
            current = [tok]
            batch = llama_batch_get_one(&current, 1)
        }
        if !pending.isEmpty, let s = String(data: pending, encoding: .utf8) { emit(s) }
    }
}

// MARK: - Tela mínima da Etapa 0 (prova, não redesign)

struct LocalSpikeView: View {
    @StateObject var dl = ModelDownloader()
    @State var spec = ModelCatalog.all[0]
    @State var log: [String] = []
    @State var prompt = "Olá! Quem és tu e onde estás a correr?"
    @State var output = ""
    @State var loaded = false
    @State var generating = false
    @State var verified: Bool?
    @State var tokPerSec: Double = 0
    @State var netStatus = "?"
    @State var monitor: NWPathMonitor?
    @Environment(\.dismiss) var dismiss

    func addLog(_ s: String) { log.append(s) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("IA local de verdade — llama.cpp + GGUF no iPhone. Sem nuvem, sem regras disfarçadas.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Picker("Modelo", selection: $spec) {
                        ForEach(ModelCatalog.all) { m in Text("\(m.name) · \(m.quant) · \(m.sizeText)").tag(m) }
                    }.pickerStyle(.menu).disabled(dl.downloading || loaded)
                    Text("\(spec.repo) @ \(spec.revision.prefix(7)) · \(spec.license) · RAM mín. \(spec.minRAMGB, specifier: "%.0f") GB\n\(spec.note)")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("RAM física \(MemoryInfo.physicalGB, specifier: "%.1f") GB · livre \(MemoryInfo.availableMB) MB · app \(MemoryInfo.footprintMB) MB · rede: \(netStatus)")
                        .font(.caption.monospaced())
                    if dl.downloading {
                        ProgressView(value: dl.progress) { Text("A descarregar \(Int(dl.progress * 100))%") }
                        HStack {
                            Button("Pausar") { dl.pause(); addLog("download pausado (retomável)") }
                            Button("Cancelar", role: .destructive) { dl.cancel(); addLog("download cancelado") }
                        }
                    } else if ModelStore.isComplete(spec) {
                        HStack {
                            Label(verified == true ? "SHA-256 OK" : verified == false ? "SHA-256 FALHOU" : "Descarregado (por verificar)",
                                  systemImage: verified == false ? "xmark.shield" : "checkmark.shield")
                            Spacer()
                            Button("Verificar") { Task { verified = await ModelStore.verify(spec); addLog("verify \(spec.id): \(verified!)") } }
                            Button("Apagar", role: .destructive) { ModelStore.delete(spec); verified = nil; addLog("modelo apagado") }
                                .disabled(loaded)
                        }.font(.subheadline)
                    } else {
                        Button("Descarregar \(spec.sizeText)") { dl.start(spec); addLog("download \(spec.file) de \(spec.repo)") }
                            .buttonStyle(.borderedProminent)
                    }
                    if let e = dl.error { Text(e).font(.caption).foregroundStyle(.red) }
                    HStack {
                        if loaded {
                            Button("Descarregar da RAM") { Task { await LlamaEngine.shared.unload(); loaded = false; addLog("modelo descarregado da RAM") } }
                        } else {
                            Button("Carregar na RAM") {
                                Task {
                                    do { addLog(try await LlamaEngine.shared.load(spec)); loaded = true }
                                    catch { addLog("ERRO: \(error.localizedDescription)") }
                                }
                            }.disabled(!ModelStore.isComplete(spec) || !LlamaAvailability.isAvailable)
                        }
                        Spacer()
                        if tokPerSec > 0 { Text("\(tokPerSec, specifier: "%.1f") tok/s").font(.caption.monospaced()) }
                    }
                    TextField("Pergunta", text: $prompt, axis: .vertical).lineLimit(1...4)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button(generating ? "A gerar…" : "Gerar (offline)") { generate() }
                            .buttonStyle(.borderedProminent).disabled(!loaded || generating)
                        if generating { Button("Parar") { Task { await LlamaEngine.shared.cancel() } } }
                    }
                    if !output.isEmpty {
                        Text(output).textSelection(.enabled).padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 14))
                    }
                    Text("Logs").font(.headline)
                    Text(log.joined(separator: "\n")).font(.caption2.monospaced()).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
            }
            .navigationTitle("Etapa 0 · IA Local")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fechar") { dismiss() } } }
            .onAppear {
                addLog(LlamaAvailability.isAvailable ? "llama.framework carregada OK" : "AVISO: llama.framework NÃO carregou — IA local indisponível, resto da app normal")
                dl.onDone = { m in addLog("download completo: \(m.file) (\(ModelStore.localBytes(m)) bytes)") }
                let mon = NWPathMonitor(); monitor = mon
                mon.pathUpdateHandler = { p in Task { @MainActor in netStatus = p.status == .satisfied ? "online" : "OFFLINE" } }
                mon.start(queue: .global())
            }
            .onDisappear { Task { await LlamaEngine.shared.unload() } }
        }
    }

    func generate() {
        generating = true; output = ""; tokPerSec = 0
        let t0 = Date(); var chars = 0
        addLog("geração iniciada · rede: \(netStatus) · pedidos de rede na geração: 0 (motor local)")
        Task {
            do {
                for try await piece in await LlamaEngine.shared.generate(prompt: prompt) {
                    output += piece; chars += piece.count
                }
                let dt = Date().timeIntervalSince(t0)
                tokPerSec = dt > 0 ? Double(chars) / 4 / dt : 0
                addLog("geração fim · \(String(format: "%.1f", dt))s · ~\(String(format: "%.1f", tokPerSec)) tok/s · app \(MemoryInfo.footprintMB) MB · livre \(MemoryInfo.availableMB) MB")
            } catch { addLog("ERRO geração: \(error.localizedDescription)") }
            generating = false
        }
    }
}
