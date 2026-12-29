//
//  CHDockPageExtras.m
//  KernelX — Cyanide Home/SpringBoard port (AGPL-3.0, kolbicz/Cyanide)
//
//  Hide Dock Background and Hide Page Dots, adapted from Cyanide beta-5
//  darksword_tweaks.m. Uses KernelX's CHRemote helpers and undo journal.
//

#import "CHome.h"
#import "CHInternal.h"
#import <Foundation/Foundation.h>
#import <stdio.h>
#import <string.h>
#import <stdlib.h>
#import <unistd.h>

static uint64_t ch_dp_root_folder_view(void)
{
    uint64_t ctrl = r_msg2_main(r_class("SBIconController"), "sharedInstance", 0, 0, 0, 0);
    uint64_t mgr = r_is_objc_ptr(ctrl) ? r_msg2_main(ctrl, "iconManager", 0, 0, 0, 0) : 0;
    uint64_t root = r_is_objc_ptr(mgr) ? r_msg2_main(mgr, "rootFolderController", 0, 0, 0, 0) : 0;
    uint64_t rootView = r_is_objc_ptr(root) ? r_msg2_main(root, "rootFolderView", 0, 0, 0, 0) : 0;
    return r_is_objc_ptr(rootView) ? rootView : 0;
}

static uint64_t ch_dp_dock_view(void)
{
    uint64_t rootView = ch_dp_root_folder_view();
    uint64_t dock = rootView && r_responds_main(rootView, "dockView")
        ? r_msg2_main(rootView, "dockView", 0, 0, 0, 0) : 0;
    return r_is_objc_ptr(dock) && r_responds_main(dock, "backgroundView") &&
           r_responds_main(dock, "dockListView") ? dock : 0;
}

static void ch_dp_log_dock_parents(uint64_t icons, uint64_t glass)
{
    uint64_t view = icons;
    for (int i = 0; i < 6 && r_is_objc_ptr(view); i++) {
        char name[96];
        ch_read_class_name(view, name, sizeof(name));
        ch_logf("[DST:DOCK] icons+%d %s 0x%llx%s\n", i, name, view, view == glass ? " (glass)" : "");
        view = r_msg2_main(view, "superview", 0, 0, 0, 0);
    }
}

static void ch_dp_update_dock_view(uint64_t dock)
{
    if (r_responds_main(dock, "_updateCornerRadii")) r_msg2_main(dock, "_updateCornerRadii", 0, 0, 0, 0);
    if (r_responds_main(dock, "_updateBackgroundUserInterfaceStyle"))
        r_msg2_main(dock, "_updateBackgroundUserInterfaceStyle", 0, 0, 0, 0);
}

// iOS 27: the icons sit inside the glass view, so replace the glass view with
// a plain UIView in _glassView and move the icons into it.
static bool ch_dp_replace_dock_glass_view(uint64_t dock, uint64_t glass, uint64_t icons)
{
    uint64_t name = r_alloc_str("_glassView");
    uint64_t ivar = name ? r_dlsym_call(R_TIMEOUT, "class_getInstanceVariable",
                                        ch_object_class(dock), name, 0, 0, 0, 0, 0, 0) : 0;
    uint64_t held = ivar ? r_dlsym_call(R_TIMEOUT, "object_getIvar", dock, ivar, 0, 0, 0, 0, 0, 0) : 0;
    if (!held || held != glass) {
        if (name) r_free(name);
        ch_logf("[DST:DOCK] _glassView 0x%llx, backgroundView 0x%llx\n", held, glass);
        return false;
    }
    uint64_t plain = r_msg2_main(r_class("UIView"), "new", 0, 0, 0, 0);
    if (!r_is_objc_ptr(plain) || !r_last_main_ok()) {
        if (name) r_free(name);
        return false;
    }
    r_msg2_main(dock, "addSubview:", plain, 0, 0, 0);
    if (!r_last_main_ok()) {
        if (name) r_free(name);
        return false;
    }
    r_dlsym_call(R_TIMEOUT, "object_setIvarWithStrongDefault", dock, ivar, plain, 0, 0, 0, 0, 0);
    if (r_msg2_main(dock, "backgroundView", 0, 0, 0, 0) != plain) {
        r_msg2_main(plain, "removeFromSuperview", 0, 0, 0, 0);
        if (name) r_free(name);
        ch_logf("[DST:DOCK] could not swap the glass view\n");
        return false;
    }
    r_msg2_main(plain, "addSubview:", icons, 0, 0, 0);
    if (r_msg2_main(icons, "superview", 0, 0, 0, 0) != plain) {
        r_dlsym_call(R_TIMEOUT, "object_setIvarWithStrongDefault", dock, ivar, glass, 0, 0, 0, 0, 0);
        r_msg2_main(plain, "removeFromSuperview", 0, 0, 0, 0);
        if (name) r_free(name);
        ch_logf("[DST:DOCK] could not move the icons\n");
        return false;
    }
    r_msg2_main(glass, "removeFromSuperview", 0, 0, 0, 0);
    bool ok = r_last_main_ok();
    r_msg2_main(dock, "setNeedsLayout", 0, 0, 0, 0);
    r_msg2_main(dock, "layoutIfNeeded", 0, 0, 0, 0);
    ok = ok && r_last_main_ok();
    ch_dp_update_dock_view(dock);
    ch_dp_log_dock_parents(icons, glass);
    if (name) r_free(name);
    return ok;
}

static bool ch_dp_set_dock_background_hidden(bool hidden, bool hook)
{
    uint64_t dock = ch_dp_dock_view();
    uint64_t view = dock ? r_msg2_main(dock, "backgroundView", 0, 0, 0, 0) : 0;
    uint64_t icons = dock ? r_msg2_main(dock, "dockListView", 0, 0, 0, 0) : 0;
    if (!r_is_objc_ptr(view) || !r_is_objc_ptr(icons)) {
        ch_logf("[DST:DOCK] no dock background to change\n");
        return false;
    }

    if (!r_responds_main(dock, "_applyGlass")) {
        r_msg2_main(view, "setHidden:", hidden ? 1 : 0, 0, 0, 0);
        bool now = r_msg2_main(view, "isHidden", 0, 0, 0, 0) & 1;
        bool ok = r_last_main_ok() && now == hidden;
        ch_logf("[DST:DOCK] separate background 0x%llx hidden=%d wanted=%d\n", view, now, hidden);
        return ok;
    }

    if (!hidden) {
        r_msg2_main(dock, "_applyGlass", 0, 0, 0, 0);
        bool ok = r_last_main_ok();
        ch_dp_update_dock_view(dock);
        ch_logf("[DST:DOCK] glass put back=%d\n", ok);
        return ok;
    }
    ch_dp_log_dock_parents(icons, view);
    // iOS sets the glass again when light/dark changes: make that do nothing.
    bool kept = true;
    if (hook) {
        kept = ch_force_method_zero("UIView", "sbh_applyDockGlassWithUserInterfaceStyle:") &&
               ch_force_method_zero("UIView", "sbh_applyDockGlassWithGrouping:userInterfaceStyle:");
    }
    bool ok = ch_dp_replace_dock_glass_view(dock, view, icons);
    ch_logf("[DST:DOCK] glass view replaced=%d stays removed=%d\n", ok, kept);
    return ok && kept;
}

bool ch_hide_dock_background(void)
{
    ch_journal_begin(CHTweakDockBackground);
    ch_logf("[DST:DOCK] hiding dock background\n");
    return ch_dp_set_dock_background_hidden(true, true);
}

bool ch_restore_dock_background_glass(void)
{
    return ch_dp_set_dock_background_hidden(false, false);
}

// An empty mask: nothing in the view is drawn, but it still gets touches.
// Hiding the view, or alpha 0, also ends the fast swipe along the dots.
static bool ch_dp_set_view_masked(uint64_t view, bool masked)
{
    uint64_t layer = r_msg2_main(view, "layer", 0, 0, 0, 0);
    uint64_t name = r_nsstr_retained("KernelXHidden");
    if (!r_is_objc_ptr(layer) || !name) return false;
    uint64_t mask = r_msg2_main(layer, "mask", 0, 0, 0, 0);
    uint64_t maskName = r_is_objc_ptr(mask) ? r_msg2_main(mask, "name", 0, 0, 0, 0) : 0;
    bool ours = r_is_objc_ptr(maskName) && (r_msg2_main(maskName, "isEqualToString:", name, 0, 0, 0) & 0xff);
    bool ok = true;
    if (mask && !ours) {
        ok = !masked;                       // iOS's own mask: leave it alone
    } else if (masked && !ours) {
        uint64_t empty = r_msg2_main(r_class("CALayer"), "new", 0, 0, 0, 0);
        ok = r_is_objc_ptr(empty);
        if (ok) {
            r_msg2_main(empty, "setName:", name, 0, 0, 0);
            r_msg2_main(layer, "setMask:", empty, 0, 0, 0);
            ok = r_msg2_main(layer, "mask", 0, 0, 0, 0) == empty;
            r_msg2_main(empty, "release", 0, 0, 0, 0);
        }
    } else if (!masked && ours) {
        r_msg2_main(layer, "setMask:", 0, 0, 0, 0);
        ok = r_last_main_ok() && r_msg2_main(layer, "mask", 0, 0, 0, 0) == 0;
    }
    r_msg2_main(name, "release", 0, 0, 0, 0);
    return ok && r_last_main_ok();
}

static bool ch_dp_set_page_dots_hidden(bool hidden)
{
    uint64_t rootView = ch_dp_root_folder_view();
    uint64_t accessory = rootView && r_responds_main(rootView, "scrollAccessoryView")
        ? r_msg2_main(rootView, "scrollAccessoryView", 0, 0, 0, 0) : 0;
    // SpringBoard's own way to the dots inside the page control. Not
    // -[SBRootFolderView setPageControlHidden:], which hides the Search button too.
    uint64_t dots = r_is_objc_ptr(accessory) && r_responds_main(accessory, "_pageIndicatorsView")
        ? r_msg2_main(accessory, "_pageIndicatorsView", 0, 0, 0, 0) : 0;
    char name[96] = "";
    if (r_is_objc_ptr(dots)) ch_read_class_name(dots, name, sizeof(name));
    ch_logf("[DST:PAGEDOTS] %s 0x%llx hidden=%d\n", name[0] ? name : "none", dots, hidden);
    if (!strstr(name, "Indicator")) {
        ch_logf("[DST:PAGEDOTS] page dots view not found\n");
        return false;
    }
    bool ok = ch_dp_set_view_masked(dots, hidden);
    r_msg2_main(dots, "setHidden:", 0, 0, 0, 0);
    ch_logf("[DST:PAGEDOTS] masked=%d ok=%d\n", hidden, ok);
    return ok && r_last_main_ok();
}

bool ch_hide_page_dots(void)
{
    ch_journal_begin(CHTweakPageDots);
    // Before the change, so an interrupted one can still be undone.
    ch_journal_record(@"x", 1, 0, 0, 0, 0, 0);
    return ch_dp_set_page_dots_hidden(true);
}

bool ch_restore_page_dots_visibility(void)
{
    return ch_dp_set_page_dots_hidden(false);
}
