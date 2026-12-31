# patches-and-extensions

> Small source patches for apps built from source, each one readable in a minute.

The newest build with all three patches is Helium 0.23.4.1 for Linux.

An update job builds each new Helium with these patches. It changes that line only after the browser starts and its toolbar row matches a saved picture.

## Compact toolbar

In Helium's compact layout, the tabs sit before a narrower, left-aligned address bar.

Tested: every Linux build's toolbar row is compared with the saved picture.

```sh
cp browsers/helium/compact-toolbar.patch <helium-linux>/patches/local/
echo "local/compact-toolbar.patch" >> <helium-linux>/patches/series
```

<details>
<summary>The diff</summary>

```diff
--- a/chrome/browser/ui/views/toolbar/toolbar_view.cc
+++ b/chrome/browser/ui/views/toolbar/toolbar_view.cc
@@ -196,7 +196,7 @@
 
 namespace {
 
-constexpr int kPreferredCompactWidth = 350;
+constexpr int kPreferredCompactWidth = 280;
 constexpr int kToolbarFlexOrderOffset = 1000;
 constexpr int kLocationBarFlexOrder = kToolbarFlexOrderOffset + 1;
 constexpr int kToolbarActionsFlexOrder = kToolbarFlexOrderOffset + 2;
@@ -2219,8 +2219,10 @@
         parent->RemoveChildViewT(tab_strip_region_view_);
     auto location_bar_index =
         location_bar_view_ ? GetIndexOf(location_bar_view_) : std::nullopt;
+    // Local patch (compact toolbar): the tabs go before the address bar, so the row is
+    // the navigation buttons, the tabs, the address bar, then the actions.
     const size_t insertion_index =
-        location_bar_index ? *location_bar_index + 1 : children().size();
+        location_bar_index ? *location_bar_index : children().size();
     AddChildViewAt(std::move(owned_view), insertion_index);
   }
 
--- a/chrome/browser/ui/views/omnibox/omnibox_view_views.cc
+++ b/chrome/browser/ui/views/omnibox/omnibox_view_views.cc
@@ -46,6 +46,7 @@
 #include "chrome/browser/ui/browser_window/public/browser_window_features.h"
 #include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
 #include "chrome/browser/ui/color/chrome_color_id.h"
+#include "chrome/browser/ui/helium/helium_layout_state_controller.h"
 #include "chrome/browser/ui/immersive/immersive_mode_controller.h"
 #include "chrome/browser/ui/omnibox/clipboard_utils.h"
 #include "chrome/browser/ui/omnibox/omnibox_controller.h"
@@ -1035,6 +1036,12 @@
     center_text = location_bar_view_->GetProfile()->GetPrefs()->GetBoolean(
         prefs::kHeliumMinimalLocationBar);
   }
+  // Local patch (compact toolbar): the compact layout keeps the address bar's text left-aligned, at rest and while typing.
+  if (center_text && location_bar_view_->browser()) {
+    auto* layout =
+        HeliumLayoutStateController::From(location_bar_view_->browser());
+    center_text = !(layout && layout->IsCompactLayout());
+  }
 
   SetHorizontalAlignment(center_text ? gfx::ALIGN_CENTER : gfx::ALIGN_LEFT);
   set_placeholder_text_draw_flags(center_text ? gfx::Canvas::TEXT_ALIGN_CENTER
```

</details>

## Widevine on by default

Helium plays protected video without asking first, and the settings toggle and a site block still turn it off.

Tested: a protected test stream played in Helium 0.23.4.1 on 19 December 2026. [INTENT.md](browsers/helium/INTENT.md) has the steps.

```sh
cp browsers/helium/widevine-default-on.patch <helium-linux>/patches/local/
echo "local/widevine-default-on.patch" >> <helium-linux>/patches/series
```

<details>
<summary>The diff</summary>

```diff
Local patch (Widevine on by default): the owner's Widevine consent and every site's protected-content use default to granted, after Helium's drm-consent.patch; the settings toggle and per-site block list still turn it off.
--- a/chrome/browser/chrome_content_browser_client.cc
+++ b/chrome/browser/chrome_content_browser_client.cc
@@ -1639,1 +1639,1 @@
-  registry->RegisterBooleanPref(prefs::kHeliumWidevineConsent, false);
+  registry->RegisterBooleanPref(prefs::kHeliumWidevineConsent, true);
--- a/components/content_settings/core/browser/content_settings_registry.cc
+++ b/components/content_settings/core/browser/content_settings_registry.cc
@@ -823,1 +823,1 @@
-  Register(ContentSettingsType::HELIUM_DRM, "helium-drm", CONTENT_SETTING_ASK,
+  Register(ContentSettingsType::HELIUM_DRM, "helium-drm", CONTENT_SETTING_ALLOW,
```

</details>

## Video pop-out on a tab switch

A playing video pops out into picture-in-picture when you switch tabs or cover the window, with no prompt; a site block still turns it off.

Not tested yet: the patch is in the build, but nobody has checked the pop-out on a tab switch.

```sh
cp browsers/helium/video-pop-out.patch <helium-linux>/patches/local/
echo "local/video-pop-out.patch" >> <helium-linux>/patches/series
```

The series order is widevine-default-on, video-pop-out, then compact-toolbar last.

## macOS build

[browsers/helium/macos/build.sh](browsers/helium/macos/build.sh) builds imputnet/helium-macos with all three patches on an Apple Silicon Mac, at the tag the script names or one you pass. It needs full Xcode 26 and about 130 GB free (HELIUM_MACOS_DIR can point at an external APFS volume). No Mac build has been checked yet.

```sh
nohup bash browsers/helium/macos/build.sh --install > ~/helium-macos-build.log 2>&1 &
```

