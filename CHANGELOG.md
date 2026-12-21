# Changelog

## 0.8.0 — Quality of Life

- VFXRuntime 0.8: `VFX.spawn(template, where, options)` clones, places, plays and cleans up an effect at a position, part, attachment or character. `VFX.stop(target)` cancels pending timing. `VFX.emit` also accepts `"Folder/Effect"` paths. Existing `emit` calls behave as before.
- Install module and Install Rock upgrade older copies by renaming them to `<Name>_<version>_backup` in the same Undo step. Module versions live in one table.
- Edit shows the current or mixed value when Value is empty, adds **Use current**, and applies on Enter.
- Style reads the selected effect: **From selection** for the three gradient stops and **Load curve** for Size, WidthScale or Transparency.
- Selection and Undo updates are coalesced to once per frame, skip hidden tools and share one descendant scan, capped once the 500-effect limit is certain. The curve plot redraws once per frame.
- Toolbar **Emit FX** and **Stop FX** buttons and three rebindable plugin actions (Emit selected, Stop preview, Toggle panel).
- Emit Code regenerates with the selection while its tab is open. The dock remembers the last tool.
- Cleaner UI: the groups sit in one segmented track, the active tool shows an accent underline (a left bar in the wide side rail), buttons brighten on hover, and text uses Builder Sans with a Source Sans fallback.
- **Tools inside the viewport.** The main panel, a quick bar and every tool window are drawn over the 3D scene (one ScreenGui each in CoreGui, Edit only), draggable by their title bars, kept on screen and remembered. A running playtest falls back to dock widgets.
- The quick bar (Emit, Stop, Timing, Resize, Retime, Color, Code, Panel, Close) is one row of buttons and replaces the Windows launcher and the separate Emit window.
- Bare tool windows: no explanatory text, short button names (Apply, Clear, Copy), warnings as a red pill above the window for four seconds. Seventeen hint lines were removed from the main panel.
- Enter applies in Timing, Resize, Retime and Color. From selection and Load curve also read the first effect inside a selected part or model.

## 0.7.0 — Floating windows

- Independent Emit, Properties, Emit Code, Resize, Retime and Color windows with theme support.
- Per-effect burst count, start delay and continuous duration, with temporary preview copies.
- VFXRuntime 0.7 reads saved timing attributes and preserves already enabled effects.

## 0.6.0 — Rock effects

- Added Playback → Rocks with a one-click module installer and 17 preset snippets.
- Included the Rock runtime, Replicate event, 14 procedural shapes, optional FBX and separate showroom source.
- Added Rock.AtPlayer for LocalScripts and an optional importer for validated fragment models.

## 0.5.0 — Quality of Life

- Grouped navigation with per-tool help in English and Portuguese.
- Six local themes, five color roles, corner shape and navigation preferences.
- Dismissible error notifications and an action status line.
- Two-line Emit Code with a bundled, optional VFXRuntime and a standalone fallback.
- Reviewable rate, beam and duplicate optimization. No instance deletion.

## 0.4.0 — Effect recipes

- Added rounded sage panels, adaptive navigation and a line plot with key markers.
- Lab introduces six starters, eight persistent slots and per-write review with stale-value checks.
- Tune estimates steady-state particle counts and can reduce rates proportionally.
- Style supports variation bands, Flicker, Mist and time reversal.
- Existing single-property presets retain their original storage key.

## 0.3.0 — Customization preview

- Added the Style tab with three-color gradients, six palettes, six curve shapes and editable sequence keys.
- Added separate emitter look and motion snapshots, custom scale factors and bounded burst counts.
- Added five local accent colors and expanded the offline tests.

## 0.2.0 — Preview

- Split the dock into four tabs and pinned the status line.
- Fixed duplicate Apply callbacks and preserved history errors.
- Added relative particle tuning, burst preview and optional descendant targeting.
- Added constant sequences, preset deletion, smoke tests and a demo scene script.


## 0.1.0 --- Initial MVP

-   Added dockable Studio widget and toolbar toggle.
-   Added type-aware bulk property editing for common Roblox value
    types.
-   Added local property presets.
-   Added ParticleEmitter, Trail, Beam, and Light starter
    configurations.
-   Added ChangeHistoryService recording for plugin edits.
-   Added initial documentation and contribution guidelines.
