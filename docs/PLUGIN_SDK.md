# EclipseBox — Guia de Repositórios & Plugin SDK

O **EclipseBox** suporta dois formatos de repositórios externos, ambos adicionados diretamente na tela **Repositórios** colando a URL.

---

## 1. Add-ons HTTP no padrão Stremio (`manifest.json`)

Basta colar a URL de qualquer manifesto compatível com o protocolo Stremio:

```text
https://exemplo.com/manifest.json
```
*(Links `stremio://.../manifest.json` também são convertidos automaticamente para `https://`.)*

### Rotas utilizadas pelo EclipseBox
- `GET /manifest.json` — Metadados do add-on (`id`, `name`, `version`, `description`, `catalogs`, `resources`, `types`).
- `GET /catalog/{type}/{catalogId}.json` — Fileiras de catálogo na Home.
- `GET /catalog/{type}/{catalogId}/search={query}.json` — Busca global.
- `GET /meta/{type}/{id}.json` — Detalhes completos, temporadas e lista de episódios (`videos`).
- `GET /stream/{type}/{videoId}.json` — Fontes de reprodução (`url`, `behaviorHints.proxyHeaders.request`, `subtitles`, `infoHash`).
- `GET /subtitles/{type}/{videoId}.json` — Legendas externas adicionais.

---

## 2. Repositórios JavaScript Locais (`repo.json` / `.js`)

Você também pode criar um repositório próprio hospedado no GitHub (ou em qualquer servidor estático) usando um arquivo `repo.json` (ou `index.json`) apontando para scripts `.js` executados localmente pelo motor **QuickJS**.

### Exemplo de `repo.json`
```json
{
  "id": "meu-repo-js",
  "name": "Meu Repositório JS",
  "version": "1.0.0",
  "description": "Catálogo personalizado de vídeos livres",
  "plugins": [
    {
      "id": "public-domain",
      "name": "Domínio Público",
      "version": "1.0.0",
      "scriptUrl": "./plugins/public_domain.js"
    }
  ]
}
```

### Contrato de um Plugin `.js`
Cada arquivo `.js` pode exportar (via função global ou `module.exports`) até 4 funções:

```javascript
function getCatalog(page) {
  return [
    {
      id: "bbb-2008",
      title: "Big Buck Bunny",
      type: "movie",
      year: "2008",
      rating: 8.5,
      posterUrl: "https://exemplo.com/poster.jpg",
      backdropUrl: "https://exemplo.com/backdrop.jpg",
      overview: "Curta de animação open-source."
    }
  ];
}

function search(query, page) {
  return getCatalog(page).filter(function (item) {
    return item.title.toLowerCase().indexOf(query.toLowerCase()) !== -1;
  });
}

function getDetail(id) {
  return {
    id: id,
    title: "Big Buck Bunny",
    type: "movie",
    year: "2008",
    genres: ["Animação", "Curta"],
    overview: "Curta de animação open-source.",
    episodes: []
  };
}

function getStreams(id) {
  return [
    {
      name: "1080p • MP4",
      description: "Fonte direta",
      url: "https://exemplo.com/big-buck-bunny.mp4",
      headers: {
        "User-Agent": "EclipseBox/0.1.0"
      },
      subtitles: [
        {
          id: "pt-br",
          lang: "pt-BR",
          label: "Português (BR)",
          url: "https://exemplo.com/subtitles-pt.vtt"
        }
      ]
    }
  ];
}
```

> Para séries/animes, preencha o array `episodes` em `getDetail(id)` com objetos `{ id, season, episode, title, overview, thumbnailUrl }`. O `id` do episódio será passado para `getStreams(id)` ao reproduzir.
