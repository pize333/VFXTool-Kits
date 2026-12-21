# Verification

Local smoke checks exercise the UI callbacks, parsers, a mixed selection, blocked writes, unavailable history, failed finalization, presets, five VFX setups, size keypoints and duplicate targets. Mock settings use an in-memory value. The test harness does not reproduce Roblox permissions, serialization, graphics, exact typography or Undo behavior.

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
