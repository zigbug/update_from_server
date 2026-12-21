# update_from_server

Flutter-плагин/клиент для OTA-обновлений из собственного сервера обновлений.
Проверяет наличие новой версии, скачивает артефакт с проверкой SHA-256 и
запускает установку на **Android**, **Windows** и **Linux**.

Flutter plugin/client for OTA updates from a self-hosted update server.
It checks for a new version, downloads the artifact with SHA-256 verification,
and launches platform installation on **Android**, **Windows**, and **Linux**.

## Возможности / Features

- Проверка обновления через `GET /api/v1/check` (параметры: `key` или `package`, `platform`, `channel`, `arch`, текущие `version`/`build`).
- **Простой latest-режим** для бэкендов с одним endpoint информации о последней версии (например, `GET /app/apk/latest/info`) и прямой ссылкой на файл.
- Разбор метаданных: версия, build number, URL скачивания, размер, SHA-256, release notes, флаг обязательности.
- Скачивание с callback прогресса и проверкой SHA-256.
- Готовый UI-сценарий: диалог обновления -> диалог прогресса -> установка.
- Установка по платформам:
  - **Android**: запуск системного установщика APK (`FileProvider` + `ACTION_VIEW`, запрос `REQUEST_INSTALL_PACKAGES`).
  - **Windows**: открытие скачанного установщика (`.exe`/`.msi` и т.п.) через обработчик по умолчанию.
  - **Linux**: установка executable-бита и открытие через `xdg-open` (удобно для AppImage; другие форматы зависят от настроек ОС).

## Установка / Getting started

```yaml
dependencies:
  update_from_server:
    git:
      url: https://github.com/zigbug/update_from_server.git
      ref: main # or a tag/commit
```

## Использование: режим `/api/v1/check`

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

### Ручной сценарий / Manual flow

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

## Использование: простой latest-режим

Для бэкендов, которые отдают публичный endpoint с информацией о последней версии
(без JWT):

- `GET /app/apk/latest/info` -> JSON
- `GET /app/apk/latest` -> файл (например, APK)

Пример ответа / Example response:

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

Высокоуровневый сценарий (рекомендуется) / High-level (recommended):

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

Ручной сценарий / Manual flow:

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

Примечания для simple latest режима / Notes for simple latest mode:
- `downloadUrl` может быть относительным (например, `/app/apk/latest`) — он будет разрешён относительно `baseUrl`.
- `versionCode` с бэкенда маппится в `UpdateInfo.buildNumber`.
- Обновление доступно, когда `remote.versionCode > currentBuildNumber`.
- SHA-256 и размер из info используются `UpdateDownloader` для проверки.

## Свой UI / Custom UI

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

## Примечания / Notes

- **Android**: если установку из неизвестных источников для приложения не разрешили, может открыться экран системных настроек; после выдачи разрешения установку можно повторить.
- **Windows/Linux**: «установка» означает запуск скачанного артефакта/инсталлятора; поведение зависит от типа файла и настроек ОС.
- Текущие version/build по умолчанию читаются через `package_info_plus` в `checkAndPromptUpdate` / `checkAndPromptLatestUpdate`. Можно передать `currentVersion`/`currentBuildNumber` вручную.
- По возможности публикуйте релизы с корректным SHA-256.

## Дополнительно / Additional information

Пакет реализует клиентскую часть API сервера обновлений и поддерживает простые
endpoint'ы вида "latest APK info". Перед production-использованием проверьте
поведение на вашем сервере и ваших форматах установщиков.

This package implements the client side of an update-server API and also
supports simple "latest APK info" endpoints. Verify behavior with your own
server and installer formats before production use.
