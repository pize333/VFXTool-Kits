# VFXToolKits

Tune a group of Roblox effects without rebuilding each emitter by hand. Scale the size of every spark in a burst, keep the original curves, then preview the result with a single click.

**0.4.0 · Studio plugin · MIT** · [PizeVFX](https://pizevfx.dev/)

![Lab, Style and Tune interface preview](docs/preview.png)

*Layout preview rendered from the plugin UI with simulated selections. Native Studio verification is pending.*

[Wide layout preview](docs/wide.png)

The sage interface uses native gradients and translucent surfaces. Navigation moves to a side rail at 520 px and returns to the top in narrow docks. There is no viewport blur or external texture dependency.

## Install locally

1. In a blank place, create a Script under ServerStorage and name it VFXToolKits.
2. Paste the complete [plugin source](src/VFXToolKits.plugin.lua) into the script.
3. Select it in Explorer and choose **Plugins → Save as Local Plugin**. Save a single copy. Remove the temporary script from ServerStorage after the local plugin loads.
4. Open **VFXToolKits** from Plugins in Edit mode.

[Roblox plugin setup](https://create.roblox.com/docs/studio/plugins) · [Try the demo](examples/StudioDemo.lua) · [Test checklist](docs/TESTING.md)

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
4. Save the current draft in **Presets** to reuse it. The toolbar accent button cycles Mint, Sky, Lilac, Copper and Rose. This preference is local and independent of effect colors.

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
