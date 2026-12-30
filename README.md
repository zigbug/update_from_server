# update_from_server

Flutter plugin/client for OTA updates from a self-hosted update server.
It checks for a new version, downloads the artifact with SHA-256 verification,
and launches platform installation on **Android**, **Windows**, and **Linux**.

[Русская версия](#русская-версия)

## Features

- Checks for updates via `GET /api/v1/check` (parameters: `key` or `package`, `platform`, `channel`, `arch`, current `version`/`build`).
- **Simple latest mode** for backends with a single endpoint that returns information about the latest version (for example, `GET /app/apk/latest/info`) and a direct download link.
- Parses metadata: version, build number, download URL, size, SHA-256, release notes, mandatory flag.
- Download with a progress callback and SHA-256 verification.
- Ready-to-use UI flow: update prompt → progress dialog → installation.
- Platform-specific installation:
  - **Android**: launches the system APK installer (`FileProvider` + `ACTION_VIEW`, requests `REQUEST_INSTALL_PACKAGES`).
  - **Windows**: opens the downloaded installer (`.exe`/`.msi`, etc.) with the default handler.
  - **Linux**: sets the executable bit and opens the file via `xdg-open` (convenient for AppImage; other formats depend on OS settings).

## Getting started

Add the dependency to `pubspec.yaml`:

```yaml
dependencies:
  update_from_server: ^0.2.5
```

Or use the Git repository directly:

```yaml
dependencies:
  update_from_server:
    git:
      url: https://github.com/zigbug/update_from_server.git
      ref: main # or a tag/commit
```

## Usage: `/api/v1/check` mode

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
    // platform/arch/version/build are detected automatically;
    // you can also pass them explicitly.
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

## Usage: simple latest mode

For backends that expose a public endpoint with information about the latest version (without JWT):

- `GET /app/apk/latest/info` → JSON
- `GET /app/apk/latest` → file (for example, an APK)

Example response:

```json
{
  "id": "...",
  "version": "1.2.0",
  "versionCode": 12,
  "releaseNotes": "...",
  "fileName": "app-1.2.0.apk",
  "fileSize": 45219840,
  "sha256": "...",
  "downloadUrl": "/app/apk/latest",
  "createdAt": "2026-12-18T12:00:00.000Z"
}
```

High-level flow (recommended):

```dart
import 'package:flutter/material.dart';
import 'package:update_from_server/update_from_server.dart';

final ota = OtaClient(
  baseUrl: 'https://api.example.com', // no appKey/packageName needed
);

Future<void> checkUpdates(BuildContext context) async {
  await checkAndPromptLatestUpdate(
    context,
    client: ota,
    infoPath: '/app/apk/latest/info', // default value
    // currentBuildNumber is read automatically via package_info_plus.
  );
}
```

Manual flow:

```dart
final ota = OtaClient(baseUrl: 'https://api.example.com');

final info = await ota.checkLatest(
  infoPath: '/app/apk/latest/info',
  currentBuildNumber: 10, // from package_info/build number
);

if (info != null) {
  // info.downloadUrl is resolved to an absolute URL
  // info.buildNumber == versionCode from the backend
  final path = await UpdateDownloader().download(info);
  await UpdateInstaller.install(path);
}
```

Notes for simple latest mode:
- `downloadUrl` may be relative (for example, `/app/apk/latest`); it is resolved against `baseUrl`.
- Backend `versionCode` is mapped to `UpdateInfo.buildNumber`.
- An update is available when `remote.versionCode > currentBuildNumber`.
- SHA-256 and size from the info endpoint are used by `UpdateDownloader` for verification.

## Custom UI

```dart
final info = await ota.checkLatest(
  infoPath: '/app/apk/latest/info',
  currentBuildNumber: 10,
);
if (info != null && context.mounted) {
  final accepted = await showUpdatePrompt(context, info);
  if (accepted == true && context.mounted) {
    await downloadAndInstallUpdate(context, info);
  }
}
```

## Notes

- **Android**: if installation from unknown sources is not allowed for the app, the system settings screen may open; after granting the permission, the installation can be retried.
- **Windows/Linux**: "installation" means launching the downloaded artifact/installer; behavior depends on the file type and OS settings.
- Current version/build are read via `package_info_plus` by default in `checkAndPromptUpdate` / `checkAndPromptLatestUpdate`. You can pass `currentVersion`/`currentBuildNumber` manually.
- Whenever possible, publish releases with a correct SHA-256 checksum.

## Additional information

This package implements the client side of an update-server API and also
supports simple "latest APK info" endpoints. Verify behavior with your own
server and installer formats before production use.

---

## Русская версия

Flutter-плагин/клиент для OTA-обновлений из собственного сервера обновлений.
Проверяет наличие новой версии, скачивает артефакт с проверкой SHA-256 и
запускает установку на **Android**, **Windows** и **Linux**.

### Возможности

- Проверка обновления через `GET /api/v1/check` (параметры: `key` или `package`, `platform`, `channel`, `arch`, текущие `version`/`build`).
- **Простой latest-режим** для бэкендов с одним endpoint информации о последней версии (например, `GET /app/apk/latest/info`) и прямой ссылкой на файл.
- Разбор метаданных: версия, build number, URL скачивания, размер, SHA-256, release notes, флаг обязательности.
- Скачивание с callback прогресса и проверкой SHA-256.
- Готовый UI-сценарий: диалог обновления → диалог прогресса → установка.
- Установка по платформам:
  - **Android**: запуск системного установщика APK (`FileProvider` + `ACTION_VIEW`, запрос `REQUEST_INSTALL_PACKAGES`).
  - **Windows**: открытие скачанного установщика (`.exe`/`.msi` и т.п.) через обработчик по умолчанию.
  - **Linux**: установка executable-бита и открытие через `xdg-open` (удобно для AppImage; другие форматы зависят от настроек ОС).

### Установка

```yaml
dependencies:
  update_from_server: ^0.2.5
```

Или из Git:

```yaml
dependencies:
  update_from_server:
    git:
      url: https://github.com/zigbug/update_from_server.git
      ref: main # or a tag/commit
```

### Использование: режим `/api/v1/check`

```dart
import 'package:flutter/material.dart';
import 'package:update_from_server/update_from_server.dart';

final ota = OtaClient(
  baseUrl: 'https://updates.example.com:8450',
  appKey: 'my_app_key', // или: packageName: 'com.example.app'
);

Future<void> checkUpdates(BuildContext context) async {
  await checkAndPromptUpdate(
    context,
    client: ota,
    channel: 'stable',
    // platform/arch/version/build определяются автоматически, при необходимости можно передать вручную.
  );
}
```

#### Ручной сценарий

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
      // обновить UI
    },
  );
  await UpdateInstaller.install(path);
}
```

### Использование: простой latest-режим

Для бэкендов, которые отдают публичный endpoint с информацией о последней версии (без JWT):

- `GET /app/apk/latest/info` → JSON
- `GET /app/apk/latest` → файл (например, APK)

Пример ответа:

```json
{
  "id": "...",
  "version": "1.2.0",
  "versionCode": 12,
  "releaseNotes": "...",
  "fileName": "app-1.2.0.apk",
  "fileSize": 45219840,
  "sha256": "...",
  "downloadUrl": "/app/apk/latest",
  "createdAt": "2026-12-18T12:00:00.000Z"
}
```

Высокоуровневый сценарий (рекомендуется):

```dart
import 'package:flutter/material.dart';
import 'package:update_from_server/update_from_server.dart';

final ota = OtaClient(
  baseUrl: 'https://api.example.com', // appKey/packageName не нужны
);

Future<void> checkUpdates(BuildContext context) async {
  await checkAndPromptLatestUpdate(
    context,
    client: ota,
    infoPath: '/app/apk/latest/info', // значение по умолчанию
    // currentBuildNumber берётся из package_info_plus автоматически.
  );
}
```

Ручной сценарий:

```dart
final ota = OtaClient(baseUrl: 'https://api.example.com');

final info = await ota.checkLatest(
  infoPath: '/app/apk/latest/info',
  currentBuildNumber: 10, // из package_info/build number
);

if (info != null) {
  // info.downloadUrl приводится к абсолютному URL
  // info.buildNumber == versionCode с бэкенда
  final path = await UpdateDownloader().download(info);
  await UpdateInstaller.install(path);
}
```

Примечания для simple latest режима:
- `downloadUrl` может быть относительным (например, `/app/apk/latest`) — он будет разрешён относительно `baseUrl`.
- `versionCode` с бэкенда маппится в `UpdateInfo.buildNumber`.
- Обновление доступно, когда `remote.versionCode > currentBuildNumber`.
- SHA-256 и размер из info используются `UpdateDownloader` для проверки.

### Свой UI

```dart
final info = await ota.checkLatest(
  infoPath: '/app/apk/latest/info',
  currentBuildNumber: 10,
);
if (info != null && context.mounted) {
  final accepted = await showUpdatePrompt(context, info);
  if (accepted == true && context.mounted) {
    await downloadAndInstallUpdate(context, info);
  }
}
```

### Примечания

- **Android**: если установку из неизвестных источников для приложения не разрешили, может открыться экран системных настроек; после выдачи разрешения установку можно повторить.
- **Windows/Linux**: «установка» означает запуск скачанного артефакта/инсталлятора; поведение зависит от типа файла и настроек ОС.
- Текущие version/build по умолчанию читаются через `package_info_plus` в `checkAndPromptUpdate` / `checkAndPromptLatestUpdate`. Можно передать `currentVersion`/`currentBuildNumber` вручную.
- По возможности публикуйте релизы с корректным SHA-256.

### Дополнительно

Пакет реализует клиентскую часть API сервера обновлений и поддерживает простые
endpoint'ы вида "latest APK info". Перед production-использованием проверьте
поведение на вашем сервере и ваших форматах установщиков.
