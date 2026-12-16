/// Where the app finds its remotely published data.
///
/// The channel list lives in this repository at `app/assets/channels.json` —
/// the same file that is bundled into the app — so editing it on GitHub
/// reaches every installed copy on its next launch, without an app update.
class AppConfig {
  static const githubOwner = 'MahdiEslami0';
  static const githubRepo = 'telelegion';
  static const _channelsPath = 'app/assets/channels.json';

  /// Tried in order. jsDelivr mirrors GitHub and is reachable from networks
  /// where raw.githubusercontent.com is blocked.
  static const channelListUrls = [
    'https://raw.githubusercontent.com/$githubOwner/$githubRepo/main/$_channelsPath',
    'https://cdn.jsdelivr.net/gh/$githubOwner/$githubRepo@main/$_channelsPath',
  ];

  static const latestReleaseApi =
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest';

  static const releasesPage =
      'https://github.com/$githubOwner/$githubRepo/releases/latest';
}
