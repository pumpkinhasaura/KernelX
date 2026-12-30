<div align="center">
  <img src="KernelX.png" alt="KernelX" width="180">
  <h1>KernelX</h1>
  <p><b>Unsigned iOS customization toolbox with kernel read/write and tweak pages.</b><br>
  iOS 27.0 - 27.2.1</p>
  <p><b>Builds</b> —
  <a href="https://github.com/pumpkinhasaura/KernelX/actions">GitHub Actions</a> ·
  <a href="https://github.com/pumpkinhasaura/KernelX/releases">Releases</a> ·
  <a href="https://github.com/pumpkinhasaura/KernelX/issues">Issues</a>
  </p>
  <a href="#what-is-kernelx">What is KernelX</a> •
  <a href="#features">Features</a> •
  <a href="#supported-ios">Supported iOS</a> •
  <a href="#build">Build</a> •
  <a href="#localization">Localization</a> •
  <a href="#credits--licenses">Credits</a>
</div>

> [!WARNING]
> **Use KernelX at your own risk.** KernelX reads and writes kernel memory and edits
> system files. It can crash, bootloop, or corrupt your iPhone, and you may need a full
> restore. **Back up your data first.** Use it only on devices you own. The authors give
> no warranty and are not responsible for damage, data loss, or account restrictions.
> Read the [risks you accept](#risks-you-accept) before you install or run anything.

> **AI-generated security research.** This repository and its docs were written by autonomous
> AI agents for authorized research on hardware the project owner owns and Apple's publicly
> shipped firmware, for coordinated disclosure. KernelX is a **data-only** kernel R/W tool:
> no read-only-zone writes, no kernel code execution, no persistence. Read the
> [disclaimer](#disclaimer--authorized-research) before building or running anything.

---

## What is KernelX

**KernelX** is an unsigned iPhone customization toolbox (`com.kernelx.app`, built as
`build/KernelX.ipa`). It combines:

* the **lara-f2** kernel stack (fork of [rooootdev/lara](https://github.com/rooootdev/lara)),
  exposed through `lara/kexploit/libkrw.m` and `lara/kexploit/krw_bridge.m`;
* the real **Terminus** runtime from lara-f2 v2.0.4-terminus (`lara/kexploit/terminus_runtime/`,
  `terminus_backend.m`, the Cyanide beta-5 Terminus core adapted to signed profiles,
  18 sealed templates in `lara/kexploit/terminus_templates/` plus the benign KASLR templates
  `lara/kexploit/kaslr_benign*.hwx`);
* the **Tweaks** feature pages (`Tweaks/`, embedded as `TweaksKit`);
* a **Feature Flags** browser and editor, a theme system, and the legacy lara tweaks on a
  separate tab.

### Kernel backends

1. **Terminus engine (default)** — the latest lara-f2 v2.0.4-terminus engine. The signed
   profile selects the Terminus core: socket carrier on MTE hardware (safe, CPU-mediated
   accesses that preserve MTE tags), live RemoteCall layout resolver and profile-derived
   RemoteCall offsets, acknowledged dual-cache bulk RMW session, sealed template validation
   and KASLR benign leak templates. 39-bit classic targets keep the proven F2 sel0/23-op
   path, and MTE profile/socket failures fail closed. Other targets use the F2 path.
   Signed offsets profiles come from
   [Ping-2o/ios-offsets-db](https://github.com/Ping-2o/ios-offsets-db), and **every profile is
   bundled in the app** (`lara/other/BundledProfiles.bin`, 10.4 MB):
   * the pack holds all **1557 signed profiles / 87 devices** from the public mirror
     (`https://lara-f2-profiles.pages.dev/v1/index.json`). At startup the app extracts only the
     profile for the current device, verifies the Ed25519 signature and caches the envelope
     under `Library/Caches/offsets_profiles/<machine>-<build>.signed.v4.json`. **No network is
     needed**;
   * the signed profile selects all 68 lara `off_*` offsets, carrier fields, ANE template
     slots/deltas, slide-pin candidates, leak triggers and pointer-layout metadata;
   * the bundled snapshot covers **87 devices / 1557 builds** across iOS 27.0–27.3.1;
   * the network is used only for a build the pack does not cover, or when you tap
     **Refresh profile** in Settings.
2. **Legacy F2 engine (old)** — Settings → Exploit → Engine → **Legacy F2 (Old)** forces the
   older lara F2 ANE + socket path instead of the Terminus runtime. It applies on the next
   exploit run.

The signed profile supplies all offsets and exploit metadata. The KernelX file, VFS, APFS and sandbox
features still use the lara offsets. Without a signed profile, Terminus can start in
"primitives only" mode (`our_proc`/`our_task` stay 0) and those features do not work yet.

* **Wide-VA / MTE support** — the signed profile `va_layout` describes 39-bit classic and
  42-bit wide kernel VAs. Pointer checks canonicalize the top nibble, while access pointers
  preserve the wide-VA low-nibble MTE tag (bits 59:56).
* **Data-only post-exploit** — with arbitrary 64-bit kernel R/W the app provides **VFS
  overwrite**, **SBX escape**, **Initialize System** (Hybrid, VFS-only and SBX-only modes),
  **RemoteCall** on SpringBoard over the synthetic worker/socket carrier, the 27.0 namecache
  **File Manager**, **APFS** chown/mode, **App Decrypt** via `vm_map_copy` rewrite,
  **OTA/ScreenTime** through `disabled.plist` + VFS, and the customization tweaks.
* **Lifecycle / respring** — respring tears down the carrier and RemoteCall synchronously;
  backgrounding keeps the session and resumes on foreground.

Deep dives:

| Document | Contents |
|---|---|
| [docs/EXPLOITATION.md](docs/EXPLOITATION.md) | ANE plane-ID bug, F2-A/F2-B, kwrite/kread, KASLR slide pin, libkrw, device proofs |
| [docs/POST_EXPLOIT_SBX_VFS.md](docs/POST_EXPLOIT_SBX_VFS.md) | SBX escape, VFS overwrite, namecache, APFS, App Decrypt, OTA/ScreenTime, guarded paths |
| [docs/LIBKRW_API.md](docs/LIBKRW_API.md) | libkrw API reference, context fields, retry/failure codes, limits |
| [docs/REMOTECALL.md](docs/REMOTECALL.md) | RemoteCall synthetic worker, TRO swap/JOP-disable, vm_map tagged object + auto-fault |
| [docs/LIFECYCLE_FIX.md](docs/LIFECYCLE_FIX.md) | Background/respring teardown, foreground re-init, one-shot overlay, signal cleanup |
| [docs/AUTO_OFFSETS.md](docs/AUTO_OFFSETS.md) | Signed profile flow, profile schema, fail-closed behavior |
| [docs/REMOTE_PROFILES.md](docs/REMOTE_PROFILES.md) | Worker endpoints, Ed25519 envelope format, ETag cache, stats, CLI test flags |
| [docs/BUILD.md](docs/BUILD.md) | Build/sign/install, packaging, CLI modes, device safety checklist |
| [KERNELX-MERGE.md](KERNELX-MERGE.md) | How WorkTweaks is merged into KernelX |

---

## Features

### Exploit & initialization

* **Run Exploit** — tries Terminus first (kernelcache layout, KASLR, ANE carrier), then
  falls back to the signed-profile libkrw path (slide pin, calibration, ANE hash walk,
  socket carrier, self-test).
* **Initialize System** (Hybrid, default) — VFS init followed by sandbox escape.
  Separate **VFS** (`Initialize VFS`) and **SBX** (`Escape Sandbox`) modes are available in
  Settings → Exploit.
* **RemoteCall** — Initialize RemoteCall on SpringBoard. In the profile path, the
  compiler-clone transport is selected from the signed profile `ane_hwx_cpu_subtype`.
* **Guard rails** — no read-only memory writes, no kernel code execution, no launchd
  persistence. ASLR/crashproc paths return errors or log only.

### App sections

* **Main tab (wrench icon)** — exploit status, Run Exploit, Initialize System, progress and log.
* **Tweaks tab (ant icon)** — kernel-exploit tweaks. **Look & Feel** (Icons, Status Bar,
  SpringBoard Appearance, SpringBoard Tweaks, Screen Resolution, PosterBoard, Lock Screen
  Footnote), **Feature Flags** (flag browser and editor, plus **Presets** for one-tap
  overrides such as *iOS 18 UI — Solarium Off (Verified Combo)*, *Liquid Glass — Full Off*,
  and *iOS 18 Legacy Extras*; each preset writes its flags in one pass through the active
  kernel read/write and has Apply and Revert), **TweakCore** (rootless `.deb` package manager with
  tweak injection; runs its own Terminus exploit and watcher session, ported from Hvrizxn),
  **App Data & Cleanup**, **Backup & Transfer** (MobileGestalt
  Snapshots, MobileGestalt Extra Keys, Battery & Thermal, Crash Diagnostics), then SpringBoard (RemoteCall Customizer,
  Glass Control from Glasser, SpringBoard Customizer, Fluidity, Cylinder v1.1.0 recorded animations), Passcode Theme, Apps (Card
  Overwrite, App Decrypt, 3 App Bypass, Unblacklist, JIT Enabler), User Interface (dirtyZero,
  Show Hidden Icons, MobileGestalt, Font Overwrite, SystemColor Patcher), System (VarClean,
  Custom Overwrite, OTA Updates, Screen Time), Cyanide Ports (including Hide Dock Background,
  Hide Page Dots and Preference Switches from Cyanide beta-5, plus Carrier Alias from Cyanide beta-7), DarkBoard (experimental,
  disabled) and Extra Tools.
* **Tools tab (sliders icon)** — tools that need no kernel exploit: **Partial Restore**
  (Daemons; and Status Bar, OTA Updates, Disable Thermal, Enable Thermal and Disable
  Dynamic Island when **Use Partial Restore** is on in Settings), **Setup** (Pairing File,
  Wi-Fi File Sharing) and **Airlift**.
* **Settings** — Language, Theme, Exploit mode, Restart Shortcut, Partial Restore,
  Licenses, Credits.

### Localization

* English remains the default and source language; all UI strings fall back to English.
* **Simplified Chinese (`zh-Hans`)** and **Traditional Chinese (`zh-Hant`)** localizations
  are standard `Localizable.strings` resources.
* **Settings → Language** picker: Follow System (default), English, 简体中文, 繁體中文.

---

## Supported iOS

| | |
|---|---|
| **Supported iOS** | **27.0 – 27.2.1** (27.0 beta 1 `24A5355q`, `24A435`/`24A437`, 27.0.1 `24A446`, 27.2 `24B119`, 27.2.1 `24B156`, plus other 27.x builds covered by the DB) |
| **Primitive** | Data-only arbitrary 64-bit kernel read/write (writable kernel memory only) |
| **Terminus support** | Device/build pairs checked by Terminus at runtime from the exact kernelcache and live ANE hardware; see the Terminus README for the tested list |
| **Profiles** | **Bundled in the app**: 1557 Ed25519-signed profiles (87 devices, iOS 27.0–27.3.1), extracted locally at startup — no network needed. Optional refresh from https://lara-f2-profiles.pages.dev/v1 |
| **Slide leak (fallback)** | LZFSE `bvxn` trigger on 27.0–27.2.1; decmpfs ResourceFork where available. 27.3+ has neither and needs a seeded slide |

In the fallback path the exploit checks the signed profile for the exact `hw.machine` +
`kern.osversion`; unknown or incomplete builds fail closed. The app ships every profile from
the public mirror, so supported devices work offline. A new iOS build needs a new profile in
the pack (rebuild it with `scripts/bundle_profiles.py`) or a refresh from the mirror.

---

## Repository layout

```
lara/
  kexploit/
    terminus_runtime/           Terminus runtime (read relay, ANE write carriers, bulk session, transport)
    terminus_templates/         18 sealed .hwx templates
    terminus_backend.h/.m       Backend adapter over the Terminus runtime
    libkrw.h/.m                 libkrw backend: Terminus engine (default) + legacy F2 path (Settings switch)
    krw_bridge.h/.m             ds_* wrappers over libkrw
    offsets_profile.h/.m        signed profile verification, cache, validation, pointer layout
    offsets.m                   offsets apply, PAC/VA setup, profile init
    pe/sbx.m, pe/vfs.m, pe/vnode.m, pe/apfs.m   post-exploit SBX/VFS/namecache/APFS
    decrypt.h/.m, TaskRop/      App Decrypt, RemoteCall helpers
    ota.m, screentime.m         disabled.plist via VFS
  classes/
    laramgr.swift               UI manager: exploit run, VFS/SBX/RemoteCall, lifecycle
    AppTheme.swift              theme system
    RemoteProfileUpdater.swift  Worker fetch, Ed25519 verify, ETag cache
    Localization.swift          L()/LF() helpers, language options, status localization
  views/
    tweaks/TweaksView.swift     KernelX tweak pages
    tweaks/OtherTweaksView.swift legacy tweak pages
    tweaks/featureflags/        Feature Flags models, storage and view
    app/, settings/             main UI, settings, theme, credits, licenses
Tweaks/                     WorkTweaks source, built as TweaksKit
lara/tweakcore/             TweakCore package manager and its Terminus stack (Hvrizxn port)
TweakCoreShims/             TweakCore path/compat/hook shims, built as dylibs by build_ipa.sh
docs/                           EXPLOITATION, POST_EXPLOIT_SBX_VFS, LIBKRW_API, ...
scripts/, lara.xcodeproj        build files (product lara.app, display name KernelX)
```

---

## Build

Builds run on GitHub Actions (`xcode-27`, Xcode 27.1). A push to `main` (or a manual run of
the `build` workflow) builds the app and publishes a stable GitHub release tagged
`v<version>` with the **`KernelX.ipa`** asset. Pull requests build only. See
[docs/BUILD.md](docs/BUILD.md) for local build, signing and install steps.

---

## Credits & licenses

* **KernelX** — unified app (`lara/` shell + bundled `TweaksKit`).
* **Ping-2o** — lara-f2 fork maintainer: signed remote offsets, profile verification,
  wide-VA/MTE pointer handling.
* **rooootdev** — original lara developer.
* **0xjohnny and Revealer-team/Terminus** — Terminus kernel R/W runtime
  (`lara/kexploit/terminus_runtime/`, GPL-3.0).
* **adnan120hz/WorkTweaks** and other open-source tweak authors — Tweaks feature pages (`Tweaks/`, `TweaksKit`).
* **RomashkaTea** — Feature Flags port from `ios-flagflipper`; Fluidity animation speed.
* **Chromitsune** — Feature Flag presets and batch preset writer from the `ios-flagflipper` fork.
* **nyushagn12 / Hvrizxn** — TweakCore rootless `.deb` package manager, watcher daemon, path shims and TweakCore Terminus stack (GPL-3.0).
* **Cyanide / cyanide-ios** (kolbicz, d1y) — ported tweak logic and UI (updated to Cyanide
  Terminus beta-7: Hide Dock Background, Hide Page Dots, Preference Switches, Carrier Alias, new Terminus core).
  Revealer-team/Terminus is already included as the Terminus runtime under `lara/kexploit/terminus_runtime/`.
* **huamidev / Facet** and **leminlimez / Nugget** — setting names for Parallax and AirDrop for
  Everyone, Status Bar archive encoding and other Facet approaches (GPL-3.0 / MIT).
* **Mr-P0tat00 / Glasser** — Glass Control per-element Liquid Glass recipes and global
  switches (AGPL-3.0).
* **vishalvinjapuri / ios-cylinder** — v1.1.0 recorded Core Animation Cylinder engine (MIT).
* **asac123 / lara-fonts-ios27** — default Chinese iOS 27 font repository.
* **Cylinder-Reborn / Cylinder** — Ryan Nair (ryannair05), Reed Weichler (rweichler) and
  bundled script contributors; embedded Lua 5.5.1 (Lua.org, PUC-Rio).
* **opa334** — ChOma, XPF, Dopamine; **Alfie CG** — libgrabkernel2; **Siguza** — libkrw;
  **wh1te4ever** — kernel-exploit helper and research.
* **0xjohnny, ecc521, forcequit, htrowii, weezerOSINT, Zword** — Terminus ANE exploit,
  KASLR and RemoteCall research.
* **CVE-2026-132412** — public decmpfs leak writeup
  (<https://willenborg.dev/blog/missed-a-spot/>).
* **ios-offsets-db** — [Ping-2o/ios-offsets-db](https://github.com/Ping-2o/ios-offsets-db)
  and the **https://lara-f2.pages.dev** Worker/Pages edge. KernelX bundles a snapshot of the
  signed profiles (all 1557 device/build pairs) for offline use.

**Licenses:** KernelX is distributed under the **GNU Affero General Public License v3.0**
(see [LICENSE](LICENSE)). The Terminus runtime is **GPL-3.0** with Dopamine/MIT
exceptions (`lara/kexploit/LICENSE_Terminus.txt`, `lara/kexploit/LICENSE_Terminus_GPL-3.0.txt`). WorkTweaks and the Feature Flags port are
**AGPL-3.0**. The Cyanide ports are **AGPL-3.0**, the Fluidity port is **GPL-3.0**, the TweakCore port is
**GPL-3.0** (`lara/licenses/LICENSE_Hvrizxn_GPL-3.0.txt`), and the
Cylinder port plus embedded Lua 5.5.1 are **MIT**. Third-party components retain their
licenses under `lara/licenses/`: ChOma (MIT), XPF (MIT), `libgrabkernel2` (MIT),
RootHideManagerApp (MIT). See [CREDITS.md](CREDITS.md) for the full list.

---

## Known issues & limitations

* **Engine speed.** The Terminus engine (default) is fast. The Legacy F2 engine
  (Settings → Exploit → Engine) works, but it is slower and can take a long time to finish.
  Both engines were tested in LiveContainer on iOS 27.x: Run Exploit, Initialize System and
  RemoteCall work. lara offsets still come from the signed profile; dynamic offset
  resolution from the kernelcache is still to do.
* **Background/foreground.** Backgrounding keeps the kernel exploit, carrier and RemoteCall
  worker; the same session resumes on foreground. If a session wedges, reboot before
  starting a new one.
* **Cylinder live animation.** The Cylinder screen now uses upstream ios-cylinder v1.1.0:
  effects are recorded from the bundled Lua scripts into Core Animation keyframes and installed
  into SpringBoard through RemoteCall (Apply / Stop in Tweaks → SpringBoard). No code is
  injected into SpringBoard. If an effect does not fit the current layout, pick another one.
* **Kernel-only file access.** Settings → File Access → Use kernel exploit for file access is
  ON by default: tweak file access uses the kernel exploit and its sandbox escape, and skips
  worse_query / hotd0g grant calls. Turn it off to allow the old routes as a fallback.
* **Partial restore.** Settings → Partial Restore → Write partial restore with kernel exploit
  is ON by default: Status Bar, Thermal, OTA, Dynamic Island and Daemon payloads are written
  directly through the kernel VFS layer, with no pairing file or VPN needed. Turn it off to
  use the old pairing file + VPN restore.
* **Slide pin / ANE carrier failures.** Native per-subtype F2 carrier templates exist for
  subtypes 5–7 and 9–11 with per-family fallback and clone diagnostics. Subtypes 1 and 3 use
  fallback attempts; hardware retest is required.
* **Missing profiles / unsupported builds.** Profiles are signed per exact machine + build.
  Unsupported combinations fail closed in the fallback path.
* **Tweaks/UI issues** (dirtyZero submenus, font/JIT panics) are separate from the core
  exploit and may still be broken.

---

## Disclaimer & authorized research

This is **AI-generated security research** for coordinated disclosure. It targets only the
project owner's devices and Apple's publicly shipped firmware. The code is a data-only kernel
read/write tool; it does not implement read-only-zone writes, kernel code execution, or
persistence, and the guarded paths return errors or log only.

Do not run this on any device you do not own or lack explicit authorization to test. The
software is provided **as is**, without warranty of any kind; kernel R/W tooling can panic,
reboot, or corrupt a device. Re-verify every offset and profile against your own exact binary
before use — profiles are signed per `machine` + `build` and must never be assumed portable.

### Risks you accept

* **Device damage.** Kernel R/W and system file edits can crash, bootloop, or corrupt your
  iPhone. You may need a full restore (DFU or recovery mode).
* **Data loss.** Back up your iPhone before you run anything. Some tweaks rebuild system
  databases and can reset app or widget data.
* **No warranty.** KernelX is free software, provided **as is**, without warranty of any
  kind. The authors and contributors are not liable for damage, data loss, account
  restrictions, or any other loss.
* **Slow old engine.** The Legacy F2 engine works, but it is slower and can take a long
  time to finish. Keep the app open while it runs.
* **Session safety.** Kernel changes live in memory only. If a session wedges, force-quit
  KernelX and reboot the device before you start again. Do not leave RemoteCall active
  when you close the app.
* **Bundled profiles.** Every signed profile is inside the app, so KernelX runs offline.
  Only a build the pack does not cover, or the optional **Refresh profile** button, contacts
  the mirror (`lara-f2-profiles.pages.dev`, fallback `lara-f2.pages.dev`). If the mirror is
  down, uncovered builds fail closed.
* **Apple terms and local law.** Use KernelX only on devices you own or have explicit
  permission to test. Do not use it to unlock stolen devices, bypass paid services, or
  break the law. Modifying iOS may void your warranty, break Apple services, or get your
  Apple Account restricted.
* **No support promise.** Apple can change iOS at any time. Builds outside iOS 27.0–27.2.1
  are not supported and can fail.

If you are an Apple security engineer or a researcher coordinating disclosure, the artifacts
in this repository (instruction offsets, model templates, and device receipts summarized in
the docs) are intended to make every claim checkable.
