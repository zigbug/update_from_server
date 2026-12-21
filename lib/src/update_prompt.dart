import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'ota_client.dart';
import 'update_downloader.dart';
import 'update_info.dart';
import 'update_installer.dart';

/// Checks for an update via `/api/v1/check` and, if available, shows a prompt.
///
/// When the user confirms, the update is downloaded (with SHA-256 verification)
/// and the platform installer is launched.
///
/// Returns `true` if an install flow was started.
Future<bool> checkAndPromptUpdate(
  BuildContext context, {
  required OtaClient client,
  String channel = 'stable',
  String arch = 'universal',
  String? platform,
  String? currentVersion,
  int? currentBuildNumber,
  bool usePackageInfo = true,
}) async {
  final resolvedPlatform = platform ?? _defaultPlatform();
  final resolved = await _resolveCurrentVersion(
    currentVersion: currentVersion,
    currentBuildNumber: currentBuildNumber,
    usePackageInfo: usePackageInfo,
  );

  final update = await client.check(
    platform: resolvedPlatform,
    channel: channel,
    arch: arch,
    currentVersion: resolved.version,
    currentBuildNumber: resolved.buildNumber,
  );
  if (update == null || !context.mounted) return false;
  return promptAndInstallUpdate(context, update);
}

/// Checks for an update via a "simple latest" info endpoint and, if available,
/// shows a prompt.
///
/// Designed for backends like Konfograf that expose:
/// - `GET /app/apk/latest/info` -> JSON with version/versionCode/downloadUrl/sha256/...
/// - `GET /app/apk/latest` -> APK file
///
/// Comparison rule: update is available when `remote.versionCode > currentBuildNumber`.
/// The [infoPath] download URL may be relative; it is resolved against [OtaClient.baseUrl].
///
/// Returns `true` if an install flow was started.
Future<bool> checkAndPromptLatestUpdate(
  BuildContext context, {
  required OtaClient client,
  String infoPath = '/app/apk/latest/info',
  String? platform,
  String channel = 'stable',
  String arch = 'universal',
  String? currentVersion,
  int? currentBuildNumber,
  bool usePackageInfo = true,
  String app = '',
  String name = '',
}) async {
  final resolvedPlatform = platform ?? _defaultPlatform();
  final resolved = await _resolveCurrentVersion(
    currentVersion: currentVersion,
    currentBuildNumber: currentBuildNumber,
    usePackageInfo: usePackageInfo,
  );

  final update = await client.checkLatest(
    infoPath: infoPath,
    currentBuildNumber: resolved.buildNumber,
    currentVersion: resolved.version,
    platform: resolvedPlatform,
    channel: channel,
    arch: arch,
    app: app,
    name: name,
  );
  if (update == null || !context.mounted) return false;
  return promptAndInstallUpdate(context, update);
}

/// Shows the update prompt and, if accepted, downloads and installs [update].
///
/// Returns `true` if an install flow was started.
Future<bool> promptAndInstallUpdate(
  BuildContext context,
  UpdateInfo update, {
  UpdateDownloader? downloader,
}) async {
  final accepted = await showUpdatePrompt(context, update);
  if (accepted != true || !context.mounted) return false;
  await downloadAndInstallUpdate(context, update, downloader: downloader);
  return true;
}

/// Shows a confirmation dialog for [update]. Returns `true` when the user
/// accepts, `false` when declined, or `null` when dismissed.
Future<bool?> showUpdatePrompt(BuildContext context, UpdateInfo update) {
  final notes = update.releaseNotes.trim();
  return showDialog<bool>(
    context: context,
    barrierDismissible: !update.mandatory,
    builder: (ctx) => PopScope(
      canPop: !update.mandatory,
      child: AlertDialog(
        title: Text(
          update.mandatory ? 'Требуется обновление' : 'Доступно обновление',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_displayName(update)),
              if (update.size > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'Размер: ${_formatBytes(update.size)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Что нового:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(notes),
              ],
            ],
          ),
        ),
        actions: [
          if (!update.mandatory)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Позже'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Установить'),
          ),
        ],
      ),
    ),
  );
}

/// Downloads [update] with a progress dialog, verifies SHA-256, then launches
/// the platform installer.
Future<void> downloadAndInstallUpdate(
  BuildContext context,
  UpdateInfo update, {
  UpdateDownloader? downloader,
}) async {
  final progress = ValueNotifier<double?>(null);
  final status = ValueNotifier<String>('Подготовка...');

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Загрузка обновления'),
        content: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (ctx, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: value),
              const SizedBox(height: 12),
              ValueListenableBuilder<String>(
                valueListenable: status,
                builder: (ctx, text, _) => Text(text),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  String? downloadedPath;
  try {
    final dl = downloader ?? UpdateDownloader();
    downloadedPath = await dl.download(
      update,
      onProgress: (received, total) {
        if (total > 0) {
          progress.value = received / total;
          status.value = '${_formatBytes(received)} / ${_formatBytes(total)}';
        } else {
          progress.value = null;
          status.value = _formatBytes(received);
        }
      },
    );
    status.value = 'Запуск установки...';
    progress.value = null;
    await UpdateInstaller.install(downloadedPath);
  } on UpdateInstallPermissionException catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      final path = downloadedPath;
      if (path != null) {
        await _showInstallPermissionDialog(context, path, e.message);
      } else {
        await _showUpdateErrorDialog(context, '$e');
      }
      return;
    }
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      await _showUpdateErrorDialog(context, '$e');
      return;
    }
  }
  if (context.mounted) {
    Navigator.of(context, rootNavigator: true).pop();
  }
}

Future<void> _showInstallPermissionDialog(
  BuildContext context,
  String filePath,
  String message,
) async {
  var installing = false;
  String? errorText;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Нужно разрешение'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$message\n\nОткройте настройки и разрешите установку приложений из этого источника, затем вернитесь и нажмите «Установить». APK уже скачан, повторная загрузка не нужна.',
            ),
            if (errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                errorText!,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ],
            if (installing) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: installing ? null : () => Navigator.of(ctx).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: installing
                ? null
                : () async {
                    try {
                      await UpdateInstaller.openInstallSettings();
                    } catch (e) {
                      if (!ctx.mounted) return;
                      setState(() {
                        errorText = '$e';
                      });
                    }
                  },
            child: const Text('Открыть настройки'),
          ),
          FilledButton(
            onPressed: installing
                ? null
                : () async {
                    setState(() {
                      installing = true;
                      errorText = null;
                    });
                    try {
                      await UpdateInstaller.install(filePath);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } on UpdateInstallPermissionException catch (e) {
                      if (!ctx.mounted) return;
                      setState(() {
                        installing = false;
                        errorText = e.message;
                      });
                    } catch (e) {
                      if (!ctx.mounted) return;
                      setState(() {
                        installing = false;
                        errorText = '$e';
                      });
                    }
                  },
            child: const Text('Установить'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _showUpdateErrorDialog(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Ошибка обновления'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

class _ResolvedVersion {
  const _ResolvedVersion({this.version, this.buildNumber});
  final String? version;
  final int? buildNumber;
}

Future<_ResolvedVersion> _resolveCurrentVersion({
  String? currentVersion,
  int? currentBuildNumber,
  required bool usePackageInfo,
}) async {
  var version = currentVersion;
  var build = currentBuildNumber;
  if (usePackageInfo && (version == null || build == null)) {
    try {
      final info = await PackageInfo.fromPlatform();
      version ??= info.version;
      build ??= int.tryParse(info.buildNumber);
    } catch (_) {}
  }
  return _ResolvedVersion(version: version, buildNumber: build);
}

String _defaultPlatform() {
  if (Platform.isAndroid) return 'android';
  if (Platform.isWindows) return 'windows';
  if (Platform.isLinux) return 'linux';
  return 'android';
}

String _displayName(UpdateInfo update) {
  final name = update.name.isNotEmpty ? update.name : update.app;
  final version = update.version.isNotEmpty
      ? update.version
      : 'build ${update.buildNumber}';
  if (name.isNotEmpty) return '$name $version (${update.buildNumber})';
  return '?????? $version (${update.buildNumber})';
}

String _formatBytes(int bytes) {
  const units = ['?', '??', '??', '??'];
  double value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = value >= 10 || unit == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
  return '$text ${units[unit]}';
}
