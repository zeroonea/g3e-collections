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
| `ci/` | `build_packs.py` (packs + `index.json`), `engine/` (slim Android engine), `runner/mac-setup.sh`, `publish.sh` (rolling releases), `get_godot.sh` |

## Releases (rolling only: no versioned copies, no build artifacts)

* **`packs-latest`**: `index.json` + `g3e-<source>-android.pck` / `-desktop.pck`.
  * Rebuilt in place by `.github/workflows/packs.yml` whenever `library/` or `kinds.json` changes.
  * g3e-client downloads the packs (with a progress bar), caches them by sha256 and mounts them with
    `ProjectSettings.load_resource_pack`, so a new effect needs no new app.
* **`client-latest`** (marked Latest): `g3e-client.apk` (arm64, phones) and `g3e-client-x86_64.apk` (emulators).
  * Rebuilt in place by `.github/workflows/client.yml` whenever `client/` changes.
  * Install it on Android (allow unknown sources). Every build is signed with the same key, so updates install over
    the old app.
  * Each APK carries g3e's **slim engine** (`ci/engine/`, GOE's approach): Godot compiled from the build profile
    `g3e_android.gdbuild`, without Vulkan, XR, navigation, 2D physics, video / audio codecs, unused image formats and
    network modules, `optimize=size`, one CPU type per APK. That takes the APK from 52 MB to 17 MB.
* **Build agent:** the repo variable `G3E_RUNNER` picks the runner.
  * `g3e-macos` is the Mac mini (`ci/runner/mac-setup.sh`, runner `g3e-mac-1`). It keeps Godot in `~/godot-dl` and
    the slim engine in `~/g3e-ci/engine`, so the engine is compiled again only when `ci/engine/` changes.
  * Unset means GitHub's ubuntu-24.04, which caches the engine as the release `engine-<version>-<hash>-<arch>`.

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
| `fcidade`: Toon VFX for Godot (free version: 3 effects) by **Francisco Cidade** | CC0 | https://fcidade.itch.io/toon-vfx-godot |
| `squigglyfish`: Godot 4 Elemental Spells VFX + SFX free sampler (6 effects with sounds) by **SquigglyFish** | CC0 | https://squigglyfish.itch.io/godot-elemental-spells-vfx-sfx-sampler |
| `goe`: GOE's **Effekseer** effects (7: fire / frost / dark bolt + burst, sword slash; mobile cuts made with the effekseer-vfx skill, GOE T682). Built by the harness tool `godot-3d-effects/tools/goe_source.py` from `mygoe/godot/fx/efk` (no fetch / normalize); each scene is a wrapper (`_common/efk_fx.gd`, vendor driver play / stop / finished / tint) that makes its `EffekseerEmitter3D` at runtime: `library/addons/effekseer` imports the `.efkefc` files for the packs, `client/addons/effekseer` plays them (a client without it shows nothing for this source) | own work; textures from the effekseer-vfx skill (MIT); runtime EffekseerForGodot4 (MIT) | https://github.com/zeroonea/mygoe/tree/main/vfx |

Each effect keeps its source's licence. Credit the original authors where you can.
