import 'media_models.dart';

class WatchProgress {
  const WatchProgress({
    required this.key,
    required this.mediaId,
    this.episodeId,
    required this.sourceId,
    required this.mediaType,
    this.rawType,
    this.posterShape,
    required this.title,
    this.subtitle = '',
    this.posterUrl,
    this.backdropUrl,
    required this.positionSeconds,
    required this.durationSeconds,
    this.streamUrl,
    required this.updatedAt,
  });

  final String key;
  final String mediaId;
  final String? episodeId;
  final String sourceId;
  final MediaType mediaType;
  final String? rawType;
  final String? posterShape;
  final String title;
  final String subtitle;
  final String? posterUrl;
  final String? backdropUrl;
  final int positionSeconds;
  final int durationSeconds;
  final String? streamUrl;
  final DateTime updatedAt;

  double get progressRatio {
    if (durationSeconds <= 0) return 0.0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  int get remainingSeconds {
    if (durationSeconds <= positionSeconds) return 0;
    return durationSeconds - positionSeconds;
  }

  bool get isCompleted => durationSeconds > 0 && progressRatio >= 0.94;

  static String buildKey(String mediaId, {String? episodeId}) {
    if (episodeId == null || episodeId.isEmpty) return mediaId;
    return '$mediaId::$episodeId';
  }

  MediaItem toMediaItem() => MediaItem(
    id: mediaId,
    sourceId: sourceId,
    title: title,
    type: mediaType,
    rawType: rawType,
    posterShape: posterShape,
    posterUrl: posterUrl,
    backdropUrl: backdropUrl,
  );
}

class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.mediaId,
    this.episodeId,
    required this.sourceId,
    required this.mediaType,
    this.rawType,
    this.posterShape,
    required this.title,
    this.subtitle = '',
    this.posterUrl,
    this.backdropUrl,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.watchedAt,
  });

  final int id;
  final String mediaId;
  final String? episodeId;
  final String sourceId;
  final MediaType mediaType;
  final String? rawType;
  final String? posterShape;
  final String title;
  final String subtitle;
  final String? posterUrl;
  final String? backdropUrl;
  final int positionSeconds;
  final int durationSeconds;
  final DateTime watchedAt;

  double get progressRatio {
    if (durationSeconds <= 0) return 0.0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  MediaItem toMediaItem() => MediaItem(
    id: mediaId,
    sourceId: sourceId,
    title: title,
    type: mediaType,
    rawType: rawType,
    posterShape: posterShape,
    posterUrl: posterUrl,
    backdropUrl: backdropUrl,
  );
}

class AppSettings {
  const AppSettings({
    this.hardwareAcceleration = true,
    this.preferredLanguage = 'pt-BR',
    this.subtitleSize = 20.0,
    this.autoNextEpisode = true,
  });

  final bool hardwareAcceleration;
  final String preferredLanguage;
  final double subtitleSize;
  final bool autoNextEpisode;

  AppSettings copyWith({
    bool? hardwareAcceleration,
    String? preferredLanguage,
    double? subtitleSize,
    bool? autoNextEpisode,
  }) {
    return AppSettings(
      hardwareAcceleration: hardwareAcceleration ?? this.hardwareAcceleration,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      subtitleSize: subtitleSize ?? this.subtitleSize,
      autoNextEpisode: autoNextEpisode ?? this.autoNextEpisode,
    );
  }
}
