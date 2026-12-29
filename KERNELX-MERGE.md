# KernelX = lara-f2 + WorkTweaks features (one app)

This fork builds **one** unsigned IPA (`build/KernelX.ipa`) that contains:

- **KernelX v1.0.31** as the app (`lara/`), bundle id `com.kernelx.app`, display name `KernelX`.
  KernelX owns the kernel exploit, VFS and sandbox escape, and the main UI.
- **WorkTweaks** (public AGPL-3.0 history of `adnan120hz/WorkTweaks`, commit `4f3e0ab`) as the
  embedded framework **`TweaksKit`** (`Tweaks/`). WorkTweaks is no longer shown as a
  second app: its separate shell (Welcome gate, Sandbox tab, 5-tab `RootView`, subscription
  deep link screen) is not presented anywhere. Only its individual feature pages are used.

## Where the WorkTweaks features live

The WorkTweaks pages are in KernelX's **Tweaks** tab under **Look & Feel**, **App Data & Cleanup** and **Backup & Transfer**. The legacy lara tweak pages moved to the **Other Tweaks** tab, and the **Feature Flags** page is listed with the KernelX pages in the Tweaks tab:

- **Look & Feel**: iOS 18 Icon Pack, Status Bar, SpringBoard Appearance, SpringBoard Tweaks,
  Screen Resolution, PosterBoard, Lock Screen Footnote.
- **App Data & Cleanup**: App Data, Cache Data Cleaner, Splash Ad Cache Lock,
  Voice Memos & AI Cache, Daemons, Save Vault.
- **Backup & Transfer**: Full Backup, MobileGestalt Snapshots, MobileGestalt Extra Keys,
  Airlift, Pairing File, Wi-Fi File Sharing, Battery & Thermal, Crash Diagnostics.

`Tweaks/TweaksEntry.swift` exposes each page as a public `KX…Screen` wrapper
(`KXStatusBarScreen`, `KXIconPackScreen`, …) that injects `WTLangStore.shared`.

## How WorkTweaks runs on KernelX's engine

WorkTweaks' own privilege layer (`worse_query` App Group escape, hotd0g XPC grant ladder)
needs entitlements a LiveContainer install cannot provide. KernelX's **Initialize System**
(`vfs_init` + `sbx_escape`) already gives this process a kernel read/write channel and a
process-wide sandbox escape. WorkTweaks' access helpers now detect that and use plain file
access directly:

- `Tweaks/SandboxBridge.swift`: `kxHostIsEscaped()` probes `/private/var/mobile/Library`
  and the app-container root. When true, `consumeExtension()` / `consumeGestaltExtension()`
  return the sentinel `kxDirectAccessHandle` (no `worse_query` call), and `releaseExtension()`
  is a no-op for it.
- `Tweaks/WTHotd0g.swift`: `grant`, `grantViaPhotos`, `grantViaFid`, `status` and `read`
  fast-path to direct file access when the host escape is active.
- `Tweaks/ContainerSupport.swift`: `wtHotd0gScanContainers` enumerates containers with
  `FileManager` instead of the hotd0g inode sweep when the escape is active.

If KernelX's sandbox escape is not active, the old `worse_query` / hotd0g paths still run
unchanged, so standalone WorkTweaks behaviour is preserved.

WorkTweaks' subscription/redeem service is not part of KernelX. `SubscriptionStore.tier`
always reports `.pro` (`Tweaks/WSSubscription.swift`) and the app seeds
`wt.subscriptionTier = pro` at launch, so the pages that used to check Pro (Custom
Resolution, Daemons, Deploy quotas, Thermal actions) run unlocked.

## What changed

| Path | Change |
|---|---|
| `Tweaks/` | WorkTweaks source (Swift + ObjC + C headers + bridging header + two `.xcframework` static libs). No resources here. `@main` removed from `TweaksApp.swift`; `RedeemSecret.swift` is an empty-secret stub. `TweaksEntry.swift` has the public `KX…Screen` wrappers and the legacy `WorkTweaksRootView`. Access helpers fast-path to KernelX's sandbox escape as described above. |
| `lara/other/TweaksResources/` | WorkTweaks resources in the host app's main bundle (asset catalog, `package-catalog.json`, `tap.wav`, `swipe.wav`, `AppIcon-*.png`). |
| `lara/views/tweaks/TweaksView.swift` | Imports `TweaksKit`; adds the Look & Feel, App Data & Cleanup and Backup & Transfer sections. |
| `lara/views/app/ContentView.swift` | Removed the sliders toolbar button and the full-screen WorkTweaks host cover. |
| `lara/views/app/TweaksHostView.swift` | Deleted. |
| `lara/lara.swift` | Registers the WorkTweaks defaults (`atomic_write`, `wt.soundEffectsEnabled`, `wt.language`). |
| `lara/Info.plist` | WorkTweaks pairing keys (`NSBonjourServices`, `NSLocalNetworkUsageDescription`) and URL schemes (`worktweaks`, Google Drive OAuth redirect). |
| `lara.xcodeproj/project.pbxproj` | `TweaksKit` framework target (iOS 17.0, own bridging header), linked + embedded into `lara`; `Tweaks/` is a file-system-synchronized group. Whole app builds for `arm64` so the arm64-only Rust FFI archives link. |
| `.github/workflows/build.yml` | Downloads the 65 MB `libairlift_ffi.a` device slice (pinned to `adnan120hz/aircard-ios@40640c4d`) into `Tweaks/AirliftFFI.xcframework/ios-arm64/` before building. |

## Usage

1. Launch KernelX → **Run Exploit** → **Initialize System**
   (VFS + sandbox escape).
2. Open the **Tweaks** tab (ant icon). KernelX's own pages come first (Look & Feel, Feature Flags, App Data & Cleanup, Backup & Transfer). The legacy lara tweaks are on the **Other Tweaks** tab (sliders icon). Every row pushes a normal page onto KernelX's navigation stack.
3. WorkTweaks' own MobileGestalt catalog mostly duplicates KernelX's **MobileGestalt** page,
   which already writes through KernelX's kernel channel; use that page for those toggles.
   Extra MobileGestalt keys / snapshots are under **Backup & Transfer**.

## Not merged

- **FilzaJailed27**: the tweak (`Tweak.xm`, `terminus/`, `kexploit/`, …) is GPL-3.0, but its
  releases are a tweak injected into **Filza 5.0.1** (`com.34306.filza5`), a closed-source
  paid app by TIGI Software. Filza's binary is not redistributed here. KernelX already has a
  root file manager (its folder tab after `Initialize System`).

## Build

Push to `main` → GitHub Actions `build` job (macos-26) → `scripts/build_ipa.sh` →
unsigned `build/KernelX.ipa` artifact (`release-ipa` on branch pushes, `kernelx-ipa` on pull requests) → install in LiveContainer.
