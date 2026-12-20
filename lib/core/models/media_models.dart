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
  final String? posterUrl;
  final String? backdropUrl;
  final String overview;
  final String? year;
  final double? rating;
  final List<String> genres;
  final String? runtime;
  final List<EpisodeItem> episodes;

  String get effectiveStremioType =>
      (rawType != null && rawType!.trim().isNotEmpty)
      ? rawType!.trim()
      : type.stremioType;

  bool get prefersLandscapeCard =>
      posterShape?.toLowerCase() == 'landscape' || type == MediaType.live;

  bool get isEpisodic =>
      type == MediaType.series || type == MediaType.anime || episodes.isNotEmpty;

  MediaItem copyWith({
    String? id,
    String? sourceId,
    String? title,
    MediaType? type,
    String? rawType,
    String? posterShape,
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
    required this.name,
    this.description = '',
    required this.addonName,
    this.headers = const {},
    this.subtitles = const [],
  });

  final String? url;
  final String? infoHash;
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

  String get displayTitle {
    if (name.trim().isNotEmpty && description.trim().isNotEmpty) {
      return '${name.trim()} — ${description.trim().replaceAll('\n', ' • ')}';
    }
    if (name.trim().isNotEmpty) return name.trim();
    if (description.trim().isNotEmpty) {
      return description.trim().replaceAll('\n', ' • ');
    }
    return addonName;
  }

  Map<String, dynamic> toJson() => {
    'url': url,
    'infoHash': infoHash,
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
