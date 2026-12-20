# update_from_server

Flutter plugin/client for a self-hosted OTA update server compatible with
[`updates.905911.ru` API](https://github.com/zigbug/updates).

Checks for a new version, shows a prompt, downloads the artifact with SHA-256
verification, and launches platform installation on **Android**, **Windows**,
and **Linux**.

## Features

- Update check via `GET /api/v1/check` (`key` or `package`, `platform`, `channel`, `arch`, current `version`/`build`).
- **Simple latest mode** for backends with a single latest-info endpoint (e.g. `GET /app/apk/latest/info`) and direct APK URL.
- Parses update metadata: version, build number, download URL, size, SHA-256, release notes, mandatory flag.
- Downloads with progress callback and SHA-256 verification.
- Ready-to-use UI flow: prompt dialog → progress dialog → install.
- Platform install:
  - **Android**: launches system APK installer (`FileProvider` + `ACTION_VIEW`, requests `REQUEST_INSTALL_PACKAGES`).
  - **Windows**: opens the downloaded installer (`.exe`/`.msi`, etc.) via the default handler.
  - **Linux**: makes the artifact executable and opens it via `xdg-open` (works well for AppImage; other formats depend on system handlers).

## Getting started

Add the dependency:

```yaml
dependencies:
  update_from_server:
    git:
      url: https://github.com/zigbug/update_from_server.git
      ref: main # or a tag/commit
```

## Usage (updates.905911.ru `/api/v1/check` mode)

```dart
import 'package:flutter/material.dart';
import 'package:update_from_server/update_from_server.dart';

final ota = OtaClient(
  baseUrl: 'https://updates.example.com:8450',
  appKey: 'my_app_key', // or: packageName: 'com.example.app'
);

Future<void> checkUpdates(BuildContext context) async {
  await checkAndPromptUpdate(
    context,
    client: ota,
    channel: 'stable',
    // platform/arch/version/build are auto-detected when possible; override if needed.
  );
}
```

### Manual flow

```dart
final info = await ota.check(
  platform: 'windows',
  channel: 'stable',
  arch: 'x64',
  currentVersion: '1.0.0',
  currentBuildNumber: 1,
);

if (info != null) {
  final path = await UpdateDownloader().download(
    info,
    onProgress: (received, total) {
      // update UI
    },
  );
  await UpdateInstaller.install(path);
}
```

## Usage (simple latest mode, e.g. Konfograf)

For backends that expose a public latest-info endpoint without JWT:

- `GET /app/apk/latest/info` -> JSON
- `GET /app/apk/latest` -> APK file

Example response:

```json
{
  "id": "...",
  "version": "1.2.0",
  "versionCode": 12,
  "releaseNotes": "...",
  "fileName": "konfograf-1.2.0.apk",
  "fileSize": 45219840,
  "sha256": "...",
  "downloadUrl": "/app/apk/latest",
  "createdAt": "2026-12-18T12:00:00.000Z"
}
```

High-level (recommended):

```dart
import 'package:flutter/material.dart';
import 'package:update_from_server/update_from_server.dart';

final ota = OtaClient(
  baseUrl: 'https://api.konfograf.example', // no appKey/packageName needed
);

Future<void> checkUpdates(BuildContext context) async {
  await checkAndPromptLatestUpdate(
    context,
    client: ota,
    infoPath: '/app/apk/latest/info', // default
    // currentBuildNumber is read from package_info_plus automatically.
  );
}
```

Manual flow:

```dart
final ota = OtaClient(baseUrl: 'https://api.konfograf.example');

final info = await ota.checkLatest(
  infoPath: '/app/apk/latest/info',
  currentBuildNumber: 10, // from package_info/build number
);

if (info != null) {
  // info.downloadUrl is resolved to an absolute URL
  // info.buildNumber == versionCode from backend
  final path = await UpdateDownloader().download(info);
  await UpdateInstaller.install(path);
}
```

Notes for simple latest mode:
- `downloadUrl` may be relative (e.g. `/app/apk/latest`) — it is resolved against `baseUrl`.
- `versionCode` from backend is mapped to `UpdateInfo.buildNumber`.
- Update is available when `remote.versionCode > currentBuildNumber`.
- SHA-256 and size from info are used by `UpdateDownloader` for verification.

## Custom UI / reusable flow

```dart
final info = await ota.checkLatest(infoPath: '/app/apk/latest/info', currentBuildNumber: 10);
if (info != null && context.mounted) {
  final accepted = await showUpdatePrompt(context, info);
  if (accepted == true && context.mounted) {
    await downloadAndInstallUpdate(context, info);
  }
}
```

## Notes

- **Android**: if "Install unknown apps" is not allowed for your app, the system
  settings screen may be shown; the user must grant permission and retry.
- **Windows/Linux**: "install" means launching the downloaded artifact/installer;
  the exact behavior depends on the artifact type and OS configuration.
- Current version/build are read via `package_info_plus` by default in
  `checkAndPromptUpdate` / `checkAndPromptLatestUpdate`. You can pass
  `currentVersion`/`currentBuildNumber` explicitly.
- Always publish releases with correct SHA-256 when possible.

## Additional information

This package implements the public client side of the `updates` service API and
also supports simple "latest APK info" endpoints. Verify behavior with your own
server and installer formats before publishing to production.
