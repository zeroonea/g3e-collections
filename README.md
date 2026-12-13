# g3e collections

Free 3D effects for **Godot 4** (GL Compatibility friendly), gathered from many sources and **normalized** into one
library with one catalogue, plus **g3e-client**, an Android / desktop app to view and check every effect.

| Folder | What |
|---|---|
| `sources/<source>/` | the files as downloaded (zips) + `manifest.json` (where each came from, price, sha256) |
| `library/g3e/<source>/` | the normalized effects (`res://g3e/<source>/...`) + `catalog.json` (`g3e.catalog/1`) |
| `library/project.godot` | the packer project CI exports the resource packs from |
| `kinds.json` | effect KINDS (burst, projectile, beam, area, aura, ...) → the client STAGE that shows each, + the rules that classify effects |
| `client/` | g3e-client (Godot 4.7) |
| `ci/` | `build_packs.py` (packs + `index.json`), `engine/` (slim Android engine), `get_godot.sh` |

## Releases

* **`packs-latest`** (and `packs-<date>-<sha>`): `index.json` + `g3e-<source>-android.pck` / `-desktop.pck`. Built by
  `.github/workflows/packs.yml` whenever `library/` or `kinds.json` changes. g3e-client downloads them, caches them by
  sha256 and mounts them with `ProjectSettings.load_resource_pack`, so a new effect needs no new app.
* **`client-v<n>`** (Latest) and **`client-latest`**: the g3e-client APKs, built by `.github/workflows/client.yml`
  whenever `client/` changes.
  * `g3e-client.apk` is arm64, for phones. `g3e-client-x86_64.apk` is for emulators.
  * Install on Android (allow unknown sources). Every build is signed with the same key, so updates install over the
    old app.
  * Each APK carries g3e's **slim engine** (`ci/engine/`): Godot compiled from the build profile
    `g3e_android.gdbuild`, without Vulkan, XR, navigation, 2D physics, video / audio codecs, unused image formats and
    network modules, `optimize=size`, one CPU type per APK.
  * The engine is kept as the release `engine-<version>-<hash>-<arch>` and is compiled again only when `ci/engine/`
    changes.

## What normalize does to a source

* Re-roots every pack under `res://g3e/<source>/<pack>/` and rewrites every `res://` path.
* Deduplicates files shared between packs into `_common/`.
* Removes every global `class_name`: `extends Name` becomes `extends "res://..."`, and other uses become
  `const Name = preload(...)`. Packs mounted at runtime never register global classes, and a game's own class list
  stays its own.
* Bakes `cast_shadow = 0` into every effect.
* Applies a few listed vendor fixes.
* Builds the catalogue. Per effect it records the driver api, duration, layers and lights, plus a `verify` block:
  draw calls and triangles per copy, and the GL Compatibility status `ok` / `degraded` / `broken` from a measured
  stress test.

Effects are driven through one driver (`client/runtime/g3e_driver.gd`): `prepare`, `play(loop)`, `stop`,
`set_params`, `set_lights`, `local_aabb`. A vendor's own `play()` is never called.

## Sources and licences

| Source | Licence | From |
|---|---|---|
| `binbun3d`: 34 itch.io packs by **Binbun** (free tiers + free demos of paid packs) | CC0 (each pack's page / `license.txt`) | https://binbun3d.itch.io, support: https://bun3d.com |

Each effect keeps its source's licence. Credit the original authors where you can.
