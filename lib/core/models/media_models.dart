import '../utils/channel_logo_resolver.dart';

enum MediaType {
  movie,
  series,
  anime,
  live;

  String get labelPtBr {
    switch (this) {
      case MediaType.movie:
        return 'Filmes';
      case MediaType.series:
        return 'Séries';
      case MediaType.anime:
        return 'Animes';
      case MediaType.live:
        return 'Ao Vivo';
    }
  }

  String get singularLabelPtBr {
    switch (this) {
      case MediaType.movie:
        return 'Filme';
      case MediaType.series:
        return 'Série';
      case MediaType.anime:
        return 'Anime';
      case MediaType.live:
        return 'Ao Vivo';
    }
  }

  String get stremioType {
    switch (this) {
      case MediaType.movie:
        return 'movie';
      case MediaType.series:
        return 'series';
      case MediaType.anime:
        return 'anime';
      case MediaType.live:
        return 'channel';
    }
  }

  static MediaType fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'series':
      case 'show':
      case 'tvshow':
        return MediaType.series;
      case 'anime':
        return MediaType.anime;
      case 'tv':
      case 'live':
      case 'channel':
        return MediaType.live;
      case 'movie':
      default:
        return MediaType.movie;
    }
  }
}

class EpisodeItem {
  const EpisodeItem({
    required this.id,
    required this.season,
    required this.episode,
    required this.title,
    this.overview = '',
    this.thumbnailUrl,
    this.released,
  });

  final String id;
  final int season;
  final int episode;
  final String title;
  final String overview;
  final String? thumbnailUrl;
  final String? released;

  String get shortCode => 'T$season:E$episode';

  String get displaySubtitle =>
      title.isNotEmpty ? '$shortCode • $title' : shortCode;

  Map<String, dynamic> toJson() => {
    'id': id,
    'season': season,
    'episode': episode,
    'title': title,
    'overview': overview,
    'thumbnailUrl': thumbnailUrl,
    'released': released,
  };

  factory EpisodeItem.fromJson(Map<String, dynamic> json) {
    final seasonVal = _parseInt(json['season'], fallback: 1);
    final episodeVal = _parseInt(
      json['episode'] ?? json['number'],
      fallback: 1,
    );
    return EpisodeItem(
      id: (json['id'] ?? '$seasonVal:$episodeVal').toString(),
      season: seasonVal,
      episode: episodeVal,
      title: (json['title'] ?? json['name'] ?? 'Episódio $episodeVal')
          .toString(),
      overview: (json['overview'] ?? json['description'] ?? '').toString(),
      thumbnailUrl: _nullableString(json['thumbnailUrl'] ?? json['thumbnail']),
      released: _nullableString(json['released']),
    );
  }
}

class MediaItem {
  const MediaItem({
    required this.id,
    required this.sourceId,
    required this.title,
    required this.type,
    this.rawType,
    this.posterShape,
    this.logoUrl,
    this.posterUrl,
    this.backdropUrl,
    this.overview = '',
    this.year,
    this.rating,
    this.genres = const [],
    this.runtime,
    this.episodes = const [],
  });

  final String id;
  final String sourceId;
  final String title;
  final MediaType type;
  final String? rawType;
  final String? posterShape;
  final String? logoUrl;
  final String? posterUrl;
  final String? backdropUrl;
  final String overview;
  final String? year;
  final double? rating;
  final List<String> genres;
  final String? runtime;
  final List<EpisodeItem> episodes;

  static final RegExp _imdbRegex = RegExp(r'^tt\d+$');

  String get effectiveStremioType =>
      (rawType != null && rawType!.trim().isNotEmpty)
      ? rawType!.trim()
      : type.stremioType;

  bool get prefersLandscapeCard =>
      posterShape?.toLowerCase() == 'landscape' || type == MediaType.live;

  bool get isEpisodic =>
      type == MediaType.series || type == MediaType.anime || episodes.isNotEmpty;

  String? get effectiveBackdropUrl {
    if (backdropUrl != null && backdropUrl!.trim().isNotEmpty) {
      return backdropUrl;
    }
    if (_imdbRegex.hasMatch(id)) {
      return 'https://images.metahub.space/background/medium/$id/img';
    }
    return posterUrl;
  }

  String? get effectiveLogoUrl {
    if (logoUrl != null && logoUrl!.trim().isNotEmpty) {
      return logoUrl;
    }
    if (_imdbRegex.hasMatch(id)) {
      return 'https://images.metahub.space/logo/medium/$id/img';
    }
    return null;
  }

  String? get channelFallbackLogoUrl => type == MediaType.live
      ? ChannelLogoResolver.resolveFallbackLogo(title: title, id: id)
      : null;

  MediaItem copyWith({
    String? id,
    String? sourceId,
    String? title,
    MediaType? type,
    String? rawType,
    String? posterShape,
    String? logoUrl,
    String? posterUrl,
    String? backdropUrl,
    String? overview,
    String? year,
    double? rating,
    List<String>? genres,
    String? runtime,
    List<EpisodeItem>? episodes,
  }) {
    return MediaItem(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      title: title ?? this.title,
      type: type ?? this.type,
      rawType: rawType ?? this.rawType,
      posterShape: posterShape ?? this.posterShape,
      logoUrl: logoUrl ?? this.logoUrl,
      posterUrl: posterUrl ?? this.posterUrl,
      backdropUrl: backdropUrl ?? this.backdropUrl,
      overview: overview ?? this.overview,
      year: year ?? this.year,
      rating: rating ?? this.rating,
      genres: genres ?? this.genres,
      runtime: runtime ?? this.runtime,
      episodes: episodes ?? this.episodes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sourceId': sourceId,
    'title': title,
    'type': type.name,
    'rawType': rawType,
    'posterShape': posterShape,
    'logoUrl': logoUrl,
    'posterUrl': posterUrl,
    'backdropUrl': backdropUrl,
    'overview': overview,
    'year': year,
    'rating': rating,
    'genres': genres,
    'runtime': runtime,
    'episodes': episodes.map((e) => e.toJson()).toList(),
  };

  factory MediaItem.fromJson(Map<String, dynamic> json, {String? sourceId}) {
    final rawGenres = json['genres'];
    final parsedGenres = rawGenres is List
        ? rawGenres.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    final rawEpisodes = json['episodes'];
    final parsedEpisodes = rawEpisodes is List
        ? rawEpisodes
              .whereType<Map>()
              .map(
                (e) => EpisodeItem.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : <EpisodeItem>[];

    final rawTypeValue = _nullableString(json['rawType'] ?? json['type']);

    return MediaItem(
      id: (json['id'] ?? '').toString(),
      sourceId: sourceId ?? (json['sourceId'] ?? '').toString(),
      title: (json['title'] ?? json['name'] ?? 'Sem título').toString(),
      type: MediaType.fromString(rawTypeValue),
      rawType: rawTypeValue,
      posterShape: _nullableString(json['posterShape']),
      logoUrl: _nullableString(json['logoUrl'] ?? json['logo']),
      posterUrl: _nullableString(json['posterUrl'] ?? json['poster']),
      backdropUrl: _nullableString(
        json['backdropUrl'] ?? json['background'] ?? json['banner'],
      ),
      overview: (json['overview'] ?? json['description'] ?? '').toString(),
      year: _nullableString(json['year'] ?? json['releaseInfo']),
      rating: _parseDouble(json['rating'] ?? json['imdbRating']),
      genres: parsedGenres,
      runtime: _nullableString(json['runtime']),
      episodes: parsedEpisodes,
    );
  }
}

class SubtitleTrackInfo {
  const SubtitleTrackInfo({
    required this.id,
    required this.url,
    required this.lang,
    this.label,
  });

  final String id;
  final String url;
  final String lang;
  final String? label;

  String get displayName =>
      (label != null && label!.trim().isNotEmpty) ? label! : lang.toUpperCase();

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'lang': lang,
    'label': label,
  };

  factory SubtitleTrackInfo.fromJson(Map<String, dynamic> json) {
    final url = (json['url'] ?? '').toString();
    final lang = (json['lang'] ?? json['language'] ?? 'und').toString();
    return SubtitleTrackInfo(
      id: (json['id'] ?? url).toString(),
      url: url,
      lang: lang,
      label: _nullableString(json['label'] ?? json['name']),
    );
  }
}

class StreamSource {
  const StreamSource({
    this.url,
    this.infoHash,
    this.fileIdx,
    this.filename,
    this.trackers = const [],
    required this.name,
    this.description = '',
    required this.addonName,
    this.headers = const {},
    this.subtitles = const [],
  });

  final String? url;
  final String? infoHash;
  final int? fileIdx;
  final String? filename;
  final List<String> trackers;
  final String name;
  final String description;
  final String addonName;
  final Map<String, String> headers;
  final List<SubtitleTrackInfo> subtitles;

  bool get isDirectPlayable =>
      url != null &&
      (url!.startsWith('http://') || url!.startsWith('https://'));

  bool get isTorrent =>
      (infoHash != null && infoHash!.trim().isNotEmpty) ||
      (url != null && url!.startsWith('magnet:'));

  String get _combinedText => '$name $description ${filename ?? ''}';

  int? get seeders {
    final m1 = RegExp(r'👤\s*(\d+)').firstMatch(_combinedText);
    if (m1 != null) return int.tryParse(m1.group(1)!);
    final m2 = RegExp(
      r'\b(?:seeds?|seeders?|peers?)[:\s]+(\d+)',
      caseSensitive: false,
    ).firstMatch(_combinedText);
    if (m2 != null) return int.tryParse(m2.group(1)!);
    return null;
  }

  int get resolutionScore {
    final lower = _combinedText.toLowerCase();
    if (lower.contains('1080p') || lower.contains('fhd')) return 300;
    if (lower.contains('720p') || lower.contains(' hd')) return 240;
    if (lower.contains('2160p') || lower.contains('4k') || lower.contains('uhd')) {
      return 180;
    }
    if (lower.contains('480p')) return 90;
    return 120;
  }

  String get qualityBadge {
    final lower = _combinedText.toLowerCase();
    if (lower.contains('2160p') || lower.contains('4k') || lower.contains('uhd')) {
      return '4K';
    }
    if (lower.contains('1080p') || lower.contains('fhd')) return '1080p';
    if (lower.contains('720p')) return '720p';
    if (lower.contains('480p')) return '480p';
    return isDirectPlayable ? 'HLS' : 'P2P';
  }

  bool get isUndesirableFormat => RegExp(
    r'\b(3d|sbs|hsbs|full-sbs|cam|hdcam|ts|telesync|hdts)\b',
    caseSensitive: false,
  ).hasMatch(_combinedText);

  bool get hasPtBrAudio => RegExp(
    r'\b(dublado|dub|pt-br|ptbr|portugues|português|dual|multi|nacional)\b|🇧🇷|🇵🇹',
    caseSensitive: false,
  ).hasMatch(_combinedText);

  String get displayTitle {
    final cleanName = name.trim().replaceAll('\n', ' • ');
    final cleanDesc = description.trim().replaceAll('\n', ' • ');
    if (cleanName.isNotEmpty && cleanDesc.isNotEmpty) {
      return '$cleanName — $cleanDesc';
    }
    if (cleanName.isNotEmpty) return cleanName;
    if (cleanDesc.isNotEmpty) return cleanDesc;
    return addonName;
  }

  Map<String, dynamic> toJson() => {
    'url': url,
    'infoHash': infoHash,
    'fileIdx': fileIdx,
    'filename': filename,
    'trackers': trackers,
    'name': name,
    'description': description,
    'addonName': addonName,
    'headers': headers,
    'subtitles': subtitles.map((s) => s.toJson()).toList(),
  };
}

class CatalogSection {
  const CatalogSection({
    required this.id,
    required this.title,
    required this.sourceName,
    required this.type,
    required this.items,
  });

  final String id;
  final String title;
  final String sourceName;
  final MediaType type;
  final List<MediaItem> items;

  bool get isLandscapeSection =>
      type == MediaType.live ||
      (items.isNotEmpty && items.first.prefersLandscapeCard);
}

String? _nullableString(dynamic value) {
  if (value == null) return null;
  final s = value.toString().trim();
  return s.isEmpty ? null : s;
}

int _parseInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double? _parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '.'));
}
