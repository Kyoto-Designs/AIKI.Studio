# Aiki Studio ✨

Studio de IA para iPhone — Liquid Glass, aurora rosa/roxa, feito para o Pan.

## O sistema único: AIki Preview
IA local de regras que ocupa ~0 MB e responde **enquanto escreves**, num cartão visual:
- "Que horas são no Japão?" → relógio analógico ao vivo, fundo dia/noite conforme a hora lá
- Tempo/clima (Open-Meteo, sem chave), cálculos, % de valores, conversões, moedas ≈
- Data, dado/moeda, cor aleatória, tradução curta PT↔EN
- Ligável/desligável em Ajustes

## 20+ funções
1. Chat com 3 motores: Local (0 MB), Hugging Face, API compatível com OpenAI
2. AIki Preview em tempo real (acima)
3. Modelos Hugging Face: pesquisar por tarefa, usar no chat, baixar ficheiros GGUF para o iPhone
4. HTML ao vivo: código + preview executável na conversa e no Studio
5. SVG ao vivo: código + desenho renderizado, presets (coração/estrela/lua/robô)
6. JavaScript executável com consola
7. Markdown com preview
8. Imagem IA (FLUX.1-schnell via HF)
9. GitHub não-oficial: ligar com token, listar repos, criar repo, commit de ficheiros, issues
10. Personas/agentes com system prompt próprio
11. Biblioteca de prompts
12. Histórico de conversas + exportar JSON
13. Voz: ditar (Speech) e ouvir respostas (TTS)
14. OCR: ler texto de fotos (Vision)
15. Pomodoro
16. Notas
17. QR Code
18. Paleta de cores harmónicas
19. Flashcards do teu texto
20. Resumo local extrativo
21. Tradutor rápido local
22. Pesquisa web (DuckDuckGo)
23. Relógios do mundo ao vivo
24. Gestor de ficheiros/modelos + espaço ocupado
25. Temas: cor de destaque da aurora Liquid Glass
26. Atalho Siri "Perguntar à Aiki"
27. Contador de tokens ≈, copiar/partilhar respostas

## Build
GitHub Actions (`macos-26` + XcodeGen) gera `Aiki-1.0-unsigned.ipa` em Releases.
Assina no KSign (Hankook) e instala por cima — bundle `com.kyoto.aiki`, iOS 17+.

Chaves (HF/API/GitHub) ficam só no Keychain do iPhone, nunca no código.
