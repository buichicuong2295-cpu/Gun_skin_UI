# CDN Content Downloader

Standalone Godot 4.6 library for fetching and patching project content from
a remote CDN. Zero dependencies on game code — only Godot built-ins.

## Modules

| File | Role |
|------|------|
| `cdn_manifest.gd` | Pure data: parse JSON manifests, compare versions, diff MD5 asset maps. |
| `cdn_storage.gd` | Local I/O under a configurable root (default `user://`). Reads/writes manifests, saves assets, removes outdated files, tracks APK version code. |
| `cdn_downloader.gd` | HTTP worker pool. Spawns N `HTTPRequest` children, retries each file up to `RETRY_MAX` (3), emits `file_downloaded` / `file_failed`. |
| `cdn_updater.gd` | Orchestrator state machine: CHECKING → DIFFING → DOWNLOADING → FINALIZING. Emits `progress_changed`, `update_finished`, `update_failed`. |

## Boot order

Safe to use before any game autoload runs. The library only references Godot
built-ins (`FileAccess`, `DirAccess`, `HTTPRequest`, `JSON`, `OS`, `Time`,
`ConfigFile`). All logging uses `print` / `push_error` / `push_warning`.

## Configuration

Set BEFORE the first `CdnUpdater.start()` call:

```gdscript
CdnStorage.root = "user://"   # default — where assets + manifests live
```

The CDN endpoint is sourced from the local `version.manifest` field
`remoteVersionUrl`. Ship a seed at `res://version.manifest` with the
production URL baked in; runtime updates write fresh manifests to
`{root}/version.manifest` for subsequent launches.

## Usage

```gdscript
var updater := CdnUpdater.new()
add_child(updater)
updater.progress_changed.connect(_on_progress)
updater.update_finished.connect(_on_done)
updater.update_failed.connect(_on_fail)
updater.start()
```

## Tests

GUT tests live under `tests/cdn/`. 26 tests covering parse + diff edge
cases, user:// I/O, HTTP retry, state machine.
