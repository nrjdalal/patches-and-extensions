# patches-and-extensions

> Small source patches for apps built from source, each one readable in a minute.

## 🧩 What's here

| Patch                                                                      | App    | What it changes                                                                                      |
| -------------------------------------------------------------------------- | ------ | ---------------------------------------------------------------------------------------------------- |
| [`compact-toolbar.patch`](browsers/helium/compact-toolbar.patch)           | Helium | Tabs before the address bar in the compact layout, a narrower address bar, left-aligned address text |
| [`widevine-default-on.patch`](browsers/helium/widevine-default-on.patch)   | Helium | Widevine (protected video playback) on by default                                                    |

> [!NOTE]
> Both patches are source-level: they apply to Helium's Chromium tree after Helium's own patches. Both were tested on Helium 0.23.1.1.

## 🪟 Compact toolbar

**TL;DR:** in Helium's **Compact** browser layout, the tabs sit right after the back, forward and reload buttons, and the address bar is narrower and stays left-aligned.

### What it changes

- The tabs sit right after the back, forward and reload buttons, before the address bar.
- The address bar is narrower: 280 px in place of 350 px.
- The address bar's text stays left-aligned, also with "Minimal URL in the address bar" on.

The Classic, Dynamic and Vertical layouts stay as they are.

> [!NOTE]
> [`INTENT.md`](browsers/helium/INTENT.md) says the same in more detail, so the patch can be made again when a new Helium version breaks it.

### Apply the compact toolbar

With [helium-linux](https://github.com/imputnet/helium-linux):

```sh
# 1. copy the patch into helium-linux's local patches
cp compact-toolbar.patch patches/local/compact-toolbar.patch

# 2. list it last, so it applies after Helium's own patches
echo "local/compact-toolbar.patch" >> patches/series

# 3. build as usual
```

Or, in an already patched tree:

```sh
# apply to the Chromium source that Helium's patches are already on
patch -p1 -d build/src < compact-toolbar.patch
```

<details>
<summary>the diff</summary>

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

## 🎬 Widevine on by default

**TL;DR:** Helium's Widevine consent starts as given and its **Widevine DRM** site permission starts at allow, so protected video plays without asking first.

### What it changes

Helium's own `drm-consent.patch` puts Widevine, the DRM module that plays protected video, behind two gates. This patch flips the default of each:

- **Widevine consent** (`helium.widevine_consent`): starts on, in place of off.
- **Widevine DRM** site permission: each site may use Widevine by default, in place of "Sites can ask to use Widevine".

Both stay under your control: "Allow sites to play protected content" in settings still turns protected content off, and "Don't allow sites to use Widevine" or a site you block still blocks it.

> [!IMPORTANT]
> Helium's own Widevine prompt says that installing Widevine means you agree to Google's terms of use, and that a site using Widevine can see which protected formats your device supports, which could help it fingerprint you. With this patch no site asks first, so read that here before you build.

> [!NOTE]
> Widevine still downloads through component updates, so keep them on in Helium services.

### Apply the Widevine patch

It applies after Helium's own patches, `drm-consent.patch` among them. With [helium-linux](https://github.com/imputnet/helium-linux):

```sh
# 1. copy the patch into helium-linux's local patches
cp widevine-default-on.patch patches/local/widevine-default-on.patch

# 2. list it last, so it applies after drm-consent.patch
echo "local/widevine-default-on.patch" >> patches/series

# 3. build as usual
```

Or, in an already patched tree:

```sh
# apply to the Chromium source that Helium's patches are already on
patch -p1 -d build/src < widevine-default-on.patch
```

<details>
<summary>the diff</summary>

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
