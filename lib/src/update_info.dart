/// Information about an available update.
///
/// Supports both the `/api/v1/check` response format and the "simple latest"
/// info format (e.g. `/app/apk/latest/info`).
class UpdateInfo {
  const UpdateInfo({
    required this.update,
    required this.app,
    required this.name,
    required this.platform,
    required this.arch,
    required this.channel,
    required this.version,
    required this.buildNumber,
    required this.downloadUrl,
    required this.size,
    required this.sha256,
    required this.releaseNotes,
    required this.mandatory,
    required this.minVersion,
    required this.publishedAt,
    this.fileName = '',
    this.id = '',
  });

  /// Whether the server reports that an update is available.
  final bool update;

  final String app;
  final String name;
  final String platform;
  final String arch;
  final String channel;

  /// Semantic version string of the release (e.g. `1.2.0`).
  final String version;

  /// Integer build number of the release.
  final int buildNumber;

  /// Absolute URL to download the artifact.
  final String downloadUrl;

  /// File size in bytes.
  final int size;

  /// Lowercase hex SHA-256 of the artifact.
  final String sha256;

  final String releaseNotes;
  final bool mandatory;
  final String minVersion;
  final DateTime? publishedAt;

  /// Original file name from the server (when provided).
  final String fileName;

  /// Release identifier from the server (when provided).
  final String id;

  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    return UpdateInfo(
      update: json['update'] == true,
      app: json['app'] as String? ?? '',
      name: json['name'] as String? ?? '',
      platform: json['platform'] as String? ?? '',
      arch: json['arch'] as String? ?? '',
      channel: json['channel'] as String? ?? '',
      version: json['version'] as String? ?? '',
      buildNumber: _asInt(json['buildNumber']),
      downloadUrl: json['downloadUrl'] as String? ?? '',
      size: _asInt(json['size']),
      sha256: (json['sha256'] as String? ?? '').toLowerCase(),
      releaseNotes: json['releaseNotes'] as String? ?? '',
      mandatory: json['mandatory'] == true,
      minVersion: json['minVersion'] as String? ?? '',
      publishedAt: json['publishedAt'] is String
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
      fileName: json['fileName'] as String? ?? '',
      id: json['id'] as String? ?? '',
    );
  }

  /// Parses a "simple latest" info response (e.g. `/app/apk/latest/info`).
  ///
  /// The backend provides: `id`, `version`, `versionCode`, `releaseNotes`,
  /// `fileName`, `fileSize`, `sha256`, `downloadUrl`, `createdAt`.
  /// [downloadUrl] is resolved against [baseUrl] when relative.
  /// [update] should be decided by the caller (client-side comparison).
  factory UpdateInfo.fromLatestJson(
    Map<String, dynamic> json, {
    required String baseUrl,
    bool update = false,
    String platform = 'android',
    String channel = 'stable',
    String arch = 'universal',
    String app = '',
    String name = '',
  }) {
    final rawDownloadUrl = json['downloadUrl'] as String? ?? '';
    return UpdateInfo(
      update: update,
      app: app,
      name: name,
      platform: platform,
      arch: arch,
      channel: channel,
      version: json['version'] as String? ?? '',
      buildNumber: _asInt(json['versionCode'] ?? json['buildNumber']),
      downloadUrl: resolveDownloadUrl(baseUrl, rawDownloadUrl),
      size: _asInt(json['fileSize'] ?? json['size']),
      sha256: (json['sha256'] as String? ?? '').toLowerCase(),
      releaseNotes: json['releaseNotes'] as String? ?? '',
      mandatory: json['mandatory'] == true,
      minVersion: json['minVersion'] as String? ?? '',
      publishedAt: _parseDate(json['createdAt'] ?? json['publishedAt']),
      fileName: json['fileName'] as String? ?? '',
      id: json['id'] as String? ?? '',
    );
  }

  /// Resolves [downloadUrl] against [baseUrl]. Absolute URLs are returned as-is.
  static String resolveDownloadUrl(String baseUrl, String downloadUrl) {
    if (downloadUrl.isEmpty) return downloadUrl;
    final parsed = Uri.tryParse(downloadUrl);
    if (parsed != null && parsed.hasScheme) return downloadUrl;
    final base = Uri.parse(baseUrl);
    return base.resolve(downloadUrl).toString();
  }

  static DateTime? _parseDate(Object? value) {
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}
