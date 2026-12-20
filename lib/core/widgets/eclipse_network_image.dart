import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/media_models.dart';
import '../theme/eclipse_theme.dart';

/// Fast desktop network image widget that avoids JSON cache disk thrashing and
/// negatively caches unreachable hosts (such as ISP-blocked domains) so dead
/// image URLs render fallback artwork in 0ms without blocking scrolling.
class EclipseNetworkImage extends StatelessWidget {
  const EclipseNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.fallback,
  });

  final String? url;
  final BoxFit fit;
  final int? cacheWidth;
  final Widget? fallback;

  static final Map<String, DateTime> _deadHosts = {};
  static final Set<String> _failedUrls = {};
  static const Duration _deadHostCooldown = Duration(minutes: 5);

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

  @override
  Widget build(BuildContext context) {
    final trimmed = url?.trim();
    if (trimmed == null ||
        trimmed.isEmpty ||
        (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) ||
        _isKnownUnavailable(trimmed)) {
      return fallback ?? const SizedBox.shrink();
    }

    return Image.network(
      trimmed,
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      headers: const {
        'User-Agent':
            'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
        'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
      },
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return child;
        }
        return fallback ?? const SizedBox.shrink();
      },
      errorBuilder: (context, error, stackTrace) {
        _recordFailure(trimmed, error);
        return fallback ?? const SizedBox.shrink();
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
              ? const [Color(0xFF1D1812), Color(0xFF0E0E13)]
              : const [Color(0xFF1A1A22), Color(0xFF0E0E13)],
        ),
      ),
      padding: EdgeInsets.all(compact ? 10 : 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isLive ? Icons.live_tv_rounded : Icons.movie_filter_outlined,
            color: EclipseColors.coronaAmber.withValues(alpha: 0.55),
            size: compact ? 24 : 30,
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: EclipseColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
