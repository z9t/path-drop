# Stage 00 Current Frictions

## Known broken or unreliable

### Notes export

- Current behavior: Notes opens, but note creation does not reliably land.
- This is the first bug to fix next session.

### Menu bar shell regressions

- Recent AppKit status-item changes fixed some behavior but also introduced regressions such as stray windows or missing icon states during iteration.
- The menu bar launch state needs a minimal smoke check after each structural change.

### Finder and browser ingestion permissions

- Finder-selection ingestion is scaffolded but may fail if Automation permission is not granted.
- Browser selected-links ingestion is scaffolded but depends on frontmost-browser detection and Automation/script execution permission.

## Known UX tensions

### Panel density

- The app benefits from compact controls, but over-compressing the header or adding duplicated panels makes it harder to parse.
- Path Pad and Jot Spot should feel distinct, not mirrored versions of each other.

### Multi-display behavior

- The panel following the user across displays can be helpful during collection.
- It can also become awkward when trying to recover or reposition it after moving between screens.

### Dictation feedback

- The visual treatment is close to acceptable now.
- The toggle/off behavior still needs verification against macOS dictation behavior.

## Implementation debt

- The app still contains rapid-iteration UI code from the prototype phase.
- The utility and project boundary was only just separated; stale references may still exist in wrappers and docs.
- There is not yet a proper automated smoke/eval pass for menu bar launch, Notes export, Finder selection, and copy flows.
