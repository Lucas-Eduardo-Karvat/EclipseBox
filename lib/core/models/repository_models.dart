import 'dart:convert';

enum RepositoryKind {
  stremioManifest,
  jsPluginRepo;

  String get label {
    switch (this) {
      case RepositoryKind.stremioManifest:
        return 'Add-on Stremio (HTTP)';
      case RepositoryKind.jsPluginRepo:
        return 'Repositório JS (QuickJS)';
    }
  }

  static RepositoryKind fromString(String? value) {
    if (value == RepositoryKind.jsPluginRepo.name) {
      return RepositoryKind.jsPluginRepo;
    }
    return RepositoryKind.stremioManifest;
  }
}

class JsPluginEntry {
  const JsPluginEntry({
    required this.id,
    required this.name,
    this.version = '1.0.0',
    required this.scriptUrl,
    this.scriptCode = '',
  });

  final String id;
  final String name;
  final String version;
  final String scriptUrl;
  final String scriptCode;

  JsPluginEntry copyWith({
    String? id,
    String? name,
    String? version,
    String? scriptUrl,
    String? scriptCode,
  }) {
    return JsPluginEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      version: version ?? this.version,
      scriptUrl: scriptUrl ?? this.scriptUrl,
      scriptCode: scriptCode ?? this.scriptCode,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    'scriptUrl': scriptUrl,
    'scriptCode': scriptCode,
  };

  factory JsPluginEntry.fromJson(Map<String, dynamic> json) {
    return JsPluginEntry(
      id: (json['id'] ?? json['name'] ?? 'plugin').toString(),
      name: (json['name'] ?? json['id'] ?? 'Plugin JS').toString(),
      version: (json['version'] ?? '1.0.0').toString(),
      scriptUrl: (json['scriptUrl'] ?? json['url'] ?? '').toString(),
      scriptCode: (json['scriptCode'] ?? '').toString(),
    );
  }
}

class RepositoryConfig {
  const RepositoryConfig({
    required this.id,
    required this.name,
    required this.url,
    required this.kind,
    this.description = '',
    this.iconUrl,
    this.version = '1.0.0',
    this.enabled = true,
    this.plugins = const [],
    this.manifestJson = '',
    required this.addedAt,
  });

  final String id;
  final String name;
  final String url;
  final RepositoryKind kind;
  final String description;
  final String? iconUrl;
  final String version;
  final bool enabled;
  final List<JsPluginEntry> plugins;
  final String manifestJson;
  final DateTime addedAt;

  RepositoryConfig copyWith({
    String? id,
    String? name,
    String? url,
    RepositoryKind? kind,
    String? description,
    String? iconUrl,
    String? version,
    bool? enabled,
    List<JsPluginEntry>? plugins,
    String? manifestJson,
    DateTime? addedAt,
  }) {
    return RepositoryConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      kind: kind ?? this.kind,
      description: description ?? this.description,
      iconUrl: iconUrl ?? this.iconUrl,
      version: version ?? this.version,
      enabled: enabled ?? this.enabled,
      plugins: plugins ?? this.plugins,
      manifestJson: manifestJson ?? this.manifestJson,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, dynamic>? get parsedManifest {
    if (manifestJson.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(manifestJson);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  bool get hasCatalogs {
    if (kind == RepositoryKind.jsPluginRepo) {
      return plugins.isNotEmpty;
    }
    final catalogs = parsedManifest?['catalogs'];
    return catalogs is List && catalogs.isNotEmpty;
  }

  bool get hasStreamsResource {
    if (kind == RepositoryKind.jsPluginRepo) {
      return plugins.isNotEmpty;
    }
    final resources = parsedManifest?['resources'];
    if (resources is! List) return false;
    for (final r in resources) {
      if (r == 'stream') return true;
      if (r is Map && r['name'] == 'stream') return true;
    }
    return false;
  }

  String get capabilityBadge {
    if (hasCatalogs && hasStreamsResource) return 'Catálogo + Fontes';
    if (hasCatalogs) return 'Catálogo';
    if (hasStreamsResource) return 'Apenas Fontes/Streams';
    return 'Metadados';
  }

  String encodePluginsJson() =>
      jsonEncode(plugins.map((p) => p.toJson()).toList());

  static List<JsPluginEntry> decodePluginsJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => JsPluginEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return const [];
  }
}
