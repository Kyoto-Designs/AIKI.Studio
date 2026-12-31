# Aiki — Auditoria técnica e proposta 3.0 (2026-12-31)

Auditoria ao código real em `workspace/aiki-studio` (2.0, 8 ficheiros Swift, 1.329 linhas).
Não foi implementado nada. Sem simulador neste ambiente: os fluxos foram lidos no código, não executados.

## A. Auditoria do Aiki atual

### Arquitetura
- Monolito SwiftUI sem módulos nem testes: `App/Chat/Models/Studio/GitHub/Tools/Preview/Core.swift`.
  As Views contêm rede, regras de negócio e persistência misturadas (ex.: `ChatView.send/callModel/dictate/ocrPhoto`).
- Persistência: `Store` grava conversas/personas/notas/prompts como JSON inteiro em `UserDefaults`
  a cada mensagem (`Core.swift:save()`). Sem migração, sem limite, sem encriptação.
- Estado duplicado: `provider/modelName/endpoint` declarados via `@AppStorage` em `Chat.swift`,
  `App.swift` e `Models.swift` — três fontes da mesma verdade, sincronizadas só pelo UserDefaults.
- Build: XcodeGen + GitHub Actions `macos-26`, IPA unsigned assinado depois no KSign.
  O ícone vai em base64 (~120 KB) dentro do `project.yml` num preBuildScript — frágil e ilegível.
- Tema forçado escuro (`.preferredColorScheme(.dark)`) apesar de existir ícone claro.

### Como a "IA" funciona hoje — não há inferência local
1. **"Local (0 MB)"** = motor de regras/regex (`Preview.swift:aikiPreview` + `localAnswer`):
   relógio mundial, calculadora, conversões, dado, dicionário PT/EN curto. Honesto no texto,
   mas não é um modelo. `localCreate` devolve templates fixos de HTML/SVG.
2. **Hugging Face / API compatível** = POST não-streaming para `router.huggingface.co`
   ou endpoint OpenAI-compatível, histórico = últimas 12 mensagens, sem cancelamento,
   sem retry, erro cru despejado na conversa. É a única "IA" real — e é nuvem.
3. **Download de modelos é decorativo**: `Models.swift:download()` baixa até 6 ficheiros
   `.gguf/.json/.txt/.md` para `Documents/Models`, mas **nenhum código os carrega ou executa**.
   Pior: usa `URLSession.data(from:)` — o ficheiro inteiro vai para RAM antes de escrever
   (um GGUF de 2 GB = crash), progresso é falso (contagem de ficheiros, não bytes),
   sem resume, sem checksum, sem background download, falhas engolidas com `try?`.
   A lista "Em destaque" sugere Llama-3.1-8B, Gemma-2-9B e FLUX — impossíveis localmente
   num iPhone e gated na HF (download falha em silêncio). "Usar no chat" apenas troca
   para o provider cloud.

### Falso, incompleto ou redundante
- **Cor de destaque não faz nada**: o ColorPicker grava `accentHex`, mas todo o app usa
  `Color(hex:"8B7CF6")` hardcoded (~20 sítios).
- **"Guardar no GitHub" no chat/Studio está morto**: posta `NotificationCenter.aikiGitHub`,
  mas o único recetor vive dentro de `GitHubView`, que só existe quando a sheet está aberta.
- Bolha do utilizador continua com gradiente rosa/roxo (`Chat.swift:bubble`) — contradiz
  a identidade "sem gradientes" anunciada na 2.0.
- Contador de tokens = `text.count/4`. Tradutor = dicionário de palavras. Resumo = extrativo
  por frequência. Pesquisa web = DuckDuckGo Instant Answers (quase sempre vazio).
- Reais e aproveitáveis: AIki Preview (conceito), OCR (Vision), ditado/TTS (Speech/AVFoundation),
  preview HTML/SVG (WKWebView), JS (JavaScriptCore), API GitHub, pesquisa HF.
- Redundância: relógios do mundo (Preview + Tools), tradutor (Preview + Tools),
  personas/prompts/notas/ficheiros como mini-apps dentro de Tools.

### Responsividade
- 2.0 corrigiu o pior: `maxWidth:680`, padding 20, teto de Dynamic Type.
- Restam alturas fixas (WebPreview 320/260 pt), frames fixos em grelhas, sem markdown
  renderizado no chat (código e listas aparecem crus), sem streaming (a resposta cloud
  parece travada até chegar inteira), scroll só reage a `messages.count`.

### Aproveitar vs reconstruir
- **Aproveitar**: conceito AIki Preview, shell de chat único, preview HTML/SVG, OCR/voz,
  cliente GitHub, ícones claro/escuro, pipeline XcodeGen/Actions.
- **Reconstruir**: motor de inferência (não existe), gestor de modelos/downloads,
  persistência, design system (tokens reais), camada de rede com streaming/cancelamento.
- **Rebaixar/remover**: Tools como gaveta de 20 mini-apps; manter só o que entra no chat
  via botão + ou como ação sobre uma mensagem.

## B. Arquitetura proposta (um produto, módulos internos)

```
Aiki/
  App/            entrada, tema, navegação (chat é a raiz)
  DesignSystem/   tokens (cor/tipo/espaço), componentes, markdown
  Chat/           conversa, composer, streaming, ações por mensagem
  Inference/      InferenceEngine (protocolo) → LlamaEngine (actor) / CloudEngine
  Models/         catálogo, DownloadManager, ModelStore, verificação SHA-256
  Preview/        AIki Preview (regras) — continua, é a identidade
  Tools/          HTML/SVG/JS, GitHub, OCR/voz como ações do chat
  Data/           conversas/histórico (ficheiros JSON por conversa ou SwiftData)
```
- `InferenceEngine`: `func generate(messages) -> AsyncThrowingStream<String,Error>` + `cancel()`.
  Chat não sabe se é local ou nuvem; o chip de modelo diz a verdade ("Qwen3 1.7B · no iPhone"
  vs "Llama 8B · nuvem").
- `LlamaEngine` é um `actor` dono dos ponteiros C (`llama_model`, `llama_context`),
  liberta exatamente uma vez, descarrega em memory-warning/background.
- Catálogo = manifesto versionado no repo com repo HF, ficheiro, bytes e **SHA-256 (lfs oid
  da API HF)** verificados na altura de gerar o manifesto — nunca tamanhos escritos à mão.
- Downloads: `URLSession` background delegate, resume data, escrita em streaming para
  `Application Support/Models`, SHA-256 em streaming (CryptoKit) antes de marcar "pronto".
- Gate de memória antes de carregar: `os_proc_available_memory()` + RAM física;
  contexto 2048–4096, KV cache quantizado (q8_0), mmap ligado, `n_gpu_layers` total (Metal).

## C. Tecnologia: llama.cpp + GGUF (concordo, com condições)
- Oficial: `build-xcframework.sh` do ggml-org gera `llama.xcframework` com Metal embutido;
  releases publicam xcframework pré-compilado utilizável como binaryTarget SPM com checksum.
  Nota: o xcframework oficial **não tem slice de simulador** — testes reais só em hardware.
- Alternativas rejeitadas: MLX-Swift (modelos safetensors maiores, ecossistema menor p/ GGUF),
  Core ML (conversão por modelo, compilação no device estoura memória), Foundation Models
  da Apple (exige Apple Intelligence — o iPhone 14 do Pan, A15, não suporta).
- **Restrição decisiva do Pan**: o app é sideloaded com certificado enterprise (KSign).
  O entitlement `com.apple.developer.kernel.increased-memory-limit` exige App ID/perfil
  próprio — **não vem no certificado**, e incluí-lo arrisca falha de instalação.
  Logo: desenhar para o limite normal de jetsam de um iPhone 14 (6 GB RAM).
- Catálogo realista por tier (tamanhos Q4_K_M verificados na HF):
  - Leve: Qwen3 0.6B (~0.4–0.5 GB) — qualquer iPhone.
  - **Padrão: Qwen3 1.7B Q4_K_M = 1.28 GB** (`bartowski/Qwen_Qwen3-1.7B-GGUF`), Apache-2.0,
    bom português/código para o tamanho; ~2.4 GB em uso com contexto 4k.
  - Só ≥8 GB RAM: Llama 3.2 3B Q4_K_M = 2.02 GB (~3.3 GB a 4k) — no iPhone 14 é risco de jetsam.
  - Nada de 7–9B local. Quem quiser isso usa o motor nuvem, rotulado como nuvem.
- Chat template vem dos metadados do GGUF (`llama_model_chat_template`), não hardcoded por modelo.

## D. Plano por etapas (prova antes de UI)
0. **Spike de prova** (antes de qualquer redesign): xcframework pinado por checksum no CI,
   download real do Qwen3 1.7B, gerar texto com streaming numa tela mínima.
   Critério: Pan instala, modo avião, pergunta, recebe resposta. Se isto falhar, nada mais importa.
1. **Motor + modelos**: LlamaEngine actor, catálogo/manifesto, downloads com resume+SHA-256,
   gate de memória, carregar/descarregar, cancelamento.
2. **Chat a sério**: streaming token a token, parar geração, markdown/código renderizados,
   histórico persistente por conversa, contexto com janela deslizante.
3. **Design system**: tokens únicos, preto/branco/neutros, um destaque, animações discretas,
   responsividade testada (larguras, Dynamic Type, teclado, safe areas).
4. **Ferramentas dentro do chat**: HTML/SVG/JS preview, GitHub (corrigir o botão morto),
   OCR/voz, AIki Preview mantido e rotulado como regras instantâneas.
5. **Hardening**: memória/thermal em uso longo, background/foreground, modelo corrompido,
   sem espaço, download interrompido, telemetria local de tok/s e RAM pico (visível ao Pan).

## E. Riscos e limitações iOS
- **Jetsam**: sem entitlement, modelo+KV+overhead têm de caber no limite normal;
  gate de memória é obrigatório, não opcional. Background = descarregar (Metal proibido atrás).
- **Certificado**: o Hankook foi revogado em 2026-12-31; instalar IPAs novos depende de
  certificado assinado novo — a prova no device pode ficar bloqueada por isto, não pelo código.
- **Prova offline não se faz em CI**: sem simulador/slice, a evidência é no iPhone do Pan
  (modo avião + contador de rede dentro do app a mostrar 0 pedidos durante a geração).
- Thermal throttling em gerações longas; velocidade esperada modesta num A15 (medir, não prometer).
- Licenças: preferir Apache-2.0/MIT (Qwen3) no catálogo; Llama tem licença própria.
- Tamanho do IPA cresce ~6–18 MB com o xcframework; modelos nunca vão dentro do IPA.

## Discordância registada
Reconstruir UI e motor ao mesmo tempo é o erro das versões anteriores com outra roupa.
Primeiro a Etapa 0 prova inferência local no iPhone real do Pan; só depois o redesign.
E o catálogo tem de ser honesto por tier de RAM — prometer 8B local num iPhone 14
seria repetir, em maior, o download decorativo atual.
