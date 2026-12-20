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
