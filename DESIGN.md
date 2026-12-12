---
name: Omni Launcher
description: A precision console for every game on a Linux machine.
colors:
  ion: "#1BAE9F"
  ion-soft: "#8AD7CE"
  obsidian: "#091116"
  obsidian-panel: "#0D171D"
  obsidian-surface: "#132129"
  obsidian-raised: "#1D3039"
  hairline-dark: "#2A3D46"
  ink: "#E9F2F3"
  ink-dim: "#A2B2B8"
  ceramic: "#F1F5F5"
  ceramic-panel: "#E8EEEE"
  ceramic-raised: "#FBFDFD"
  hairline-light: "#CCD9DC"
  ceramic-ink: "#111C21"
  ceramic-ink-dim: "#506168"
  warning: "#FF8D7D"
typography:
  headline:
    fontFamily: "Cantarell, Noto Sans, sans-serif"
    fontSize: "20px"
    fontWeight: 700
    lineHeight: 1.25
  title:
    fontFamily: "Cantarell, Noto Sans, sans-serif"
    fontSize: "17px"
    fontWeight: 700
    lineHeight: 1.3
  body:
    fontFamily: "Cantarell, Noto Sans, sans-serif"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 1.4
  label:
    fontFamily: "Cantarell, Noto Sans, sans-serif"
    fontSize: "11px"
    fontWeight: 500
    lineHeight: 1.2
rounded:
  sm: "6px"
  md: "8px"
  lg: "10px"
  xl: "14px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "18px"
  xl: "24px"
  xxl: "40px"
components:
  button-primary:
    backgroundColor: "{colors.ion}"
    textColor: "{colors.obsidian}"
    rounded: "{rounded.md}"
    padding: "8px 16px"
    height: "36px"
  button-secondary:
    backgroundColor: "transparent"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "8px 16px"
    height: "36px"
  icon-button:
    backgroundColor: "transparent"
    textColor: "{colors.ink-dim}"
    rounded: "{rounded.md}"
    size: "34px"
  search:
    backgroundColor: "{colors.obsidian-surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    height: "38px"
  cover-tile:
    backgroundColor: "{colors.obsidian-surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.lg}"
  chip:
    backgroundColor: "transparent"
    textColor: "{colors.ink}"
    rounded: "{rounded.sm}"
    padding: "2px 8px"
---

# Design System: Omni Launcher

## Overview

**Creative North Star: "The Ion Console"**

Omni Launcher is a precision media console for a Linux game library spanning Steam, Heroic, Lutris, flatpaks, AppImages, and hand-added commands. The interface pairs a deep obsidian workspace with ion-teal controls and a cool ceramic light mode. Game covers provide the expressive color; the surrounding chrome stays quiet and carefully machined.

The interface feels premium through restraint: tonal surfaces, crisp hairlines, confident typography, and generous breathing room around the collection. Avoid decorative neon, generic sci-fi gradients, and stacked cards. Keep actions legible and the artwork prominent.

**Key Characteristics:**
- Obsidian and cool ceramic, with ion teal as the interface signal.
- One ion accent, used for primary action, selection, and state.
- Covers carry the color; chrome carries the hierarchy.
- Soft radii, hairline edges, short state shadows.
- Dense where the library is, generous only between sections.

## Colors

A cool, deep room with one ion-teal signal. The accent marks interaction, while the surfaces stay low contrast enough to keep the cover art in front.

### Primary
- **Ion Teal** (#1BAE9F): filled primary buttons, selected tile ring, switches, current filter, running state, and brand mark. Filled buttons use a high contrast label.

### Neutral
- **Obsidian** (#091116): the page behind the wall in dark mode.
- **Obsidian Panel** (#0D171D), **Surface** (#132129), **Raised** (#1D3039): sidebar, inputs, dialogs, selected navigation, and menus.
- **Hairline Dark** (#2A3D46): the quiet border colour at rest.
- **Ink** (#E9F2F3) / **Ink Dim** (#A2B2B8): body and secondary text with readable contrast on dark surfaces.
- **Cool Ceramic** (#F1F5F5) / **Panel** (#E8EEEE) / **Raised** (#FBFDFD): the light-mode equivalents.
- **Ceramic Ink** (#111C21) / **Ink Dim** (#506168): light-mode text.
- **Warning** (#FF8D7D dark, #A63E32 light): only for a failed launch, update, or missing files.

**The Ion Rarity Rule.** Teal marks important actions and selected states. It never becomes a background fill for a whole panel, a gradient, or a decorative line.

## Typography

**Display Font:** Cantarell (with Noto Sans, sans-serif)
**Body Font:** Cantarell (same stack)
**Mono Font:** the platform monospace, only for commands, paths, and log output.

**Character:** Cantarell is the GNOME desktop's own voice: humanist, compact, and legible at small sizes without looking like a web template. One family carries the whole product; hierarchy comes from weight and size, not from a second display face.

### Hierarchy
- **Headline** (700, 20px, 1.25): detail-panel game titles only.
- **Title** (700, 17px, 1.3): the product name and the Settings title.
- **Title small** (600, 12px, 1.35): section headings such as Recently played and Library.
- **Body** (400, 13px, 1.4): navigation, tile names, settings rows.
- **Label** (500, 11px, 1.2): counts, source labels, metadata keys, search hints.

**The No Eyebrow Rule.** A section starts with a heading at its own size. No all-caps, letter-spaced kicker sits above it.

## Layout

The window is a three-column task surface: a 232px library sidebar (64px when folded), the cover wall, and a 360px detail panel that opens only when a game is selected. The wall uses a 168x252 poster cell with a 16px gap and 24px page margin; the shelf uses a 96x144 compact cell with a 12px gap and prints the name and playtime over the poster. A clear Library heading sits above the 38px search field, capped at 560px with the tool buttons at the right edge; when the detail panel opens, the search gives width back instead of pushing the toolbar out.

Settings is a single 800px column with the title and content on the same left edge, 28px of inner padding, and 24px between sections. Dense rows are allowed there: 44-48px per switch row, not a card per setting.

## Elevation & Depth

A hybrid system. Surfaces separate first by tone and a 1px hairline; shadows exist only as a response to state. Cover tiles are matte at rest with a short 8px ambient shadow. Hover and keyboard focus lift a tile to a 24px blur and a 10px offset. Dialogs and menus use a 10-16px soft elevation, never a colored halo.

### Shadow Vocabulary
- **cover-rest** (`0 4px 8px rgba(0,0,0,0.22)` dark, `0 4px 8px rgba(0,0,0,0.08)` light): the resting tile.
- **cover-lift** (`0 10px 24px rgba(0,0,0,0.48)` dark, `0 10px 24px rgba(0,0,0,0.20)` light): hover and focus only.
- **overlay** (`0 8px 24px rgba(0,0,0,0.35)`): menus and dialogs.

**The Matte-at-Rest Rule.** If nothing is hovered, focused, or elevated, it casts no decorative shadow.

## Shapes

A four-step radius scale: 6px chips and small badges, 8px controls and inputs, 10px cover tiles and cards, 14px dialogs. Borders are 1px hairlines; selected tiles get a 2px ion ring inside the tile's bounds. No side accent bars, no pill-shaped buttons, no radius on a surface that is not a container.

## Components

### Buttons
- **Shape:** 8px radius, 36px high, 16px horizontal padding.
- **Primary:** ion teal with a high-contrast label. One per region.
- **Secondary:** transparent with a hairline border and ink label.
- **Hover / Focus:** tone changes to the raised surface; no scale, no glow.
- **Disabled:** raised surface with dim label.

### Chips
- **Style:** transparent fill, hairline border, 6px radius, 11px label.
- **State:** a filter chip is removable; selection is represented by the filter bar and the wall, not by a filled pill.

### Cards / Containers
- **Corner Style:** 10px for cover tiles; 8px for inputs; 14px for dialogs.
- **Background:** obsidian surface on obsidian page; ceramic raised on ceramic page.
- **Shadow Strategy:** state-only, see Elevation.
- **Border:** 1px hairline; selected tile 2px ion teal.
- **Internal Padding:** 24px page, 18px panel, 8px tile label.

### Inputs / Fields
- **Style:** filled surface, 1px hairline, 8px radius, 38px search height.
- **Focus:** 1.4px ion border; no glow.
- **Hint:** dim ink at label size; the real shortcut stays visible as plain text.

### Navigation
- **Sidebar:** 34px rows, 7px radius, 16px icons, source name and count. Selected row uses the raised surface, ion icon, and ink label; no accent bar.
- **Rail:** 64px wide, 38px icon targets, tooltips carry the label and count.
- **Header:** icon buttons are 34px ghost targets; the sort mode is a labelled menu, not a mystery icon.

### Cover Tile
The signature component. A 2:3 poster with a 2px inner inset and 10px outer radius. On the wall the name sits under it at 13px semibold with one dim metadata line. On the shelf the name (up to two lines) and short playtime/recency sit on the poster over a bottom gradient. On hover the cover lifts, a top-down scrim appears, a compact Play button sits at the bottom centre (centre on the shelf), and a 26px actions button sits at the top right. Running games show a static dot and the word Playing; no pulse.

### Detail Panel
A 360px panel with a hairline left edge, a centered 142px poster above the title, a compact play-history band, and one prominent Launch/Stop button. Tags and plugin sections lead into quiet key/value facts. Labels sit in a fixed 88px column; values wrap and remain selectable.

## Do's and Don'ts

### Do:
- **Do** let cover art provide the colour; keep chrome to obsidian, ceramic, and ion teal.
- **Do** use the raised surface plus a hairline to show selection and grouping.
- **Do** keep one primary action per region and give it 8px radius, not a pill.
- **Do** preserve the 4.5:1 contrast floor for body, dim, and button labels in both modes.
- **Do** keep motion at 150-250ms and use it only for state, reveal, or focus.

### Don't:
- **Don't** use purple-blue gradients, gradient text, glows, or blurred blobs.
- **Don't** use all-caps letter-spaced eyebrows or decorative status pulses.
- **Don't** paint a colored left border on cards, rows, or alerts.
- **Don't** stack cards inside cards or give every surface a shadow at rest.
- **Don't** use monospace outside code, commands, paths, and log output.
- **Don't** turn an icon into a primary action without a tooltip and a reachable keyboard path.
