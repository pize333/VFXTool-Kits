# Contributing

Thanks for considering a contribution to VFXToolKits.

## Before opening a pull request

1.  Open an issue describing the problem or proposed feature.
2.  Keep changes focused and explain the workflow they improve.
3.  Do not add hidden-property access, security bypasses, credential
    collection, or network behavior without an explicit design
    discussion.
4.  Preserve Undo/Redo support for every action that changes the
    DataModel.
5.  Update the README when user-facing behavior changes.

## Code expectations

-   Prefer clear, descriptive names.
-   Keep plugin UI and property mutation logic easy to follow.
-   Use `pcall` around property access that can fail for different
    Instance classes.
-   Do not assume a property is writable just because it can be read.
-   Avoid changing textures or colors in VFX helpers unless the feature
    explicitly requires it.
-   Include a manual test plan in pull requests.

Run `lua tests/smoke.lua` and include results from the [Studio checklist](docs/TESTING.md).
