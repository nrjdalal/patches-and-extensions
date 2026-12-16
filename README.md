# patches-and-extensions

> Small source patches for apps built from source, each one readable in a minute.

The compact toolbar patch is tested on Helium 0.23.1.1. The Widevine patch is being built and checked on Helium 0.23.1.1.

## Compact toolbar

In Helium's compact layout, the tabs sit before a narrower, left-aligned address bar.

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
