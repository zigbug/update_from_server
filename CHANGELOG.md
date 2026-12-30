## 0.2.5

- Removed project-specific update server references from package metadata, Android plugin namespace, and documentation.
- Rewrote README with English as the primary language and a full Russian section below.
- Added `^0.2.5` pub.dev installation instructions.

## 0.2.4

- Rewrote README (Russian + English) and removed project-specific addresses from examples.

## 0.2.3

- Fixed garbled Cyrillic strings in permission/update dialogs and byte-size units.
- Applied `dart format`.

## 0.2.2

- Fixed Android update flow when "Install unknown apps" permission is missing: the downloaded APK path is kept.
- Permission dialog now offers **Установить** (retry install of the already downloaded APK) and **Открыть настройки**.
- After returning from settings, the user can install the already downloaded APK without re-downloading or re-verifying SHA-256.
- Added small install-status/error feedback in the permission dialog.

## 0.2.1

- Version bump for release (simple latest Konfograf mode).

## 0.2.0

- Added "simple latest" mode for backends exposing a single latest-info endpoint (e.g. Konfograf `/app/apk/latest/info`).
- `OtaClient.fetchLatestInfo()` fetches and maps latest-info JSON.
- `OtaClient.checkLatest()` compares `versionCode` (remote) vs current build number on the client.
- `UpdateInfo.fromLatestJson()` maps simple latest payloads and resolves relative `downloadUrl` against `baseUrl`.
- Added high-level `checkAndPromptLatestUpdate()` and reusable `promptAndInstallUpdate()` / `showUpdatePrompt()` / `downloadAndInstallUpdate()`.
- `UpdateDownloader` prefers `fileName` from info and sanitizes file names.
- `OtaClient` no longer requires `appKey`/`packageName` for simple-latest mode (`check()` still validates them).
- Backward compatible with existing `/api/v1/check` flow.

## 0.1.0

- Initial release.
