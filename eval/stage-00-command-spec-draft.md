# Stage 00 Command Spec Draft

## Canonical local commands

Build and install:

```bash
/Users/max/Documents/Code/path-drop/scripts/build-path-drop-pad
```

Build and install into `/Applications`:

```bash
/Users/max/Documents/Code/path-drop/scripts/build-path-drop-pad --system-applications
```

Finder launcher wrapper:

```bash
/Users/max/Documents/Code/path-drop/scripts/add-to-path-drop-pad <file-or-folder>...
```

Legacy utility wrappers currently forward to these project-local scripts:

- `/Users/max/Documents/Code/utilities/scripts/build-path-drop-pad`
- `/Users/max/Documents/Code/utilities/scripts/add-to-path-drop-pad`

## Stage-zero verification checklist

1. Launch the app from `~/Applications/PathDropPad.app`.
2. Confirm the menu bar icon appears and left-click opens the panel.
3. Confirm the panel defaults to `Path Pad`.
4. Confirm right-click on the menu bar icon exposes the context menu.
5. Drag one Finder item in and verify it appears in order.
6. Test clipboard paste into `Jot Spot`.
7. Test copy in each format toggle state.
8. Test Notes export.
9. Test Finder selection ingest.
10. Test browser selected-links ingest.
