# VFXToolKits

**0.8.0 · Quality of Life · Roblox Studio · MIT**

Build an effect, preview it, then call it from a game script. The plugin includes its own small [VFXRuntime](runtime/VFXRuntime.lua). No external modules or web requests are needed.

[Download the plugin](https://github.com/pize333/VFXTool-Kits/releases) · [Guia em português](docs/GUIA-PT.md) · [Testing status](docs/TESTING.md)

## New in 0.8

- **Spawn effects anywhere.** `VFX.spawn(template, where)` clones an effect stored in ReplicatedStorage, places it at a position, part or character, plays it and deletes it when the last particle fades. `VFX.stop(target)` cancels pending timing. `VFX.emit("Effects/Impact")` accepts a short path.
- **One-click upgrades.** Install module and Install Rock detect an older copy, rename it to `VFXRuntime_0.7.0_backup` and install the new one in a single Undo step. Nothing is deleted.
- **Read before you write.** Edit shows the current value of the property when Value is empty. **Use current** copies it into the field, and **Enter** applies. In Style, **From selection** and **Load curve** read the selected effect's gradient and Size, WidthScale or Transparency curve.
- **Faster in big places.** Selection and Undo updates run once per frame, skip hidden tools and share one descendant scan. The curve plot redraws once per frame while typing.
- **Shortcuts.** The toolbar has **Emit FX** and **Stop FX**. Bind keys in **File → Advanced → Customize Shortcuts** by searching for VFXToolKits (Emit selected, Stop preview, Toggle panel).
- Emit Code follows the selection while its tab is open, and the dock reopens on the last tool you used.

![Rock presets, Emit Code and Theme in three different palettes](docs/preview.png)

*Simulated interface previews rendered from the controls. [View the wide layout](docs/wide.png). Native dock verification is pending.*

## Install once in Studio

1. Download the RBXMX above. In a blank place, insert the model under ServerStorage. Keep both **Rock** and **VFXRuntime** ModuleScripts inside the **VFXToolKits** Script.
2. Select the outer Script and choose **Save as Local Plugin**. Keep one plugin copy. Remove the temporary model after the plugin loads.
3. Open **Plugins → VFXToolKits**. Click **? Help** on any tab for an explanation. Select **Português** for the Portuguese guide.

If building from source, use [the plugin Script](src/VFXToolKits.plugin.lua) and add [the child ModuleScript](runtime/VFXRuntime.lua) named exactly `VFXRuntime` before saving. For Rocks, add a second child named Rock using [Rock.luau](runtime/Rock/Rock.luau), its ten dependencies and a RemoteEvent named Replicate. The RBXMX already has this structure. [Studio plugin setup](https://create.roblox.com/docs/studio/plugins).

## Tools inside the viewport

Everything opens **over the 3D viewport**, like a HUD, not as separate Studio windows. The **VFXToolKits** toolbar button shows or hides the main panel (right side) and the **quick bar** (bottom right). The first time, a **How it works** card explains the four steps:

1. **Select** an effect, or the part or model that holds it.
2. **Emit** plays a preview copy in place. **Stop** clears it.
3. **Tune** with **Timing**, **Resize**, **Retime** and **Color**. Enter applies, Ctrl+Z undoes.
4. **Code** gives the line that plays the effect in your game.

Drag a window by its title bar. Positions are remembered and kept on screen when the viewport changes size. **×** hides one window, **Close** on the bar hides all tool windows, **Panel** toggles the main panel and **?** reopens the card. In a running playtest the windows fall back to Studio dock widgets.

| Window | What it does |
| --- | --- |
| Emit · timing (bar: **Timing**) | **Emit selection** and **Stop** at the top. Below: Burst count, Delay and Duration of the selection and everything inside it. Mixed or blank fields are preserved. Apply timing writes numeric attributes, Clear timing removes them. Enable and Disable change constant emission immediately. |
| Quick bar **Emit** / **Stop** | Plays temporary copies using the saved timing, and removes them. Selection changes, hiding the bar and unloading the plugin also clean up previews. |
| Emit Code | Select one uniquely named Workspace object. Select all, copy and paste into a LocalScript. Module setup opens the installer. |
| Resize | Scales particle size curves, beam widths, trail width curves and light range. |
| Retime | Scales particle and trail lifetime, delay and duration. The last two are stored as attributes. Does not change animation speed or particle velocity. |
| Color | Pick RGB values or type a hex code. Apply color replaces gradients with a single color. |

**Try a timed effect.** Select a disabled ParticleEmitter with Rate 30. Set Delay to 0.2 and Duration to 0.5, click Apply timing, then Emit. The emitter waits 0.2 seconds and runs for half a second. Existing particles can remain visible for their lifetime. Set Duration to 0 and Burst count to 12 for a single burst. Keep the source disabled when you only want the timed effect. Already enabled effects continue playing.

- **EmitCount** accepts 1–100 whole particles per burst. **EmitDelay** and **EmitDuration** are seconds from 0 to 30. Duration above zero uses Rate for particles. Zero duration produces no flash for beams, trails and lights. The default flash without an attribute is 0.25 seconds.
- Apply timing replaces existing attributes of the same names. Check for other tools using these names. Studio Undo reverses property and attribute edits. Reset in Resize and Retime resets the input factor only.
- The floating Emit preview accepts up to 200 effects and 1,000 estimated particles. It uses temporary, non-archivable copies. Keep previews stopped while editing the scene with other tools.
- Install **VFXRuntime 0.8** to use per-effect timing in game. If ReplicatedStorage already contains an older VFXRuntime, the button reads **Upgrade module**: it renames the old copy (for example `VFXRuntime_0.7.0_backup`) and installs the new one in one Undo step. Two objects with the same name, or a non-module named VFXRuntime, are reported and left alone.
- The separate Emit Code window uses the module. In Playback → Emit Code, the legacy Standalone snippet uses its own timing, not these attributes. Module options supply defaults for count and flash. A call-wide delay adds to each EmitDelay.


## Find a tool

| Group | Tools | What to do |
| --- | --- | --- |
| Create | Edit · Style · Lab | Change one property, design curves or combine several settings. |
| Playback | VFX · Tune · Emit Code · Rocks | Set up an effect, preview bursts or generate a script. |
| Tools | Presets · Optimize · Theme | Save drafts, review potential savings or customize the interface. |

Errors appear at the top of the panel. Click to dismiss them. The footer retains the last message until the next action.

## Make your first crater

1. In **Playback → Rocks**, click **Install Rock** once. The plugin copies Rock, ten child modules and a Replicate event into ReplicatedStorage. It leaves existing objects named Rock alone.
2. Choose **Slam**, click **Select Rock code**, then press **Ctrl+C** or **Cmd+C**. Paste it into a LocalScript in **StarterPlayer → StarterPlayerScripts**.
3. Press **Play** on a map with solid ground under the character. The effect is visual. It does not cut terrain or damage parts.

```lua
local Rock = require(game.ReplicatedStorage:WaitForChild("Rock"))
Rock.AtPlayer("Slam")
```

The first line loads Rock. Call the second line again from your ability. For example, `Rock.AtPlayer("Dash", 30)` draws a trail 30 studs forward. For an exact position use `Rock.Preset("Impact", position)`. Use `Rock.Clear()` to clear the effects.

| Where to look | Presets |
| --- | --- |
| At your feet | Slam, Meteor, Stomp, Quake |
| On the ground ahead | Impact, Spikes, Eruption, Blast, Detonation, LavaBurst, FrostShatter |
| Along your facing direction | Dash, Charge, Cone, Fissure |
| Toward a nearby wall | Smash, Rubble |

![Fourteen fragment templates rendered from Shapes.luau](docs/rocks.png)

*Geometry preview from the embedded vertices and triangles. Colors illustrate the body and cap.*

**No FBX import is required.** The library builds 14 templates with 26 parts from the supplied data. If mesh creation is unavailable it can fall back to blocks. To use imported meshes, import [RockFragments.fbx](runtime/Rock/RockFragments.fbx) into Studio, select the imported Model and choose **Use imported stones** before Play. The plugin validates all 26 named MeshParts, copies them without children and leaves the selected model in place. Remove the original display model yourself if you no longer need it.

**Rock only:** insert [RockModule-0.7.0.rbxmx](https://github.com/pize333/VFXTool-Kits/releases/download/v0.7.0/RockModule-0.7.0.rbxmx) directly into ReplicatedStorage instead of clicking Install Rock. Use the same snippet. The plugin treats a manual installation as an existing name and will not overwrite it. The [optional showroom](runtime/Rock/RockShowroom.luau) is a separate LocalScript for a test place. It is not automatically installed.


## Play your first effect

1. Put a Part named `Impact` in Workspace. Add a ParticleEmitter and switch **Enabled** off so it only fires on demand.
2. Select Impact. In **Playback → Emit Code**, click **Preview particles** for an immediate burst. Preview skips delay and flashes.
3. In the place where you want the effect, click **Install module** once. It copies the bundled ModuleScript into ReplicatedStorage. An older copy is renamed, never overwritten. Studio Undo removes a new installation.
4. The code appears as soon as you select the effect. Click **Select code**, then press **Ctrl+C** or **Cmd+C**. Paste both lines into a LocalScript under StarterPlayer → StarterPlayerScripts and run Play.

```lua
local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))
VFX.emit({"Impact"})
```

Think of `require` as importing a library in JavaScript. The second line calls a function. Repeat just that call when an ability fires. Use a path like `{"Effects", "Impact"}` or an existing Instance. Every path segment needs a unique name among siblings. Regenerate after moving or renaming effects.

```lua
VFX.emit({"Effects", "Impact"}, {count = 20, delay = 0.1, flash = 0.4})
VFX.emit("Effects/Impact")   -- same path, shorter
VFX.stop("Effects/Impact")   -- cancel timing that has not fired yet
```

**Reusable effects.** Keep a template in ReplicatedStorage (a Model, a Part, or a Folder of emitters and lights) and spawn a fresh copy each time. Parts are anchored and non-colliding. A Folder gets an invisible host part, and loose emitters, lights and attachments move onto it so they render; use a Model when the template has its own parts. The copy is removed after its longest delay, duration and particle lifetime, plus half a second.

```lua
local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))
local hit = game.ReplicatedStorage.Effects.Hit
VFX.spawn(hit, game.Players.LocalPlayer.Character)  -- at the character
VFX.spawn(hit, Vector3.new(0, 5, 0), {count = 20})   -- at a position
```

Options for `spawn`: `count`, `delay`, `flash` (same as emit), `parent` (default Workspace), `lifetime` (seconds before cleanup) and `keep = true` to skip cleanup.

- **Burst** sets particles per emitter (1–100). **Delay** waits 0–30 seconds. **Flash** temporarily enables disabled beams, trails and lights for 0.01–10 seconds. Already enabled lights stay on. The module extends overlapping flashes to the latest call.
- The local example runs for the player executing it. It does not replicate to all players. Generation accepts up to 200 effects and 1,000 particles per burst. The runtime waits up to 10 seconds per missing path segment.
- Click **Mode: Module** to switch to **Standalone**, then generate again for a longer self-contained script. It requires no module. The plugin does not insert or execute generated LocalScripts.

## Optimize a model

Select a model, open **Tools → Optimize** and choose a suggested total rate or type one. **Analyze** includes descendants once. Browse the list with **Next**. **Optimize now** rechecks the proposed writes and applies them in one Undo recording.

- Rates are reduced proportionally when over budget. Disabled effects are skipped. Objects with tags, attributes or children are protected. If protected emitters already consume the budget, rates stay unchanged.
- Straight beams with excess segments can be simplified. The floor is 10 segments or the number needed for color and transparency transitions, whichever is larger.
- Possible copies must share a parent, class, name and compared visual settings. Different names or parents are deliberately excluded. **Keep all** is the default. **Disable copies** turns off extra matches without deleting them. Equal layers may be intentional and scripts can still emit disabled particles.
- Totals estimate continuous emission. They do not measure FPS, GPU cost or scripted bursts. A lower rate can change the look. Use Undo if needed.

## Personalize your workspace

In **Tools → Theme**, choose Orbit, Plum, Ember, Sage, Ice or Paper. Customize canvas, panels, accent, text and borders with `#RRGGBB` colors. Change corner radius and navigation, then choose **Save appearance**. Auto moves sub-tabs to the side at 520 px. **Restore defaults** returns to Orbit. Appearance and help language are stored locally.


## Build a recipe in Lab

1. Select existing effects. **Sparks** and **Fog** target ParticleEmitter, **Arc** targets Beam, **Ribbon** targets Trail, and **Lantern** and **Ice** target lights. Picking a starter replaces the draft. No objects are created.
2. Edit one `Property=value` per line. Set the Lab scope to include descendants when selecting a model. Overlapping selections are counted once. Tune has a separate scope.
3. Choose **Review recipe** and step through the before and after values. Check the matched count. Other classes are ignored. **Apply recipe** rechecks the plan before writing. If anything changed, review again.
4. Click the slot number to cycle through eight local slots. **Save slot** overwrites that slot immediately. **Load slot** restores the draft and target class. The original Presets library is independent.

All recipe classes accept Enabled and Color. ParticleEmitter, Beam and Trail also accept Transparency, LightEmission and LightInfluence. Additional fields are listed below.

| Target | Extra fields |
| --- | --- |
| ParticleEmitter | Rate, Lifetime, Speed, Size, Drag, SpreadAngle, Acceleration |
| Beam | Width0, Width1, CurveSize0, CurveSize1, FaceCamera, TextureSpeed |
| Trail | Lifetime, WidthScale, MinLength, FaceCamera, TextureSpeed |
| Light | Brightness, Range, Shadows |

## Balance particle rates

In **Tune**, scroll down to **Particle budget**. Enter the desired total particles per second and choose **Scan rates**. The live estimate sums each enabled emitter's rate times its mean lifetime. It excludes manual bursts and does not predict frame rate, visibility or device limits. **Limit rates** immediately scales down enabled rates proportionally, leaving disabled and zero-rate emitters alone. It never raises rates. Scan again after external edits.

## Design a particle effect

1. In **Style**, choose a palette or enter three hex colors. The strip previews start, midpoint and end. **Review gradient** loads the draft into Edit.
2. Select an emitter, Beam or Trail. Check the counts and click **Apply changes**. This replaces the Color sequence.
3. For a short flare, select **Impact** and choose **Size** for an emitter. Use **WidthScale** for a Trail. **Fade** works with **Transparency**. Review each draft before applying it.
4. Save the current draft in **Presets** to reuse it. Use Tools → Theme to customize the interface independently of effect colors.

The shape plot normalizes its vertical scale to the largest value. Type space-separated time:value pairs, such as `0:0 0.12:1 0.45:0.4 1:0`. Use 2–20 increasing times from 0 to 1. Use `0:0 0.2:2~0.8 1:0` for a peak of 2 with 0.8 variation. Gray shows the variation band. Reverse mirrors the timing and preserves each spread. Omitted spreads default to zero. For gradients with different timing, edit the draft directly, e.g. `0:#FFFFFF 0.2:#FF9900 1:#AC1020`.

**Copy selected emitter** in VFX takes a snapshot for the current session. Select the targets and paste either look (color, size, transparency, squash and light response) or motion (speed, lifetime, drag, acceleration, spread, rotation and spin). Both commands apply immediately and keep texture, rate and enabled state. Only selected emitters are affected.

## Try a workflow

Paste the demo into the Studio Command Bar in an empty place. It adds a model with three colored orbs and selects their emitters. Press **F** to frame the selection. In **Tune**, click **Size × 1.25** and **Emit once**. Click **Size × 0.8** to scale back, or use Studio Undo. Delete the VFXToolKits Demo model when finished.

| Tab | What changes |
| --- | --- |
| Lab | Combine up to six effect properties, inspect changes, then apply in a single Undo recording. |
| Style | Preview six palettes and six shapes, then load a custom draft into Edit. |
| Edit | Enter an exact property and a value. Quick picks fill the fields. Review pending, unchanged and skipped counts before applying. |
| VFX | Immediately apply Particle Burst, Particle Aura, Trail Polish, Beam Polish or Light Setup to compatible selected instances. Existing colors and textures stay intact. Burst sets Rate to zero. Use Tune to emit. |
| Tune | Multiply Size, Speed or Lifetime on ParticleEmitters by 0.8, 1.25 or a custom factor from 0.01 to 10. Size scales both value and envelope at every key. Speed and Lifetime scale both endpoints. Lifetime above 20 s cancels the batch. |
| Presets | Save up to 20 named property/value pairs locally. Loading fills the editor. To remove a preset, click Delete and Confirm. |

Tune alone can include descendants. Each emitter is counted once. Choose 1–100 particles per emitter (default 12). Preview accepts up to 50 emitters and 1,000 particles per click. It makes no persistent edits. Visibility depends on the emitter setup and Studio rendering.

## Edit input reference

| Type | Example |
| --- | --- |
| String, boolean, number | `Sparks`, `false`, `0.35` |
| Color3, ColorSequence | `#65E4BD` or `101, 228, 189` |
| Vector2, Vector3 | `180, 180` or `0, 8, 0` |
| UDim, UDim2 | `0.5, 8` or `0.5, 8, 1, -4` |
| Enum item, BrickColor | `Neon` or `Bright red` |
| NumberRange | `2` or `0.3, 0.6` |
| NumberSequence | `0.7` |

**Editing a sequence replaces every existing key.** A single value produces a constant. Use Tune to keep a Size curve. Empty input and script Source are excluded. Preview counts reflect readable values and parsing. Studio can still reject or clamp writes. The final status counts property writes, so one VFX setup may produce several writes per object. Successful assignments share one Undo recording per action. A partial failure keeps successful assignments. Presets and transient particle playback are outside Undo.

## Development

Run `lua tests/smoke.lua` from the repository root with Lua 5.3+ or use `texlua tests/smoke.lua`. The suite runs the actual plugin source with lightweight Studio doubles. See [testing notes](docs/TESTING.md) for real-engine checks.

[Contributing](CONTRIBUTING.md) · [Roadmap](docs/ROADMAP.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)

Workflow inspiration: [VFX Forge](https://github.com/vfx-forge/skills). This independent plugin uses native Studio APIs and requires no Forge installation or remote service.
