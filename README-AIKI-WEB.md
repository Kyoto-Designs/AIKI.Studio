# Aiki Web

App de IA em HTML publicado via GitHub Pages a partir de `docs/`.

- Chat streaming via API xKiro (`api.xkiro.com`) através do proxy CORS em Cloudflare Worker (`web-proxy/worker.js`).
- BYOK: cada pessoa usa a própria chave xKiro. A chave fica só no navegador do usuário (localStorage), nunca neste repositório.
- O proxy apenas repassa a chave enviada pelo navegador para a xKiro, sem armazenar nem logar, e só aceita a origem do GitHub Pages (e localhost para desenvolvimento).
- Painel de uso/limites e seletor de modelos leem `/v1/usage`, `/v1/usage/history` e `/v1/models` da conta da chave inserida.

## Redesign 2.0

Reconstrução visual completa: direção Obsidian/Graphite/Ice blue, sidebar recolhível e redimensionável, painel de informações recolhível, seções Conversas/Chibi/Uso e modelos/Configurações, command palette (⌘K), markdown com syntax highlighting e layout responsivo (desktop, tablet e mobile com drawer). Todas as funcionalidades BYOK/xKiro foram preservadas.
