<div align="center">

<!-- Eclipse SVG Header -->
<svg width="110" height="110" viewBox="0 0 120 120" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="60" cy="60" r="52" stroke="#F5A623" stroke-opacity="0.22" stroke-width="1"/>
  <circle cx="60" cy="60" r="42" stroke="#F5A623" stroke-opacity="0.45" stroke-width="1" stroke-dasharray="4 4"/>
  <circle cx="60" cy="60" r="30" fill="#F5A623" fill-opacity="0.16"/>
  <circle cx="60" cy="60" r="28" stroke="#FFB84D" stroke-width="1.5"/>
  <circle cx="62" cy="58" r="26" fill="#09090B"/>
</svg>

# EclipseBox

**Media Center desktop modular para Windows e Linux — experiência estilo Netflix com identidade visual Eclipse.**

[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Linux-09090B?style=for-the-badge&logo=linux&logoColor=F5A623)](#)
[![Framework](https://img.shields.io/badge/Built%20with-Flutter-09090B?style=for-the-badge&logo=flutter&logoColor=F5A623)](#)
[![Player](https://img.shields.io/badge/Player-libmpv-09090B?style=for-the-badge&logo=vlcmediaplayer&logoColor=F5A623)](#)
[![License](https://img.shields.io/badge/License-MIT-09090B?style=for-the-badge&color=F5A623)](LICENSE)

> **Status do Projeto:** Em fase de especificação e preparação de ambiente.

</div>

---

## Sobre o Projeto

O **EclipseBox** é um aplicativo desktop nativo e open-source que reúne uma interface de catálogo estilo streaming (destaques, *Continuar assistindo*, *Minha Lista*, histórico, temporadas e player em tela cheia) com uma arquitetura **modular baseada em repositórios externos**.

> **Aviso Importante:**  
> O EclipseBox **não possui nenhum filme, série, canal ou repositório embutido**. Ele funciona exclusivamente como um player e organizador local. Todo conteúdo exibido depende unicamente dos repositórios/extensões adicionados manualmente pelo usuário.

---

## Principais Recursos Planejados

- **Visual "Eclipse Total":** Interface escura em preto obsidiana (`#09090B`), bordas finas de `1px`, destaques em âmbar solar (`#F5A623`) e **eclipse vetorial interativo** com efeito *parallax* na rolagem.
- **Experiência Completa Estilo Streaming:**
  - Tela inicial com **Destaque (Hero)** e carrosséis por categoria.
  - **Continuar Assistindo** com retomada exata por segundo.
  - **Minha Lista** e **Histórico** completo salvos localmente em SQLite.
  - Tela de detalhes com **seletor de temporadas e episódios**.
- **Player Nativo de Alta Performance (`libmpv`):**
  - Reprodução fluida de `.m3u8` (HLS), `.mp4`, `.mkv` com aceleração por hardware.
  - Troca de faixas de áudio e legendas, atalhos de teclado e botão de **Próximo Episódio**.
- **Sistema Modular de Repositórios:**
  - Suporte planejado a add-ons HTTP padrão **Stremio** (`manifest.json`).
  - Suporte planejado a plugins locais em **JavaScript** (`repo.json` / `index.json` via QuickJS).

---

## Arquitetura

```text
┌───────────────────────────────────────────────────────────┐
│                   EclipseBox UI (Flutter)                 │
│   Home (Eclipse Parallax) • Detalhes • Busca • Player     │
└──────────────┬────────────────────────────┬───────────────┘
               │                            │
               ▼                            ▼
┌──────────────────────────────┐  ┌─────────────────────────┐
│     Motor de Repositórios    │  │    Player & Storage     │
│  • Add-ons HTTP (manifest)   │  │  • media_kit (libmpv)   │
│  • Plugins JS (QuickJS)      │  │  • SQLite (Local DB)    │
└──────────────────────────────┘  └─────────────────────────┘
```

---

## Documentação

- [Especificação Base & Prompt de Arquitetura](docs/PROJECT_PROMPT.md)

---

## Licença

Distribuído sob a licença **MIT**. Veja [LICENSE](LICENSE) para mais detalhes.
