# HerbAssist

HerbAssist helps you spot herbs in **World of Warcraft: Forever**. When the minimap leads you into a patch of grass, look for three Fireflies around the plant. They appear automatically when WoW picks up a nearby herb, even with your mouse pointer elsewhere.

![Three pink Fireflies surround a patch of Sungrass just left of the character on a rainy hillside in the Hinterlands.](.previews/fireflies-sungrass.jpg)

[Browse the in-game gallery](GALLERY.md) for Fireflies in other terrain and lighting.

## Install

**Manual install.** Download the ZIP ending in `-forever.zip` from the release assets. Extract it into `World of Warcraft/_forever_/Interface/AddOns/`. The resulting file should be `AddOns/HerbAssist/HerbAssist.toc`. Start the game with **HerbAssist** enabled in the AddOns list. [GitHub releases](https://github.com/mio-s-archive/HerbAssist/releases)

**WowUp.** Select **World of Warcraft: Forever** in WowUp. Under **Get Addons → Install from URL**, enter `https://github.com/mio-s-archive/HerbAssist`. Using the repository address gives WowUp a source for future versions. [WowUp installation guide](https://wowup.io/guide/get-addons/overview)

## Find your first herb

Approach a herb on a character with **Herbalism** or a Tauren with **Cultivation ready**. Watch for three pale pink lights and gather as usual. During combat, the lights can still appear while WoW identifies the nearby herb and provides a visible nameplate. They disappear if WoW selects an enemy or restricts the information needed to show them. Open `/ha` to change how the lights look.

**When you turn away**, the marker can stay on the same herb while WoW keeps its nameplate visible. If WoW provides a distance, the marker stays through 10 yards. If the distance is unavailable, WoW must still confirm gathering reach. Sometimes the plant is still on your screen but WoW removes its nameplate. The sparkle then disappears until WoW identifies the herb again.

## Make the marker easier to see

![The expanded HerbAssist menu shows a pink marker at 144 points and 100% brightness, Gentle drift selected, the meadow preview, and both minimap checkboxes. The same Fireflies are visible beside the character.](.previews/fireflies-settings.jpg)

| In `/ha` | What you can change |
| --- | --- |
| Marker style | Choose **Fireflies** (default) or **Gold Sparkle** for a warm glow with rising motes and scattered stars. Each style remembers its own color, size and brightness. Brightness adjusts in 5% steps. |
| More settings → Marker motion | **Gentle drift** varies the lights’ paths. Choose **Steady** for a fixed marker. Use **Try shade** to preview either on a darker background. |
| More settings → Marker position | Earthroot and Liferoot automatically follow the center of WoW’s nameplate as the camera moves. The Fireflies can hover above the leaves. For other herbs, use **Raise** or **Lower** at your usual zoom. |
| Minimap button | Click the herb icon to open settings. Drag it around the rim, then enable **Lock position**. **Show minimap button** controls visibility. `/ha` always opens the menu. |

Drag the palette by its title bar to keep the plant in view while you adjust it. Your settings are saved across reloads.

## If the Fireflies don’t appear

Open `/ha` and click **Set up markers** if it appears. Outside combat, one click enables the missing Interact Key settings and lets WoW select nearby objects on either side of you or behind you. To check a herb that still has no lights, type `/ha status` beside it.

- **WoW hasn’t selected an object.** Face the herb and move closer. If the message persists, search WoW’s options for **Interact Key** and enable it.
- **Missing or hidden nameplate.** In WoW’s **Interact Key** options, enable the icon for **world objects**.
- **Gathering requirement.** Check that your character has at least one rank of Herbalism or that their active Cultivation racial is usable and off cooldown.

**Prefer your old interaction direction?** Choose `/ha` → **More settings** → **Restore previous**. This restores the WoW setting for herbs and other interactable objects. Setup remembers that choice. You can select **Use all around** again at any time outside combat.

For a bug report, include the HerbAssist version, WoW build, and the text from `/ha status`. A cropped screenshot is helpful for placement issues. [Report an issue](https://github.com/mio-s-archive/HerbAssist/issues)

**Client target.** WoW Forever 1.60.1, build 71139, interface 16001. HerbAssist uses the game’s add-on APIs and ships the Firefly and meadow artwork with its Lua source.

Gold Sparkle uses the glow and flare artwork from Lueur 1.4.0 by Armytille. [Lueur license and attribution](HerbAssist/THIRD_PARTY_NOTICES.txt)
