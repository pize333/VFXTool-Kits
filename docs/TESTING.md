# Verification

Local smoke checks exercise the UI callbacks, parsers, a mixed selection, blocked writes, unavailable history, failed finalization, presets, five VFX setups, size keypoints and duplicate targets. Mock settings use an in-memory value. The test harness does not reproduce Roblox permissions, serialization, graphics, exact typography or Undo behavior.

## 0.8 verification

Native, in Studio (Place7, unpublished, temporary instances removed afterwards, place not saved):

- VFXRuntime 0.8 ran as a ModuleScript in Edit. `spawn` with a Folder template created an anchored, non-colliding host Part at the requested position. The timed light was on at 0.15 s and off at 0.6 s, and the host was destroyed before 1.4 s. `emit("FXTest08/Group")` resolved the short path. `stop` before a 0.3 s EmitDelay kept the light off, and a later `emit` still played. A Model with a HumanoidRootPart was used as the position.
- In Play, a client script spawned the template at the local character's HumanoidRootPart. The light turned on, the copy was cleaned up after 1.14 s, and 20 simultaneous spawns were all removed within 2 s. Output showed no errors from VFXRuntime (only messages from unrelated installed plugins).
- Studio compiled the full 0.8 plugin source (111,801 bytes, fetched from this branch) and VFXRuntime inside uncalled functions without errors. Not strict type analysis.
- A Folder template with a ParticleEmitter, an Attachment and a PointLight spawned with all three parented to the host Part. In Play, a client capture showed the particles and the light on the floor around the spawn point.
- `formatValue` produced editor text for real NumberSequence with envelope, ColorSequence, NumberRange, Vector2/3, EnumItem, boolean, BrickColor, UDim2 and an out-of-range Color3 (clamped). Color3:Lerp sampling gave #800080 between red and blue.

Simulated (Lua 5.4, `tests/smoke.lua`): value round trips, current/mixed value hint, Use current, Enter to apply, gradient and curve loading, VFXRuntime upgrade with backup rename in one recording, repeated install, toolbar Emit FX with no selection, plugin action toggle, last-tab persistence, runtime string paths, stop and spawn cleanup.

Native, installed plugin (published test place, temporary Part removed afterwards, place not saved or published). Real mouse clicks and the real Enter key were sent to the widgets:

- The plugin loaded with no VFXToolKits errors in Output. The dock showed the segmented Create / Playback / Tools track, the accent underline on the active tab, Builder Sans text and the current-value line in Edit.
- VFX bar: **Emit** created one preview copy beside the selected emitter, and **Stop** removed it. The separate Emit window no longer exists.
- **From selection** with only the Part selected loaded the emitter inside it: #FF0000, #800080, #0000FF.
- Resize: with the factor 2 in the field, the real Enter key applied it (Size 0.5, 2, 0 became 1, 4, 0) and one Undo restored it. An empty field with Enter showed the range warning and changed nothing.
- Found and fixed afterwards: the bar's Close button was clipped at 500 px, and Properties said "1 effects". The narrower buttons and the singular label are covered by the smoke test, not yet seen in Studio.

Viewport overlay (after the checks above): a probe ScreenGui in CoreGui was created and read back natively in Edit (CoreGui readable, `RunService:IsEdit()` true, AbsolutePosition correct). The Studio MCP capture shows only the 3D scene and its mouse tool cannot click the Edit viewport, so the overlay windows, dragging and click-through to the selection are simulated only (smoke test: one ScreenGui per window, first-run card, toggle, drag with clamping and saved position).

After a Studio restart the overlay build loaded with no VFXToolKits errors. Natively, read by script in Edit: all eight ScreenGuis (Main, quick bar, Emit · timing, Emit Code, Resize, Retime, Color, How it works) exist in CoreGui; with all of them open, no label or button reported `TextFits = false`; selecting a Part with a disabled emitter showed "1 effect · 0 enabled" in the Emit window and "1 selected / Part" in the panel. Two bugs found and fixed afterwards (smoke-tested, not yet seen in Studio): the bar, Emit Code and Color were placed below the bottom edge because the viewport was still settling at load, and a window opened other than from the bar could show a stale selection.

Checked by the user in Studio, with real mouse input, on the build after those fixes (screenshots in the PR conversation): the panel, quick bar and Emit · timing window draw over the 3D scene with no clipped text; the Emit window was dragged by its title bar (12,12 → 27,13, read back by script); with a Part selected, **Emit** on the quick bar scheduled the preview, the particles appeared under the Part and the Part stayed selected; Apply timing with Duration 1 wrote `EmitDuration = 1`. The same build showed the main panel only 408 px tall (height fixed at load), fixed afterwards and smoke-tested only.

Then, at the user's request, the tool windows were stripped of explanatory text (How it works card and Enable/Disable removed, Timing 250×156, Resize/Retime 248×148, Color 250×214, Code 400×150, bar one row 46 px, warnings as a pill above the window, 17 hint lines removed from the panel). Smoke-tested, including a check that no tool window holds a label longer than 12 characters; not yet seen in Studio.

After a restart with the bare build, read by script in Studio (viewport 1490×801): all seven windows inside the viewport (Main 372×748, bar 469×46, Timing 250×184, Code 400×178, Resize and Retime 248×176, Color 250×242), no label or button with `TextFits = false`, no child extending past its window, no VFXToolKits errors in Output. The same check showed Code (y 611–789) overlapping the bar (y 743); Code now opens above the bar and Resize/Retime sit next to the narrower Timing window. That last placement change is smoke-tested and drawn in `docs/overlay.png`, not yet seen in Studio.

`docs/overlay.png` is rendered from the plugin's control tree in the smoke-test mocks at the default positions (the MCP capture cannot see CoreGui). It is not a Studio screenshot.

Not verified natively: plugin actions and shortcut binding, the Install/Upgrade module flow, and text fit at 320 and 530 px. The Studio MCP key tool does not type characters into plugin TextBoxes, so the factor was set by script before the real Enter key.

## 0.7 verification

- Studio compiled the plugin inside an uncalled function. A separate test ran VFXRuntime with a detached Folder in place of Workspace. The beam started first, the emitter started after 0.3 seconds and ran for 0.55 seconds. Both stopped and the existing light remained enabled.
- Offline tests covered six tool roots, the launcher, mixed settings, invalid input, attribute clearing, cleanup, timing, resizing, retiming, color edits and snippet selection.
- Pending native checks include docking, restoring a layout, slider drag at different DPI, module migration, copy and paste, preview cleanup and Undo. Studio denied plugin authoring permission on the test place. Images are simulated.

## 0.6 verification

- Studio compiled the plugin and all twelve Rock source files inside uncalled functions. This is a syntax check, not strict type analysis.
- The Library and Shapes logic built 14 templates and 26 MeshParts without block fallback in Studio. Temporary meshes were destroyed. In a separate check, the real preset resolver and AtPlayer used a test character and a recording function instead of playing the effects. All 17 presets reached their expected families with valid vectors.
- Offline tests exercised installer callbacks with doubles, repeated installation and all generated snippets. Packaged XML source was compared against the archive.
- Still needed in a test place: native installation and Undo, local character playback, terrain and wall hits, cleanup and performance, multiplayer behavior, optional FBX import and showroom. No published place was modified.

## 0.5 verification

- Offline Lua checks cover all themes, language switching, notifications, short and standalone snippets, module installation with doubles, repeated calls, conflicting names, protected emitters, duplicate review, changed plans and Undo recording boundaries.
- Roblox Studio compiled the plugin source without starting the plugin. The optimizer was exercised on detached objects. Two matching pairs were found and the proposed rate went from 190 to 70/s. A changed size invalidated the review.
- The runtime ran on temporary instances in Studio with a detached Folder substituted for Workspace. Overlapping light flashes extended correctly and the final state was restored.
- Pending native tests include loading the dock, copying text, installing the bundled module, native Undo, restarting Studio and verifying the generated LocalScript in Play. The Studio MCP plugin API permission was unavailable. Images are simulated.

## Studio checks before release

- [ ] Install locally, open and close via toolbar, then resize to 320 × 420. Scroll to the last control in each tab.
- [ ] Run examples/StudioDemo.lua in the Command Bar. Frame the three emitters with F. Take a viewport capture with Tune open and the three particle colors in view.
- [ ] Select the model and one nested emitter. Include descendants in Tune. Emit once should report three targets. Scale Size and compare key times and envelopes in Properties.
- [ ] Select the three Shell parts. Enter Transparency and 0.35. Capture the Edit preview, apply once and verify one Undo restores 0.72. Redo should restore 0.35.
- [ ] Select emitters and use Particle Burst. Verify Rate is zero, then preview. Undo and check that Rate returns to 36. Confirm textures and colors survived.
- [ ] Save a preset, restart Studio, load it without applying and delete it. Check the Output window for errors.
- [ ] Replace the rendered preview in the README only after obtaining genuine screenshots. Crop account details out of the frame.
- [ ] Apply a three-color gradient and a pulse curve. Confirm review alone does not edit the emitter, then inspect key times and Undo.
- [ ] Test Paste look and Paste motion independently across two emitters with different textures, rates and enabled states.
- [ ] Check burst limits, custom scale and switching accents. Reopen Studio to verify the last accent and saved presets.

## 0.4 native checks pending

- Test widths of 320 and 390 px. Scroll to all Lab controls. Enter six lines, save a slot, reopen Studio and reload it. Check older Presets too.
- Select a model and one of its emitters. Include descendants in Lab and review Sparks. Check every target appears once per changed field. Edit Rate in Properties before Apply and verify the stale review is rejected.
- Apply a fresh review. Undo and redo once. Repeat with Beam, Trail and PointLight. Verify textures and attachment references stay intact.
- Try Flicker and Reverse. Check key times and envelopes in Studio. Confirm a transparency band outside 0–1 is refused.
- With enabled rates 60 and 30, a disabled rate 60 and a budget of 45, expect 30, 15 and 60. Undo once. Inspect Output for errors.
