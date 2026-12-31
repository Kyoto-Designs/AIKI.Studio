import SwiftUI

// AIki Preview: IA local minúscula (regras, ~0 MB) que responde enquanto digitas.
enum PreviewKind { case none, clock, weather, calc, convert, timer, date, dice, color, translate, currency }
struct PreviewResult { var kind: PreviewKind = .none; var title = ""; var value = ""; var sub = ""; var tz = ""; var city = "" }

let cityTZ: [(String, String, String)] = [
    ("japao", "Japão · Tóquio", "Asia/Tokyo"), ("japão", "Japão · Tóquio", "Asia/Tokyo"), ("toquio", "Tóquio", "Asia/Tokyo"), ("tóquio", "Tóquio", "Asia/Tokyo"),
    ("lisboa", "Lisboa", "Europe/Lisbon"), ("portugal", "Portugal", "Europe/Lisbon"), ("berlim", "Berlim", "Europe/Berlin"),
    ("alemanha", "Alemanha", "Europe/Berlin"), ("italia", "Itália · Roma", "Europe/Rome"), ("itália", "Itália · Roma", "Europe/Rome"),
    ("londres", "Londres", "Europe/London"), ("paris", "Paris", "Europe/Paris"), ("madrid", "Madrid", "Europe/Madrid"),
    ("nova york", "Nova York", "America/New_York"), ("new york", "Nova York", "America/New_York"),
    ("sao paulo", "São Paulo", "America/Sao_Paulo"), ("são paulo", "São Paulo", "America/Sao_Paulo"), ("brasil", "Brasil · São Paulo", "America/Sao_Paulo"),
    ("coreia", "Coreia · Seul", "Asia/Seoul"), ("seul", "Seul", "Asia/Seoul"), ("china", "China · Pequim", "Asia/Shanghai"),
    ("australia", "Austrália · Sydney", "Australia/Sydney"), ("sydney", "Sydney", "Australia/Sydney"),
    ("los angeles", "Los Angeles", "America/Los_Angeles"), ("dubai", "Dubai", "Asia/Dubai"), ("india", "Índia", "Asia/Kolkata"), ("índia", "Índia", "Asia/Kolkata")]

let dictPTEN: [String: String] = ["ola": "hello", "obrigado": "thank you", "casa": "house", "gato": "cat", "cao": "dog", "cão": "dog",
    "amor": "love", "noite": "night", "dia": "day", "agua": "water", "água": "water", "livro": "book", "escola": "school",
    "amigo": "friend", "feliz": "happy", "sonho": "dream", "estrela": "star", "lua": "moon", "sol": "sun", "hello": "olá",
    "thank you": "obrigado", "house": "casa", "cat": "gato", "dog": "cão", "love": "amor", "night": "noite", "dream": "sonho"]

func aikiPreview(_ raw: String) -> PreviewResult {
    let t = raw.lowercased().trimmingCharacters(in: .whitespaces)
    if t.count < 3 { return PreviewResult() }
    // relógio / horas
    if t.contains("hora") || t.contains("relogio") || t.contains("relógio") || t.contains("time") {
        for (k, name, tz) in cityTZ where t.contains(k) {
            return PreviewResult(kind: .clock, title: name, tz: tz, city: name)
        }
        return PreviewResult(kind: .clock, title: "Aqui", tz: TimeZone.current.identifier, city: "Aqui")
    }
    // tempo / clima
    if t.contains("tempo em") || t.contains("clima") || t.contains("weather") || t.contains("chuva") || t.contains("temperatura") {
        for (k, name, tz) in cityTZ where t.contains(k) {
            return PreviewResult(kind: .weather, title: name, tz: tz, city: name.components(separatedBy: "·").last?.trimmingCharacters(in: .whitespaces) ?? name)
        }
        return PreviewResult(kind: .weather, title: "Tempo", city: "")
    }
    // data
    if t.contains("que dia") || t.contains("data de hoje") || t.contains("hoje é") || t.contains("hoje e") {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_PT"); f.dateFormat = "EEEE, d MMMM yyyy"
        return PreviewResult(kind: .date, title: "Hoje", value: f.string(from: Date()).capitalized)
    }
    // dado / moeda
    if t.contains("dado") || t.contains("dice") { return PreviewResult(kind: .dice, title: "Dado", value: "\(Int.random(in: 1...6))") }
    if t.contains("cara ou coroa") { return PreviewResult(kind: .dice, title: "Moeda", value: Bool.random() ? "Cara" : "Coroa") }
    // cor
    if t.contains("cor aleatoria") || t.contains("cor aleatória") || t.contains("random color") {
        let hex = String(format: "#%02X%02X%02X", Int.random(in: 0...255), Int.random(in: 0...255), Int.random(in: 0...255))
        return PreviewResult(kind: .color, title: "Cor", value: hex)
    }
    // tradução curta
    if t.contains("traduz") || t.contains("translate") || t.contains("como se diz") {
        for (k, v) in dictPTEN where t.contains(k) { return PreviewResult(kind: .translate, title: k, value: v) }
    }
    // moeda (taxas aproximadas, marcadas)
    if let m = firstNumber(t), (t.contains("euro") || t.contains("dolar") || t.contains("dólar") || t.contains("real") || t.contains("iene") || t.contains("yen")) {
        if t.contains("iene") || t.contains("yen") {
            return PreviewResult(kind: .currency, title: "≈ Conversão", value: "¥ \(Int(m * 165))", sub: "taxa aprox. 1€ ≈ ¥165")
        }
        if t.contains("real") { return PreviewResult(kind: .currency, title: "≈ Conversão", value: "R$ \(String(format: "%.2f", m * 6.1))", sub: "taxa aprox. 1€ ≈ R$6,10") }
        return PreviewResult(kind: .currency, title: "≈ Conversão", value: "$ \(String(format: "%.2f", m * 1.08))", sub: "taxa aprox. 1€ ≈ $1,08")
    }
    // conversão de unidades
    if let m = firstNumber(t) {
        if t.contains("km") && (t.contains("milha") || t.contains("miles")) { return PreviewResult(kind: .convert, title: "Conversão", value: "\(trim(m * 0.621371)) milhas") }
        if t.contains("celsius") || t.contains("°c") { return PreviewResult(kind: .convert, title: "Temperatura", value: "\(trim(m * 9 / 5 + 32)) °F") }
        if t.contains("fahrenheit") || t.contains("°f") { return PreviewResult(kind: .convert, title: "Temperatura", value: "\(trim((m - 32) * 5 / 9)) °C") }
        if t.contains("kg") && t.contains("libra") { return PreviewResult(kind: .convert, title: "Peso", value: "\(trim(m * 2.20462)) lb") }
        if t.contains("metro") && t.contains("pe") { return PreviewResult(kind: .convert, title: "Comprimento", value: "\(trim(m * 3.28084)) pés") }
    }
    // calculadora: expressão pura ou "quanto é ..."
    var expr = t.replacingOccurrences(of: "quanto é", with: "").replacingOccurrences(of: "quanto e", with: "")
        .replacingOccurrences(of: "calcula", with: "").replacingOccurrences(of: "?", with: "")
        .replacingOccurrences(of: "x", with: "*").replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
    if expr.contains("%") && expr.contains("de") {
        let parts = expr.components(separatedBy: "de")
        if let p = firstNumber(parts[0]), let base = firstNumber(parts.dropFirst().joined()) {
            return PreviewResult(kind: .calc, title: "Cálculo", value: trim(base * p / 100))
        }
    }
    expr = expr.filter { "0123456789.+-*/() ".contains($0) }
    if expr.contains(where: { "+-*/".contains($0) }), let v = evalExpr(expr) {
        return PreviewResult(kind: .calc, title: "Cálculo", value: trim(v), sub: expr)
    }
    return PreviewResult()
}
func firstNumber(_ s: String) -> Double? {
    var cur = ""; var started = false
    for c in s {
        if c.isNumber || (c == "." && started) || (c == "," && started) { cur.append(c == "," ? "." : c); started = true }
        else if started { break }
    }
    return Double(cur)
}
func trim(_ v: Double) -> String {
    if v == v.rounded() && abs(v) < 1e12 { return String(Int(v)) }
    return String(format: "%.4g", v)
}
// avaliador seguro (shunting-yard simples, sem NSExpression)
func evalExpr(_ s: String) -> Double? {
    var tokens: [String] = []; var num = ""
    for c in s {
        if c.isNumber || c == "." { num.append(c) }
        else { if !num.isEmpty { tokens.append(num); num = "" }; if c != " " { tokens.append(String(c)) } }
    }
    if !num.isEmpty { tokens.append(num) }
    var vals: [Double] = []; var ops: [String] = []
    func prec(_ o: String) -> Int { (o == "+" || o == "-") ? 1 : 2 }
    func apply() -> Bool {
        guard vals.count >= 2, let o = ops.popLast() else { return false }
        let b = vals.removeLast(), a = vals.removeLast()
        switch o { case "+": vals.append(a + b); case "-": vals.append(a - b); case "*": vals.append(a * b)
        case "/": if b == 0 { return false }; vals.append(a / b); default: return false }
        return true
    }
    var prevOp = true
    for tok in tokens {
        if let n = Double(tok) { vals.append(n); prevOp = false }
        else if tok == "(" { ops.append(tok); prevOp = true }
        else if tok == ")" {
            while let o = ops.last, o != "(" { if !apply() { return nil } }
            if ops.popLast() == nil { return nil }; prevOp = false
        } else if "+-*/".contains(tok) {
            if prevOp && tok == "-" { vals.append(0) }
            while let o = ops.last, o != "(", prec(o) >= prec(tok) { if !apply() { return nil } }
            ops.append(tok); prevOp = true
        } else { return nil }
    }
    while !ops.isEmpty { if ops.last == "(" { return nil }; if !apply() { return nil } }
    return vals.count == 1 ? vals[0] : nil
}

// MARK: - Cartão visual (SVG desenhado em SwiftUI)
struct AikiPreviewCard: View {
    var r: PreviewResult
    @State private var now = Date()
    @State private var weatherText = ""
    let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        if r.kind == .none { EmptyView() } else {
            ZStack {
                background
                HStack(spacing: 16) {
                    if r.kind == .clock { clockFace }
                    else if r.kind == .color { RoundedRectangle(cornerRadius: 16).fill(Color(hex: r.value)).frame(width: 64, height: 64) }
                    else { Image(systemName: icon).font(.system(size: 34)).foregroundStyle(.white) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.title).font(.caption.bold()).foregroundStyle(.white.opacity(0.8))
                        Text(mainValue).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white)
                            .contentTransition(.numericText())
                        if !subValue.isEmpty { Text(subValue).font(.caption).foregroundStyle(.white.opacity(0.85)) }
                    }
                    Spacer()
                    Text("AIki Preview").font(.caption2.bold()).padding(6).background(.white.opacity(0.2), in: Capsule()).foregroundStyle(.white)
                }.padding(16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.25)))
            .onReceive(tick) { now = $0 }
            .task(id: r.city + r.title) { if r.kind == .weather { await loadWeather() } }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
    var icon: String {
        switch r.kind { case .weather: return "cloud.sun.fill"; case .calc, .currency, .convert: return "function"
        case .date: return "calendar"; case .dice: return "dice.fill"; case .translate: return "character.bubble"
        default: return "sparkles" }
    }
    var tzDate: Date { now }
    var hourInTZ: Int {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: r.tz) ?? .current
        return cal.component(.hour, from: now)
    }
    var isDay: Bool { (6...18).contains(hourInTZ) }
    var background: some View {
        LinearGradient(colors: r.kind == .clock || r.kind == .weather
            ? (isDay ? [Color(red:0.16,green:0.18,blue:0.24), Color(red:0.10,green:0.10,blue:0.13)] : [Color(red:0.05,green:0.05,blue:0.09), Color.black])
            : [Color(red:0.13,green:0.12,blue:0.18), Color(red:0.08,green:0.08,blue:0.10)],
            startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var mainValue: String {
        if r.kind == .clock {
            let f = DateFormatter(); f.timeZone = TimeZone(identifier: r.tz); f.dateFormat = "HH:mm:ss"; return f.string(from: now)
        }
        if r.kind == .weather { return weatherText.isEmpty ? "…" : weatherText }
        return r.value
    }
    var subValue: String {
        if r.kind == .clock {
            let f = DateFormatter(); f.locale = Locale(identifier: "pt_PT"); f.timeZone = TimeZone(identifier: r.tz); f.dateFormat = "EEEE d MMM"
            return (isDay ? "☀️ Dia · " : "🌙 Noite · ") + f.string(from: now).capitalized
        }
        return r.sub
    }
    var clockFace: some View {
        ZStack {
            Circle().fill(.white.opacity(0.18)).frame(width: 72, height: 72)
            Circle().strokeBorder(.white.opacity(0.7), lineWidth: 2).frame(width: 72, height: 72)
            ForEach(0..<12, id: \.self) { i in
                Rectangle().fill(.white).frame(width: 2, height: 6).offset(y: -30).rotationEffect(.degrees(Double(i) * 30))
            }
            hand(angle: hourAngle, len: 20, w: 4)
            hand(angle: minuteAngle, len: 28, w: 3)
            hand(angle: secondAngle, len: 30, w: 1.5)
            Circle().fill(.white).frame(width: 6, height: 6)
        }
    }
    func hand(angle: Double, len: CGFloat, w: CGFloat) -> some View {
        Rectangle().fill(.white).frame(width: w, height: len).offset(y: -len / 2).rotationEffect(.degrees(angle))
    }
    var parts: (Int, Int, Int) {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: r.tz) ?? .current
        return (cal.component(.hour, from: now), cal.component(.minute, from: now), cal.component(.second, from: now))
    }
    var hourAngle: Double { Double(parts.0 % 12) * 30 + Double(parts.1) * 0.5 }
    var minuteAngle: Double { Double(parts.1) * 6 + Double(parts.2) * 0.1 }
    var secondAngle: Double { Double(parts.2) * 6 }
    func loadWeather() async {
        guard !r.city.isEmpty,
              let q = r.city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let u = URL(string: "https://geocoding-api.open-meteo.com/v1/search?name=\(q)&count=1"),
              let (d, _) = try? await URLSession.shared.data(from: u),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let res = (j["results"] as? [[String: Any]])?.first,
              let lat = res["latitude"] as? Double, let lon = res["longitude"] as? Double,
              let u2 = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code"),
              let (d2, _) = try? await URLSession.shared.data(from: u2),
              let j2 = try? JSONSerialization.jsonObject(with: d2) as? [String: Any],
              let cur = j2["current"] as? [String: Any], let temp = cur["temperature_2m"] as? Double
        else { weatherText = "sem dados"; return }
        weatherText = "\(Int(temp.rounded()))°C"
    }
}

// Resposta local completa (quando não há modelo ligado)
func localAnswer(_ q: String) -> String {
    let r = aikiPreview(q)
    switch r.kind {
    case .clock: return "Em \(r.title) são agora as horas do cartão AIki Preview acima 🕐"
    case .calc, .convert, .currency: return "Resultado: \(r.value)" + (r.sub.isEmpty ? "" : " (\(r.sub))")
    case .date: return "Hoje é \(r.value)."
    case .dice: return "Saiu: \(r.value) 🎲"
    case .color: return "Cor gerada: \(r.value)"
    case .translate: return "\"\(r.title)\" = \"\(r.value)\""
    case .weather: return "Vê o cartão AIki Preview para o tempo em \(r.title)."
    default:
        return "Sou a IA local do Aiki (regras, 0 MB). Sei horas no mundo, cálculos, conversões, datas, dados e traduções curtas — experimenta \"Que horas são no Japão?\". Para respostas grandes, liga um modelo em Modelos (Hugging Face) ou mete uma chave API em Ajustes."
    }
}
