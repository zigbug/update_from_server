import 'dart:convert';

import 'package:http/http.dart' as http;

import 'update_info.dart';

/// Client for an OTA update server.
///
/// Supports the original `updates.905911.ru` `/api/v1/check` flow and a
/// "simple latest" flow for backends that expose a single latest-info endpoint
/// (for example `/app/apk/latest/info`).
class OtaClient {
  OtaClient({
    required this.baseUrl,
    this.appKey,
    this.packageName,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// Public origin of the server, e.g. `https://updates.905911.ru:8450`.
  final String baseUrl;

  /// Application key registered on the server (used by `/api/v1/check` mode).
  final String? appKey;

  /// Android package name (alternative to [appKey], used by `/api/v1/check`).
  final String? packageName;

  final http.Client _http;

  /// Checks for updates using `/api/v1/check`.
  ///
  /// Returns an [UpdateInfo] with `update == true` when a newer release is
  /// available, or `null` when there is no update.
  ///
  /// [currentBuildNumber] takes priority over [currentVersion] on the server.
  Future<UpdateInfo?> check({
    String platform = 'android',
    String channel = 'stable',
    String arch = 'universal',
    String? currentVersion,
    int? currentBuildNumber,
  }) async {
    if (appKey == null && packageName == null) {
      throw ArgumentError(
        'Either appKey or packageName must be provided for check()',
      );
    }
    final uri = _resolveUri('/api/v1/check').replace(
      queryParameters: {
        'key': ?appKey,
        if (appKey == null) 'package': ?packageName,
        'platform': platform,
        'channel': channel,
        'arch': arch,
        'version': ?currentVersion,
        if (currentBuildNumber != null) 'build': '$currentBuildNumber',
      },
    );

    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw OtaException(
        'Update check failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final info = UpdateInfo.fromJson(data);
    if (!info.update) return null;
    return info;
  }

  /// Fetches latest update info from a "simple latest" endpoint.
  ///
  /// This does not compare versions; it only reads and maps the response.
  /// Use [checkLatest] to fetch and compare against the current build.
  ///
  /// [infoPath] defaults to `/app/apk/latest/info`.
  Future<UpdateInfo> fetchLatestInfo({
    String infoPath = '/app/apk/latest/info',
    String platform = 'android',
    String channel = 'stable',
    String arch = 'universal',
    String app = '',
    String name = '',
  }) async {
    final uri = _resolveUri(infoPath);
    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw OtaException(
        'Latest info request failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return UpdateInfo.fromLatestJson(
      data,
      baseUrl: baseUrl,
      platform: platform,
      channel: channel,
      arch: arch,
      app: app,
      name: name,
    );
  }

  /// Checks a "simple latest" endpoint and returns an [UpdateInfo] when a
  /// newer build is available.
  ///
  /// Comparison rule: update is available when `remote.versionCode > currentBuildNumber`.
  /// If [currentBuildNumber] is null, it is treated as `0` (so any remote
  /// build > 0 is considered an update).
  ///
  /// Returns `null` when no update is available.
  Future<UpdateInfo?> checkLatest({
    String infoPath = '/app/apk/latest/info',
    int? currentBuildNumber,
    String? currentVersion,
    String platform = 'android',
    String channel = 'stable',
    String arch = 'universal',
    String app = '',
    String name = '',
  }) async {
    final info = await fetchLatestInfo(
      infoPath: infoPath,
      platform: platform,
      channel: channel,
      arch: arch,
      app: app,
      name: name,
    );
    final currentBuild = currentBuildNumber ?? 0;
    final hasUpdate = info.buildNumber > currentBuild;
    if (!hasUpdate) return null;
    // Return a copy with update=true for consistency with check().
    return UpdateInfo(
      update: true,
      app: info.app,
      name: info.name,
      platform: info.platform,
      arch: info.arch,
      channel: info.channel,
      version: info.version,
      buildNumber: info.buildNumber,
      downloadUrl: info.downloadUrl,
      size: info.size,
      sha256: info.sha256,
      releaseNotes: info.releaseNotes,
      mandatory: info.mandatory,
      minVersion: info.minVersion,
      publishedAt: info.publishedAt,
      fileName: info.fileName,
      id: info.id,
    );
  }

  Uri _resolveUri(String path) {
    final b = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final p = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$b$p');
  }

  /// Closes the underlying HTTP client if it was created by this instance.
  void close() => _http.close();
}

class OtaException implements Exception {
  OtaException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => 'OtaException: $message';
}
