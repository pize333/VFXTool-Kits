# Verification

Local smoke checks exercise the UI callbacks, parsers, a mixed selection, blocked writes, unavailable history, failed finalization, presets, five VFX setups, size keypoints and duplicate targets. Mock settings use an in-memory value. The test harness does not reproduce Roblox permissions, serialization, graphics, exact typography or Undo behavior.

## Studio checks before release

- [ ] Install locally, open and close via toolbar, then resize to 320 × 420. Scroll to the last control in each tab.
- [ ] Run examples/StudioDemo.lua in the Command Bar. Frame the three emitters with F. Take a viewport capture with Tune open and the three particle colors in view.
- [ ] Select the model and one nested emitter. Include descendants in Tune. Emit once should report three targets. Scale Size and compare key times and envelopes in Properties.
- [ ] Select the three Shell parts. Enter Transparency and 0.35. Capture the Edit preview, apply once and verify one Undo restores 0.72. Redo should restore 0.35.
- [ ] Select emitters and use Particle Burst. Verify Rate is zero, then preview. Undo and check that Rate returns to 36. Confirm textures and colors survived.
- [ ] Save a preset, restart Studio, load it without applying and delete it. Check the Output window for errors.
- [ ] Replace the rendered preview in the README only after obtaining genuine screenshots. Crop account details out of the frame.
