//
//  CreditsView.swift
//  KernelX
//
//  Created by lunginspector on 5/9/26.
//

import SwiftUI

struct CreditsView: View {
    @ObservedObject private var theme = AppTheme.shared
    var body: some View {
        NavigationStack {
            List {
                LinkCreditCell(name: "Ping-2o", description: "KernelX maintainer", url: "https://github.com/Ping-2o") {
                    LinkCreditIcon(url: "https://github.com/Ping-2o.png")
                }
                LinkCreditCell(name: "Tweaks feature pages", description: "UI code base ported from WorkTweaks (adnan120hz) and bundled as TweaksKit (AGPL-3.0). The tweaks themselves come from the sources listed below.", url: "https://github.com/adnan120hz/WorkTweaks") {
                    LinkCreditIcon(url: "https://github.com/adnan120hz.png")
                }
                LinkCreditCell(name: "RomashkaTea (FlagFlipper)", description: "Feature Flags browser and editor (AGPL-3.0)", url: "https://github.com/RomashkaTea/ios-flagflipper") {
                    LinkCreditIcon(url: "https://github.com/RomashkaTea.png")
                }
                LinkCreditCell(name: "nyushagn12 (Hvrizxn)", description: "TweakCore package manager, watcher, .deb installer and path shims (GPL-3.0)", url: "https://github.com/nyushagn12/Hvrizxn") {
                    LinkCreditIcon(url: "https://github.com/nyushagn12.png")
                }
                LinkCreditCell(name: "roooot", description: "Main Developer", url: "https://github.com/rooootdev") {
                    LinkCreditIcon(url: "https://github.com/rooootdev.png")
                }
                LinkCreditCell(name: "wh1te4ever", description: "Made the kernel-exploit helper", url: "https://github.com/wh1te4ever") {
                    LinkCreditIcon(url: "https://github.com/wh1te4ever.png")
                }
                LinkCreditCell(name: "Duy Tran", description: "Various remotecall-related improvements and features", url: "https://github.com/khanhduytran0") {
                    LinkCreditIcon(url: "https://github.com/khanhduytran0.png")
                }
                LinkCreditCell(name: "AppInstalleriOS", description: "Helped me with offsets and lots of other stuff", url: "https://github.com/AppInstalleriOSGH") {
                    LinkCreditIcon(url: "https://github.com/AppInstalleriOSGH.png")
                }
                LinkCreditCell(name: "jailbreak.party", description: "dirtyZero Tweaks", url: "https://github.com/jailbreakdotparty") {
                    LinkCreditIcon(url: "https://github.com/jailbreakdotparty.png")
                }
                LinkCreditCell(name: "lunginspector", description: "Frontend rewrite", url: "https://github.com/lunginspector") {
                    LinkCreditIcon(url: "https://github.com/lunginspector.png")
                }
                LinkCreditCell(name: "Jurre", description: "EditorView, PocketPoster Helper, various improvements", url: "https://github.com/jurre111") {
                    LinkCreditIcon(url: "https://github.com/jurre111.png")
                }
                LinkCreditCell(name: "neon", description: "Respring Script, zipmgr, fixing Passcode Themes, and adding App Decryption", url: "https://github.com/neonmodder123") {
                    LinkCreditIcon(url: "https://github.com/neonmodder123.png")
                }
                LinkCreditCell(name: "Skadz", description: "Respring Method", url: "https://github.com/skadz108") {
                    LinkCreditIcon(url: "https://github.com/skadz108.png")
                }
                LinkCreditCell(name: "hxhlb", description: "Various bug fixes; iPad Dock (Cyanide port)", url: "https://github.com/hxhlb") {
                    LinkCreditIcon(url: "https://github.com/hxhlb.png")
                }
                LinkCreditCell(name: "leminlimez", description: "Various Cowabunga Tweaks", url: "https://github.com/leminlimez") {
                    LinkCreditIcon(url: "https://github.com/leminlimez.png")
                }
                LinkCreditCell(name: "kolbicz — Cyanide-terminus beta-7", description: "Cyanide tweak ports, Carrier Alias, Powercuff, CarPlay without Siri (AGPL-3.0)", url: "https://github.com/kolbicz/Cyanide-terminus") {
                    LinkCreditIcon(url: "https://github.com/kolbicz.png")
                }
                LinkCreditCell(name: "Mr-P0tat00 — Glasser", description: "Glass Control per-element Liquid Glass recipes and global switches (AGPL-3.0)", url: "https://github.com/Mr-P0tat00/Glasser") {
                    LinkCreditIcon(url: "https://github.com/Mr-P0tat00.png")
                }
                LinkCreditCell(name: "vishalvinjapuri — ios-cylinder v1.1.0", description: "Recorded Core Animation Cylinder effects engine and scripts (MIT)", url: "https://github.com/vishalvinjapuri/ios-cylinder") {
                    LinkCreditIcon(url: "https://github.com/vishalvinjapuri.png")
                }
                LinkCreditCell(name: "asac123 — lara-fonts-ios27", description: "Chinese iOS 27 font repository (LXGW WenKai, Smiley Sans, Noto Sans SC)", url: "https://github.com/asac123/lara-fonts-ios27") {
                    LinkCreditIcon(url: "https://github.com/asac123.png")
                }
                LinkCreditCell(name: "kolbicz", description: "Cyanide tweak ports (AGPL-3.0)", url: "https://github.com/kolbicz/Cyanide") {
                    LinkCreditIcon(url: "https://github.com/kolbicz.png")
                }
                LinkCreditCell(name: "d1y", description: "cyanide-ios adaptations (StatBar, NSBar, NiceBar, SnowBoard, LiveWP)", url: "https://github.com/d1y/cyanide-ios") {
                    LinkCreditIcon(url: "https://github.com/d1y.png")
                }
                LinkCreditCell(name: "opa334", description: "ChOma/XPF and upstream kernel research (Cyanide/Terminus credits)", url: "https://github.com/opa334") {
                    LinkCreditIcon(url: "https://github.com/opa334.png")
                }
                LinkCreditCell(name: "tomt000", description: "Dynamic Stage inspiration for Dynamic Stage Lite", url: "https://github.com/tomt000") {
                    LinkCreditIcon(url: "https://github.com/tomt000.png")
                }
                LinkCreditCell(name: "rpetrich", description: "Powercuff", url: "https://github.com/rpetrich/Powercuff") {
                    LinkCreditIcon(url: "https://github.com/rpetrich.png")
                }
                LinkCreditCell(name: "Julio Verne", description: "Gravity (Gravity Lite port)", url: "https://github.com/julioverne/Gravity") {
                    LinkCreditIcon(url: "https://github.com/julioverne.png")
                }
                LinkCreditCell(name: "RomashkaTea", description: "Fluidity animation speed tweak (GPL-3.0)", url: "https://github.com/RomashkaTea/Fluidity") {
                    LinkCreditIcon(url: "https://github.com/RomashkaTea.png")
                }
                LinkCreditCell(name: "Ryan Nair (ryannair05)", description: "Cylinder-Reborn maintainer (MIT)", url: "https://github.com/ryannair05/Cylinder-Reborn") {
                    LinkCreditIcon(url: "https://github.com/ryannair05.png")
                }
                LinkCreditCell(name: "Reed Weichler (rweichler)", description: "Original Cylinder author (MIT)", url: "https://github.com/rweichler") {
                    LinkCreditIcon(url: "https://github.com/rweichler.png")
                }
                LinkCreditCell(name: "Beta382", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/Beta382") {
                    LinkCreditIcon(url: "https://github.com/Beta382.png")
                }
                LinkCreditCell(name: "JGTweaks", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/JGTweaks") {
                    LinkCreditIcon(url: "https://github.com/JGTweaks.png")
                }
                LinkCreditCell(name: "KnifeOfPi", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/KnifeOfPi") {
                    LinkCreditIcon(url: "https://github.com/KnifeOfPi.png")
                }
                LinkCreditCell(name: "Qaanol", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/Qaanol") {
                    LinkCreditIcon(url: "https://github.com/Qaanol.png")
                }
                LinkCreditCell(name: "ViktorX11", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/ViktorX11") {
                    LinkCreditIcon(url: "https://github.com/ViktorX11.png")
                }
                LinkCreditCell(name: "cylgom", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/cylgom") {
                    LinkCreditIcon(url: "https://github.com/cylgom.png")
                }
                LinkCreditCell(name: "gertab", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/gertab") {
                    LinkCreditIcon(url: "https://github.com/gertab.png")
                }
                LinkCreditCell(name: "r_idn", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/r-idn") {
                    LinkCreditIcon(url: "https://github.com/r-idn.png")
                }
                LinkCreditCell(name: "supermamon", description: "Cylinder-Reborn Lua effects contributor", url: "https://github.com/supermamon") {
                    LinkCreditIcon(url: "https://github.com/supermamon.png")
                }
                LinkCreditCell(name: "Lua", description: "Lua 5.5.1 embedded runtime (MIT)", url: "https://www.lua.org") {
                    LinkCreditIcon(url: "https://github.com/lua.png")
                }
                LinkCreditCell(name: "0xjohnny", description: "Terminus ANE exploit (Fluidity lineage)", url: "https://github.com/0xjohnny") {
                    LinkCreditIcon(url: "https://github.com/0xjohnny.png")
                }
                LinkCreditCell(name: "ecc521", description: "Terminus freed-page KASLR slide resolver", url: "https://github.com/ecc521") {
                    LinkCreditIcon(url: "https://github.com/ecc521.png")
                }
                LinkCreditCell(name: "forcequit", description: "Terminus RemoteCall work", url: "https://github.com/forcequitOS") {
                    LinkCreditIcon(url: "https://github.com/forcequitOS.png")
                }
                LinkCreditCell(name: "htrowii", description: "Terminus ANE research", url: "https://github.com/htrowii") {
                    LinkCreditIcon(url: "https://github.com/htrowii.png")
                }
                LinkCreditCell(name: "weezerOSINT", description: "Terminus team effort and Zword tooling", url: "https://github.com/weezerOSINT") {
                    LinkCreditIcon(url: "https://github.com/weezerOSINT.png")
                }
                LinkCreditCell(name: "Zword", description: "Reverse-engineering tooling (Terminus credits)", url: "https://github.com/sai2fast/zword") {
                    LinkCreditIcon(url: "https://github.com/sai2fast.png")
                }
                LinkCreditCell(name: "kolbicz", description: "Cyanide-terminus Beta 5 preview — Terminus core integration, 42-bit MTE/socket/RemoteCall fixes (AGPL-3.0)", url: "https://github.com/kolbicz/Cyanide-terminus") {
                    LinkCreditIcon(url: "https://github.com/kolbicz.png")
                }
                LinkCreditCell(name: "Alfie CG", description: "libgrabkernel2 (Terminus/Cyanide credits)", url: "https://github.com/alfiecg24") {
                    LinkCreditIcon(url: "https://github.com/alfiecg24.png")
                }
                LinkCreditCell(name: "Siguza", description: "libkrw (Terminus credits)", url: "https://github.com/Siguza") {
                    LinkCreditIcon(url: "https://github.com/Siguza.png")
                }
                Section(header: HeaderLabel(text: "Tweaks pages – real sources (from the WorkTweaks README)", icon: "shippingbox")) {
                    LinkCreditCell(name: "ForceQuit OS (worse_query)", description: "Core sandbox escape and MobileGestalt access behind the tweak pages (GPL-3.0)", url: "https://github.com/forcequitOS/worse_query") {
                        LinkCreditIcon(url: "https://github.com/forcequitOS.png")
                    }
                    LinkCreditCell(name: "Simon Münch (lostfnm) — hotd0g", description: "Sandbox escape behind Status Bar customization, iOS 17 to 27.3 RC (GPL-3.0)", url: "https://github.com/adnan120hz/hotd0g") {
                        LinkCreditIcon(url: "https://github.com/adnan120hz.png")
                    }
                    LinkCreditCell(name: "huamidev — Facet", description: "Status Bar system: StatusBarOverrides archive encoding and grant flow (GPL-3.0)", url: "https://github.com/huami1314/Facet") {
                        LinkCreditIcon(url: "https://github.com/huami1314.png")
                    }
                    LinkCreditCell(name: "rooootdev — mond", description: "CacheExtra key knowledge the tweak catalog is built on (AGPL-3.0)", url: "https://github.com/rooootdev/mond") {
                        LinkCreditIcon(url: "https://github.com/rooootdev.png")
                    }
                    LinkCreditCell(name: "leminlimez — Nugget", description: "CacheData pattern method for iPadOS Mode; Pocket Poster wallpaper format; Cowabunga Lite WebClip icons (AGPL-3.0 / GPL-3.0)", url: "https://github.com/leminlimez/Nugget") {
                        LinkCreditIcon(url: "https://github.com/leminlimez.png")
                    }
                    LinkCreditCell(name: "adnan120hz — WorkSlop", description: "iOS 18 icon pack WebClip method and the original partial-restore engine (AGPL-3.0)", url: "https://github.com/adnan120hz/WorkSlop-Mobile-New") {
                        LinkCreditIcon(url: "https://github.com/adnan120hz.png")
                    }
                    LinkCreditCell(name: "GoldensHQ — Golden Nugget Engine", description: "Partial-restore engine behind Disable/Enable Thermal, Disable OTA and Disable Dynamic Island (AGPL-3.0)", url: "https://github.com/GoldensHQ/GoldenNugget-mobile") {
                        LinkCreditIcon(url: "https://github.com/GoldensHQ.png")
                    }
                    LinkCreditCell(name: "YangJiii — 3105", description: "Reference patch files (GPL-3.0)", url: "https://github.com/YangJiiii/3105") {
                        LinkCreditIcon(url: "https://github.com/YangJiiii.png")
                    }
                    LinkCreditCell(name: "Kianuni — Erosion-CN", description: "Reference: cache lock, save vault, diagnostics, Wi-Fi sharing, Voice Memos export (GPL-3.0)", url: "https://github.com/Kianuni/Erosion-CN") {
                        LinkCreditIcon(url: "https://github.com/Kianuni.png")
                    }
                    LinkCreditCell(name: "yangokok886 — WCMigrate", description: "Reference: APFS save-vault idea (GPL-3.0)", url: "https://github.com/yangokok886/WCMigrate") {
                        LinkCreditIcon(url: "https://github.com/yangokok886.png")
                    }
                    LinkCreditCell(name: "CAPlayground", description: "Reference: PosterBoard wallpaper format", url: "https://github.com/CAPlayground/CAPlayground") {
                        LinkCreditIcon(url: "https://github.com/CAPlayground.png")
                    }
                    LinkCreditCell(name: "catwithabaloon — iOS 18 icon pack", description: "35 iOS 18 icons, redistributed under GPL-3.0", url: "https://github.com/catwithabaloon/iOS-18-icon-pack") {
                        LinkCreditIcon(url: "https://github.com/catwithabaloon.png")
                    }
                    LinkCreditCell(name: "LSNguyen", description: "Found the iCloud Drive Sync requirement for hotd0g Status Bar features", url: "https://github.com/lsnguyen") {
                        LinkCreditIcon(url: "https://github.com/lsnguyen.png")
                    }
                }
                Section(header: HeaderLabel(text: "Licenses", icon: "doc.on.doc")) {
                    NavigationLink("View bundled license texts", destination: LicenseView())
                }
                Section(header: HeaderLabel(text: "License notices", icon: "doc.text")) {
                    Text("KernelX is distributed under GNU AGPL-3.0. Tweaks feature pages are AGPL-3.0; their UI code base was ported from WorkTweaks, and the tweaks come from the upstream projects credited above (worse_query, hotd0g, Facet, mond, Nugget, WorkSlop, Golden Nugget Engine, 3105, Pocket Poster, CAPlayground, Erosion-CN, WCMigrate, catwithabaloon/iOS-18-icon-pack; GPL-3.0 and AGPL-3.0 as listed in the WorkTweaks README). Ported Cyanide feature logic/UI is AGPL-3.0 (kolbicz/Cyanide). Feature Flags logic/UI is AGPL-3.0 (RomashkaTea/ios-flagflipper). Ported Fluidity animation-speed logic/UI is GPL-3.0 (RomashkaTea/Fluidity), based on Terminus (0xjohnny, ecc521, forcequit, htrowii, weezerOSINT, Zword, Alfie CG, opa334, wh1te4ever, Siguza as applicable). Cylinder-Reborn and original Cylinder logic, bundled Lua effect scripts, and UI are MIT (Copyright (c) 2014 Reed Weichler; Copyright (c) 2021-2026 Ryan Nair), with script credits to Beta382, JGTweaks, KnifeOfPi, Qaanol, ViktorX11, cylgom, gertab, r_idn, rweichler and supermamon. Embedded Lua 5.5.1 is Copyright (c) 1994-2026 Lua.org, PUC-Rio, MIT. Full license texts are bundled in the app and repository (LICENSE, LICENSE_Cyanide_*.txt, LICENSE_Fluidity_GPL-3.0.txt, LICENSE_Cylinder_MIT.txt, LICENSE_Lua_MIT.txt, NOTICE_Cylinder.txt). See CREDITS.md in the repository for the full list.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .kxThemedList()
            .tint(theme.accent)
            .navigationTitle("Credits")
        }
    }
}
