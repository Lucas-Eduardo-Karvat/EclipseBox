import 'package:eclipse_box/core/utils/channel_logo_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('resolves official Brazilian and international TV channel logo URLs', () {
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'Premiere 1'),
      endsWith('/countries/brazil/premiere-br.png'),
    );
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'SporTV 2 HD'),
      endsWith('/countries/brazil/sportv2-br.png'),
    );
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'Multishow'),
      endsWith('/countries/brazil/multishow-br.png'),
    );
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'Globo SP'),
      endsWith('/countries/brazil/globo-br.png'),
    );
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'ESPN 2'),
      endsWith('/countries/united-states/espn-2-us.png'),
    );
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'Telecine Pipoca'),
      endsWith('/countries/brazil/tele-cine-pipoca-br.png'),
    );
    expect(
      ChannelLogoResolver.resolveFallbackLogo(title: 'Cartoon Network'),
      endsWith('/countries/brazil/cartoon-network-br.png'),
    );
  });
}
