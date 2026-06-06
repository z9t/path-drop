# Stage 00 Product Intent

## Working purpose

Path Drop Pad is a small macOS agent-helper utility for collecting context from the desktop and browser, then exporting that context in one clean handoff.

The handoff should combine:

- ordered file and folder paths
- short drafted text or dictated notes
- optional numbered references inside the note, such as `[[1]]`

The app is not primarily a file manager, note-taking app, or browser extension. It is a context assembly tool.

## Core user flow

1. Gather source material quickly:
   - drag Finder items in
   - add the current Finder selection
   - pull web links from the current page or clipboard
2. Add a short note, prompt, or dictated instruction.
3. Export once:
   - copy in the chosen format
   - or save into Notes

## Product principles

- Fast over feature-rich.
- Minimal words in the UI; rely on icons, hover help, and obvious structure.
- Menu bar first.
- The app should feel lightweight enough to leave running all day.
- It should work well during multitasking across multiple displays.

## Core surfaces to protect

- `Path Pad`: the place for collected paths and links.
- `Jot Spot`: the place for drafting text.
- Format toggle: one active copy mode at a time, not multiple competing copy affordances.
- One-click export feedback: successful actions should confirm briefly without stealing focus.

## Non-goals for now

- Full browser extension architecture
- Long-form notes management
- Rich document authoring
- Sync or cloud account features
- Deep Finder replacement behaviors
