import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/media_models.dart';
import '../theme/eclipse_theme.dart';

/// Fast desktop network image widget with:
/// - GPU `cacheWidth` downsampling,
/// - Negative caching of DNS-blocked/unreachable hosts (like `reidosembeds.lat`)
///   so blocked domains never stall scrolling,
/// - Automatic secondary [fallbackUrl] rendering (e.g., official transparent
///   TV channel logos from `tv-logo/tv-logos` centered on a sleek studio tile).
class EclipseNetworkImage extends StatelessWidget {
  const EclipseNetworkImage({
    super.key,
    required this.url,
    this.fallbackUrl,
    this.fit = BoxFit.cover,
    this.fallbackFit = BoxFit.contain,
    this.cacheWidth,
    this.fallback,
  });

  final String? url;
  final String? fallbackUrl;
  final BoxFit fit;
  final BoxFit fallbackFit;
  final int? cacheWidth;
  final Widget? fallback;

  static final Map<String, DateTime> _deadHosts = {};
  static final Set<String> _failedUrls = {};
  static const Duration _deadHostCooldown = Duration(minutes: 5);

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
  };

  static bool _isValidHttpUrl(String? raw) {
    if (raw == null) return false;
    final trimmed = raw.trim();
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  static bool _isKnownUnavailable(String targetUrl) {
    if (_failedUrls.contains(targetUrl)) return true;
    final uri = Uri.tryParse(targetUrl);
    if (uri == null || uri.host.isEmpty) return true;
    final failedAt = _deadHosts[uri.host];
    if (failedAt != null) {
      if (DateTime.now().difference(failedAt) < _deadHostCooldown) {
        return true;
      }
      _deadHosts.remove(uri.host);
    }
    return false;
  }

  static void _recordFailure(String targetUrl, Object error) {
    _failedUrls.add(targetUrl);
    final uri = Uri.tryParse(targetUrl);
    if (uri != null && uri.host.isNotEmpty) {
      final isHostFailure =
          error is SocketException ||
          error.toString().contains('Failed host lookup') ||
          error.toString().contains('Connection refused') ||
          error.toString().contains('HandshakeException');
      if (isHostFailure) {
        _deadHosts[uri.host] = DateTime.now();
      }
    }
  }

  static void clearFailureCache() {
    _deadHosts.clear();
    _failedUrls.clear();
  }

  Widget _buildFallbackLogoOrPlaceholder() {
    final secondary = fallbackUrl?.trim();
    if (_isValidHttpUrl(secondary) && !_isKnownUnavailable(secondary!)) {
      return Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: [Color(0xFF22222B), Color(0xFF101015)],
          ),
        ),
        padding: const EdgeInsets.all(22),
        alignment: Alignment.center,
        child: Image.network(
          secondary,
          fit: fallbackFit,
          cacheWidth: cacheWidth ?? 360,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          headers: _headers,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) {
              return child;
            }
            return fallback ?? const SizedBox.shrink();
          },
          errorBuilder: (context, error, stackTrace) {
            _recordFailure(secondary, error);
            return fallback ?? const SizedBox.shrink();
          },
        ),
      );
    }
    return fallback ?? const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final primary = url?.trim();
    if (!_isValidHttpUrl(primary) || _isKnownUnavailable(primary!)) {
      return _buildFallbackLogoOrPlaceholder();
    }

    return Image.network(
      primary,
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      headers: _headers,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return child;
        }
        return fallback ?? const SizedBox.shrink();
      },
      errorBuilder: (context, error, stackTrace) {
        _recordFailure(primary, error);
        return _buildFallbackLogoOrPlaceholder();
      },
    );
  }
}

class EclipsePlaceholderArtwork extends StatelessWidget {
  const EclipsePlaceholderArtwork({
    super.key,
    required this.title,
    this.type = MediaType.movie,
    this.compact = false,
  });

  final String title;
  final MediaType type;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isLive = type == MediaType.live;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isLive
              ? const [Color(0xFF211C16), Color(0xFF0E0E13)]
              : const [Color(0xFF1A1A22), Color(0xFF0E0E13)],
        ),
      ),
      padding: EdgeInsets.all(compact ? 10 : 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isLive ? Icons.live_tv_rounded : Icons.movie_creation_outlined,
            color: EclipseColors.coronaGold.withValues(alpha: 0.60),
            size: compact ? 22 : 28,
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: EclipseColors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
