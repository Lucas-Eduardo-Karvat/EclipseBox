/// Resolves official transparent PNG logos for Brazilian and international TV
/// channels from the open-source `tv-logo/tv-logos` repository when a provider's
/// primary poster domain is blocked or offline.
class ChannelLogoResolver {
  ChannelLogoResolver._();

  static const String _brBase =
      'https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/brazil/';
  static const String _usBase =
      'https://raw.githubusercontent.com/tv-logo/tv-logos/main/countries/united-states/';

  /// Ordered from more specific patterns to general network names so e.g.
  /// `sportv 2` matches `sportv2-br.png` before `sportv-br.png`.
  static final List<_LogoRule> _rules = [
    // Sports
    _br('premiere', 'premiere-br.png'),
    _br('sportv 3', 'sportv3-br.png'),
    _br('sportv3', 'sportv3-br.png'),
    _br('sportv 2', 'sportv2-br.png'),
    _br('sportv2', 'sportv2-br.png'),
    _br('sportv', 'sportv-br.png'),
    _br('espn 5', 'espn-5-br.png'),
    _br('espn5', 'espn-5-br.png'),
    _br('espn 4', 'espn-4-br.png'),
    _br('espn4', 'espn-4-br.png'),
    _br('espn extra', 'espn-extra-br.png'),
    _us('espn 2', 'espn-2-us.png'),
    _us('espn2', 'espn-2-us.png'),
    _us('espn', 'espn-us.png'),
    _br('fox sports 2', 'fox-sports-2-br.png'),
    _br('bandsports', 'band-sports-br.png'),
    _br('band sports', 'band-sports-br.png'),
    _br('canal off', 'canal-off-br.png'),
    _br('woohoo', 'woohoo-br.png'),
    _br('fish tv', 'fish-tv-br.png'),
    _br('x sports', 'x-sports-br.png'),
    _br('xsports', 'x-sports-br.png'),
    _br('ge tv', 'ge-tv-br.png'),

    // Brazilian Open TV & News
    _br('globo news', 'globo-news-br.png'),
    _br('globonews', 'globo-news-br.png'),
    _br('globoplay', 'globoplay-novelas-br.png'),
    _br('globo', 'globo-br.png'),
    _br('band news', 'band-news-br.png'),
    _br('bandnews', 'band-news-br.png'),
    _br('band', 'band-br.png'),
    _br('sbt news', 'sbt-news-br.png'),
    _br('sbt', 'sbt-br.png'),
    _br('record news', 'record-news-br.png'),
    _br('record', 'record-br.png'),
    _br('redetv', 'rede-tv-br.png'),
    _br('rede tv', 'rede-tv-br.png'),
    _br('tv cultura', 'tv-cultura-br.png'),
    _br('cultura', 'tv-cultura-br.png'),
    _br('tv brasil', 'tv-brasil-br.png'),
    _br('tv gazeta', 'tv-gazeta-br.png'),
    _br('tv aparecida', 'tv-aparecida-br.png'),
    _br('tv camara', 'tv-camara-br.png'),
    _br('tv senado', 'tv-senado-br.png'),
    _br('tv escola', 'tv-escola-br.png'),
    _br('futura', 'futura-br.png'),
    _br('cnn brasil money', 'cnn-brasil-money-br.png'),
    _br('cnn brasil', 'cnn-brasil-br.png'),
    _br('cnn', 'cnn-brasil-br.png'),
    _br('jovem pan news', 'jovem-pan-news-br.png'),
    _br('jovem pan', 'jovem-pan-tv-br.png'),
    _br('cnbc', 'times-brasil-cnbc-br.png'),
    _br('rede vida', 'rede-vida-br.png'),
    _br('cancao nova', 'cancao-nova-tv-br.png'),
    _br('novo tempo', 'novo-tempo-br.png'),
    _br('canal rural', 'canal-rural-br.png'),
    _br('terraviva', 'terraviva-br.png'),
    _br('agro mais', 'agro-mais-br.png'),

    // Movies & Series
    _br('telecine premium', 'tele-cine-premium-br.png'),
    _br('telecine action', 'tele-cine-action-br.png'),
    _br('telecine pipoca', 'tele-cine-pipoca-br.png'),
    _br('telecine fun', 'tele-cine-fun-br.png'),
    _br('telecine touch', 'tele-cine-touch-br.png'),
    _br('telecine cult', 'tele-cine-cult-br.png'),
    _br('telecine', 'tele-cine-premium-br.png'),
    _br('hbo 2', 'hbo-2-br.png'),
    _br('hbo2', 'hbo-2-br.png'),
    _br('hbo plus', 'hbo-plus-br.png'),
    _br('hbo family', 'hbo-family-br.png'),
    _br('hbo signature', 'hbo-signature-br.png'),
    _br('hbo xtreme', 'hbo-xtreme-br.png'),
    _br('hbo mundi', 'hbo-mundi-br.png'),
    _br('hbo pop', 'hbo-pop-br.png'),
    _br('hbo', 'hbo-br.png'),
    _br('cinemax', 'cinemax-br.png'),
    _br('cinecanal', 'cine-canal-br.png'),
    _br('cine canal', 'cine-canal-br.png'),
    _br('megapix', 'megapix-br.png'),
    _br('tnt series', 'tnt-series-br.png'),
    _br('tnt', 'tnt-br.png'),
    _br('space', 'space-br.png'),
    _br('warner', 'warner-channel-br.png'),
    _br('axn', 'axn-br.png'),
    _br('sony movies', 'sony-movies-br.png'),
    _br('sony', 'sony-channel-br.png'),
    _br('studio universal', 'studio-universal-br.png'),
    _br('universal', 'universal-tv-br.png'),
    _br('usa', 'usa-br.png'),
    _br('star channel', 'star-channel-br.png'),
    _br('paramount', 'paramount-network-br.png'),
    _br('tcm', 'tcm-br.png'),
    _br('prime box', 'prime-box-brazil-br.png'),
    _br('canal brasil', 'canal-brasil-br.png'),
    _br('a&e', 'a-and-e-br.png'),
    _br('a e', 'a-and-e-br.png'),
    _us('amc', 'amc-us.png'),
    _us('fx', 'fx-us.png'),
    _us('lifetime', 'lifetime-us.png'),

    // Entertainment, Docs & Music
    _br('multishow', 'multishow-br.png'),
    _br('gnt', 'gnt-br.png'),
    _br('bis', 'bis-br.png'),
    _br('arte 1', 'arte1-br.png'),
    _br('arte1', 'arte1-br.png'),
    _br('modo viagem', 'modo-viagem-br.png'),
    _br('sabor e arte', 'sabor-and-arte-br.png'),
    _br('trace brasil', 'trace-brasil-br.png'),
    _br('playtv', 'play-tv-br.png'),
    _br('play tv', 'play-tv-br.png'),
    _br('discovery turbo', 'discovery-turbo-br.png'),
    _br('discovery kids', 'discovery-kids-br.png'),
    _us('discovery', 'discovery-channel-us.png'),
    _us('animal planet', 'animal-planet-us.png'),
    _us('national geographic', 'national-geographic-us.png'),
    _us('nat geo', 'national-geographic-us.png'),
    _us('history', 'history-channel-us.png'),
    _us('comedy central', 'comedy-central-us.png'),
    _us('mtv', 'mtv-us.png'),

    // Kids
    _br('cartoonito', 'cartoonito-br.png'),
    _br('cartoon network', 'cartoon-network-br.png'),
    _br('cartoon', 'cartoon-network-br.png'),
    _br('gloobinho', 'gloobinho-br.png'),
    _br('gloob', 'gloob-br.png'),
    _br('dreamworks', 'dreamworks-channel-br.png'),
    _br('tooncast', 'tooncast-br.png'),
    _br('zoomoo', 'zoomoo-br.png'),
    _br('ra tim bum', 'tv-ra-tim-bum-br.png'),
    _br('box kids', 'box-kids-tv-br.png'),
    _us('nickelodeon', 'nickelodeon-us.png'),
    _us('nick', 'nickelodeon-us.png'),
    _us('disney', 'disney-channel-us.png'),
  ];

  static _LogoRule _br(String keyword, String file) =>
      _LogoRule(keyword, '$_brBase$file');

  static _LogoRule _us(String keyword, String file) =>
      _LogoRule(keyword, '$_usBase$file');

  static String? resolveFallbackLogo({required String title, String? id}) {
    final normalizedTitle = _normalize(title);
    final normalizedId = _normalize(id ?? '');

    for (final rule in _rules) {
      if (_matches(normalizedTitle, rule.keyword) ||
          (normalizedId.isNotEmpty && _matches(normalizedId, rule.keyword))) {
        return rule.url;
      }
    }
    return null;
  }

  static bool _matches(String haystack, String keyword) {
    if (haystack.isEmpty) return false;
    final escaped = RegExp.escape(keyword);
    return RegExp('(^|\\s)$escaped(\\s|\\d|\$)').hasMatch(haystack);
  }

  static String _normalize(String raw) {
    return raw
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('â', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'[^a-z0-9&]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class _LogoRule {
  const _LogoRule(this.keyword, this.url);

  final String keyword;
  final String url;
}
