import SwiftUI

struct GHRepo: Identifiable { var id: Int; var name: String; var full: String; var desc: String; var stars: Int; var lang: String }

struct GitHubView: View {
    @State var token = Keychain.get("ghToken")
    @State var user = ""
    @State var repos: [GHRepo] = []
    @State var status = ""
    @State var newRepo = ""
    @State var pushRepo = "AIKI.Studio"
    @State var pushPath = "aiki-output.html"
    @State var pushContent = ""
    @State var issueTitle = ""

    var body: some View {
        NavigationStack {
            ZStack { AuroraBackground()
                ScrollView { VStack(alignment: .leading, spacing: 16) {
                    Text("GitHub").font(.title2.weight(.semibold)).foregroundStyle(.white)
                    Text("Ligação não-oficial via API com o teu Personal Access Token (guardado no Keychain). Cria em github.com/settings/tokens com permissão repo.")
                        .foregroundStyle(.white.opacity(0.8))
                    SecureField("ghp_… token", text: $token).padding(12).glass(16)
                    HStack {
                        Button("Guardar e ligar") { Keychain.set(token, "ghToken"); Task { await connect() } }
                            .buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
                        if !user.isEmpty { Text("@\(user)").bold().foregroundStyle(.white) }
                    }
                    if !status.isEmpty { Text(status).font(.caption).foregroundStyle(.white.opacity(0.85)) }
                    if !repos.isEmpty {
                        Text("Os teus repositórios").font(.headline).foregroundStyle(.white)
                        ForEach(repos) { r in
                            Button { pushRepo = r.name } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.full).bold().foregroundStyle(.white)
                                    Text("\(r.desc) · ⭐\(r.stars) · \(r.lang)").font(.caption).foregroundStyle(.white.opacity(0.7)).lineLimit(2)
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(12).glass(16)
                            }
                        }
                    }
                    Divider().background(.white.opacity(0.3))
                    Text("➕ Criar repositório").font(.headline).foregroundStyle(.white)
                    HStack { TextField("nome-do-repo", text: $newRepo).padding(12).glass(16)
                        Button("Criar") { Task { await createRepo() } }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6")) }
                    Text("⬆ Enviar ficheiro (commit)").font(.headline).foregroundStyle(.white)
                    TextField("repositório", text: $pushRepo).padding(12).glass(16)
                    TextField("caminho/ficheiro.html", text: $pushPath).padding(12).glass(16)
                    TextEditor(text: $pushContent).frame(height: 140).scrollContentBackground(.hidden).padding(8).glass(16)
                    Button("Commit para o GitHub") { Task { await pushFile() } }.buttonStyle(.borderedProminent).tint(Color(hex: "8B7CF6"))
                    Text("📝 Nova issue").font(.headline).foregroundStyle(.white)
                    HStack { TextField("Título da issue", text: $issueTitle).padding(12).glass(16)
                        Button("Abrir") { Task { await createIssue() } }.buttonStyle(.bordered) }
                }.padding(20).frame(maxWidth:680).frame(maxWidth:.infinity) }
            }.navigationTitle("GitHub")
            .onReceive(NotificationCenter.default.publisher(for: .aikiGitHub)) { n in
                if let s = n.object as? String { pushContent = s; status = "Código recebido do Studio/chat — escolhe repo e faz commit ⬆" }
            }
            .task { if !token.isEmpty { await connect() } }
        }
    }
    func api(_ path: String, method: String = "GET", body: [String: Any]? = nil) async -> (Int, Any?) {
        guard let u = URL(string: "https://api.github.com" + path) else { return (0, nil) }
        var req = URLRequest(url: u); req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        if let body { req.httpBody = try? JSONSerialization.data(withJSONObject: body) }
        guard let (d, resp) = try? await URLSession.shared.data(for: req) else { return (0, nil) }
        return ((resp as? HTTPURLResponse)?.statusCode ?? 0, try? JSONSerialization.jsonObject(with: d))
    }
    func connect() async {
        let (code, j) = await api("/user")
        guard code == 200, let o = j as? [String: Any], let login = o["login"] as? String else {
            status = "Token recusado (\(code)). Confirma as permissões."; return
        }
        user = login; status = "Ligado como @\(login) ✅"
        let (_, rj) = await api("/user/repos?per_page=50&sort=updated")
        if let arr = rj as? [[String: Any]] {
            repos = arr.compactMap { o in
                guard let id = o["id"] as? Int, let name = o["name"] as? String else { return nil }
                return GHRepo(id: id, name: name, full: o["full_name"] as? String ?? name,
                              desc: o["description"] as? String ?? "", stars: o["stargazers_count"] as? Int ?? 0,
                              lang: o["language"] as? String ?? "")
            }
        }
    }
    func createRepo() async {
        let (code, _) = await api("/user/repos", method: "POST", body: ["name": newRepo, "private": false, "auto_init": true])
        status = code == 201 ? "Repo \(newRepo) criado 🎉" : "Erro \(code) ao criar repo."
        if code == 201 { await connect() }
    }
    func pushFile() async {
        guard !user.isEmpty else { status = "Liga primeiro."; return }
        let path = "/repos/\(user)/\(pushRepo)/contents/\(pushPath)"
        var sha: String?
        let (_, existing) = await api(path)
        if let o = existing as? [String: Any] { sha = o["sha"] as? String }
        var body: [String: Any] = ["message": "Aiki Studio: \(pushPath)",
                                   "content": Data(pushContent.utf8).base64EncodedString()]
        if let sha { body["sha"] = sha }
        let (code, _) = await api(path, method: "PUT", body: body)
        status = (code == 200 || code == 201) ? "Commit feito em \(pushRepo)/\(pushPath) 🚀" : "Erro \(code) no commit."
    }
    func createIssue() async {
        let (code, _) = await api("/repos/\(user)/\(pushRepo)/issues", method: "POST", body: ["title": issueTitle])
        status = code == 201 ? "Issue aberta 📝" : "Erro \(code) na issue."
    }
}
