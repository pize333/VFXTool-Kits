# VFXToolKits

Tune a group of Roblox effects without rebuilding each emitter by hand. Scale the size of every spark in a burst, keep the original curves, then preview the result with a single click.

**0.2.0 · Studio plugin · MIT** · [PizeVFX](https://pizevfx.dev/)

![Edit, VFX, Tune and Presets interface preview](docs/preview.png)

*Layout preview rendered from the plugin UI with simulated selections. Native Studio verification is pending.*

## Install locally

1. In a blank place, create a Script under ServerStorage and name it VFXToolKits.
2. Paste the complete [plugin source](src/VFXToolKits.plugin.lua) into the script.
3. Select it in Explorer and choose **Plugins → Save as Local Plugin**. Save a single copy. Remove the temporary script from ServerStorage after the local plugin loads.
4. Open **VFXToolKits** from Plugins in Edit mode.

[Roblox plugin setup](https://create.roblox.com/docs/studio/plugins) · [Try the demo](examples/StudioDemo.lua) · [Test checklist](docs/TESTING.md)

## Try a workflow

Paste the demo into the Studio Command Bar in an empty place. It adds a model with three colored orbs and selects their emitters. Press **F** to frame the selection. In **Tune**, click **Size × 1.25** and **Emit once**. Click **Size × 0.8** to scale back, or use Studio Undo. Delete the VFXToolKits Demo model when finished.

| Tab | What changes |
| --- | --- |
| Edit | Enter an exact property and a value. Quick picks fill the fields. Review pending, unchanged and skipped counts before applying. |
| VFX | Immediately apply Particle Burst, Particle Aura, Trail Polish, Beam Polish or Light Setup to compatible selected instances. Existing colors and textures stay intact. Burst sets Rate to zero. Use Tune to emit. |
| Tune | Multiply Size, Speed or Lifetime on ParticleEmitters by 0.8 or 1.25. Size scales both value and envelope at every key. Speed and Lifetime scale both endpoints. Lifetime above 20 s cancels the batch. |
| Presets | Save up to 20 named property/value pairs locally. Loading fills the editor. To remove a preset, click Delete and Confirm. |

Tune alone can include descendants. Each emitter is counted once. Preview requests 12 particles per emitter for up to 50 emitters. It makes no persistent edits. Visibility depends on the emitter setup and Studio rendering.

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

**Edit replaces the complete sequence with a constant.** Use Tune to keep a Size curve. Empty input and script Source are excluded. Preview counts reflect readable values and parsing. Studio can still reject or clamp writes. The final status counts property writes, so one VFX setup may produce several writes per object. Successful assignments share one Undo recording per action. A partial failure keeps successful assignments. Presets and transient particle playback are outside Undo.

## Development

Run `lua tests/smoke.lua` from the repository root with Lua 5.3+ or use `texlua tests/smoke.lua`. The suite runs the actual plugin source with lightweight Studio doubles. See [testing notes](docs/TESTING.md) for real-engine checks.

[Contributing](CONTRIBUTING.md) · [Roadmap](docs/ROADMAP.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)

Workflow inspiration: [VFX Forge](https://github.com/vfx-forge/skills). This independent plugin uses native Studio APIs and requires no Forge installation or remote service.
