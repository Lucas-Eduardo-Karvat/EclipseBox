# EclipseBox — Especificação Base & Prompt de Referência

> Este documento é a **referência oficial** do projeto **EclipseBox**. Ele define a visão, arquitetura, tema visual, funcionalidades e regras que devem guiar todo o desenvolvimento.

---

## 1. Visão Geral do Projeto
- **Nome:** EclipseBox
- **Objetivo:** Aplicativo desktop nativo e open-source para **Windows e Linux** (sem navegador), com funcionamento **100% inspirado na Netflix** e sistema modular de repositórios/extensões por URL (semelhante ao CloudStream / Stremio / Miru).
- **Princípio Fundamental:** O aplicativo é **totalmente vazio por padrão**. Não possui nenhum filme, série, canal ou repositório embutido. Todo conteúdo exibido e reproduzido vem exclusivamente dos repositórios/add-ons adicionados pelo usuário.

---

## 2. Stack Tecnológica Definida
- **UI & Core:** **Flutter (Dart)** — base única de código para **Windows** e **Linux** (com possibilidade futura de macOS/TV).
- **Player de Vídeo:** **`media_kit` (`libmpv` / FFmpeg)** — suporte nativo a `.m3u8` (HLS), `.mp4`, `.mkv`, legendas (`.srt`, `.vtt`, `.ass`), múltiplas faixas de áudio e aceleração por hardware.
- **Motor de Plugins / Repositórios:**
  1. **Add-ons HTTP padrão Stremio (`manifest.json`):** requisições `/catalog`, `/meta`, `/stream`, `/subtitles`.
  2. **Plugins locais em JavaScript (`repo.json` / `index.json` + `.js`):** executados em sandbox via **QuickJS** (`flutter_js` / engine JS embarcada).
- **Banco de Dados Local:** **SQLite** (repositórios instalados, plugins ativos, *Minha Lista*, *Continuar Assistindo* com timestamp exato, e *Histórico* completo).
- **Metadados (opcional/complementar):** Integração com APIs públicas como **TMDB / Cinemeta** para enriquecer capas, banners, sinopses, notas e temporadas.

---

## 3. Identidade Visual — Tema "Eclipse Total"
O app **não** deve copiar as cores da Netflix. Ele deve ter identidade própria inspirada em um **eclipse solar**, com **traços finos (`1px`)**, visual **limpo, escuro e sofisticado**:

- **Paleta de Cores:**
  - Fundo principal (Obsidiana): `#09090B`
  - Fundo secundário / Superfícies: `#111115`
  - Cards / Painéis translúcidos: `#18181D` com borda fina `1px` em `rgba(255, 255, 255, 0.08)`
  - Cor de destaque ("Coroa Solar"): `#F5A623` (Âmbar) e `#FFB84D` (Dourado suave) com *glow* sutil
  - Texto principal: `#F4F4F5`
  - Texto secundário: `#A1A1AA`
- **Animação & Interatividade do Eclipse:**
  - **Eclipse vetorial (`CustomPainter`):** anéis orbitais de traços finos (`1px`) rotacionando lentamente em torno de um disco escuro com coroa luminosa âmbar.
  - **Rolagem Interativa (Scroll Parallax):** na tela inicial (Home), ao rolar a página para baixo, as camadas do eclipse (anéis, disco e brilho) respondem suavemente ao scroll com efeito *parallax* e recolhem de forma fluida para dar destaque aos carrosséis.
  - **Micro-animações:** hover nos pôsteres com zoom suave (`1.04x`), acendimento de borda fina âmbar e transições fluidas ao abrir detalhes.
  - **Splash / Loading:** animação minimalista de dois círculos de traço fino se alinhando para formar o eclipse.

---

## 4. Funcionalidades Obrigatórias (Experiência Netflix)
1. **Home (Início):**
   - **Destaque Principal (Hero):** banner grande no topo com título, sinopse curta, tags e botões **Assistir**, **Mais Informações** e **+ Minha Lista** (integrado ao eclipse interativo no topo).
   - **Continuar Assistindo:** fileira com barra de progresso exata embaixo de cada card (filme ou episódio) para retomar do segundo em que parou.
   - **Minha Lista (Salvos):** fileira com títulos salvos pelo usuário.
   - **Carrosséis Horizontais por Categoria:** *Em Alta*, *Filmes*, *Séries*, *Animes*, *Recém-adicionados*, etc., com setas de navegação suaves no desktop.
2. **Busca Instantânea:**
   - Campo de busca global que consulta todos os repositórios/add-ons ativos simultaneamente e agrupa resultados por tipo ou fonte.
3. **Minha Lista & Histórico:**
   - Abas/seções dedicadas para gerenciar títulos salvos e visualizar o histórico completo de filmes e episódios assistidos (com opção de limpar ou remover itens).
4. **Tela / Modal de Detalhes:**
   - Imagem de fundo (backdrop), título, ano, duração, nota, gêneros, sinopse.
   - Para séries: **seletor de Temporada** + lista de **Episódios** com miniatura, sinopse curta e barra de progresso individual.
   - Seletor de **Fontes / Streams** retornados pelos repositórios ativos (ex.: qualidade, idioma dublado/legendado, provedor).
5. **Player em Tela Cheia:**
   - Controles que ocultam automaticamente após inatividade.
   - Play/Pause, barra de progresso, avanço/retrocesso rápido (10s), volume, tela cheia.
   - Seletor de **Áudio** e **Legendas**.
   - Botão de **Próximo Episódio** (quando aplicável).
   - Atalhos de teclado padrão desktop (`Espaço`, `F`, `Esc`, setas esquerda/direita/cima/baixo, `M`).
6. **Gerenciador de Repositórios & Configurações:**
   - Campo para colar URL de repositório (`manifest.json` ou `repo.json`/`index.json`).
   - Lista de repositórios adicionados, atualização manual/automática, ativar/desativar ou remover fontes.
   - Configurações de player (aceleração de hardware, tamanho/cor de legenda, idioma preferido).

---

## 5. Estrutura Planejada do Código (quando iniciar)
```text
EclipseBox/
├── docs/
│   └── PROJECT_PROMPT.md       # Este documento de alinhamento
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── theme/              # Paleta Eclipse, tipografia, bordas 1px
│   │   ├── database/           # SQLite (histórico, salvos, repos)
│   │   └── widgets/            # EclipsePainter, animações, cards
│   ├── features/
│   │   ├── home/               # Hero + parallax + carrosséis
│   │   ├── search/             # Busca global
│   │   ├── library/            # Minha Lista e Histórico
│   │   ├── details/            # Detalhes, temporadas e episódios
│   │   ├── player/             # Player libmpv estilo Netflix
│   │   └── repositories/       # Gerenciador de repos (Stremio + JS)
│   └── services/
│       ├── stremio_client.dart # Cliente HTTP manifest.json
│       └── js_engine.dart      # Runtime QuickJS para plugins .js
├── README.md
└── LICENSE
```
