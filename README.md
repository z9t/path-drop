# Path Drop Pad

Small macOS menu bar utility for collecting Finder paths, browser links, and short drafted notes for AI/agent handoff.

## Start Here

- `plans/stage-00-product-intent.md` - what the app is for
- `plans/stage-00-current-frictions.md` - known problems and awkward edges
- `plans/stage-01-target-shape.md` - near-term destination
- `eval/stage-00-command-spec-draft.md` - current command and verification surface

## What it does

- runs as a menu bar utility, with a larger studio window available
- accepts dropped files and folders from Finder
- stores POSIX paths in the order dropped
- keeps a draft text area for notes, quotes, or prompt snippets
- persists the current list between launches
- copies one combined export containing paths plus text
- creates a new Apple Note containing the combined draft
- supports reference tokens like `[[1]]` in draft text, which export as numbered references

## Install from GitHub

Download the latest release:

https://github.com/z9t/path-drop/releases/latest

Use the `PathDropPad.app.zip` asset, unzip it, and move `PathDropPad.app` to `~/Applications` or `/Applications`.

## Run

After installing:

```bash
open ~/Applications/PathDropPad.app
```

If you installed it system-wide:

```bash
open /Applications/PathDropPad.app
```

PathDropPad runs as a menu bar app. Click the menu bar icon to open the compact panel. Right-click the icon for the context menu, including `Open Studio` and `Quit Path Drop Pad`.

## Usage

1. Open PathDropPad from `~/Applications` or `/Applications`.
2. Drop files or folders into the `Path Pad` panel, or launch it with paths:

   ```bash
   open -a ~/Applications/PathDropPad.app /path/to/file /path/to/folder
   ```

3. Switch to `Jot Spot` to write the note or prompt text that should travel with the paths.
4. Use `[[1]]`, `[[2]]`, and similar reference codes in the draft to refer to collected paths.
5. Choose a copy format, then use the clipboard button to copy the combined export.
6. Use the Notes button to create an Apple Notes draft from the current paths and text.
7. Use the clear buttons to remove individual paths, all paths, the draft text, or everything.

The app persists the current path list and draft text between launches.

## Finder launcher

The included helper script opens the installed app with file or folder paths:

```bash
/Users/max/Documents/Code/path-drop/scripts/add-to-path-drop-pad /path/to/file /path/to/folder
```

It looks for the app in `/Applications/PathDropPad.app` first, then `~/Applications/PathDropPad.app`.

## Copy Formats

`Copy As…` currently supports:

- `Plain Text`
- `Markdown`
- `Reddit Markdown`

Behavior:

- `Plain Text` keeps plain numbered references and also places rich HTML on the clipboard when available.
- `Markdown` emits inline Markdown links in the references list.
- `Reddit Markdown` avoids inline link formatting and emits plain numbered URL references suitable for Reddit-style markdown destinations.

## Build and install

```bash
/Users/max/Documents/Code/path-drop/scripts/build-path-drop-pad
```

This creates and installs:

- `~/Applications/PathDropPad.app`

The app is self-contained: it is a plain macOS `.app` bundle built from the Swift files in this repo and links only against macOS system frameworks.

For a system-wide install into `/Applications`:

```bash
/Users/max/Documents/Code/path-drop/scripts/build-path-drop-pad --system-applications
```

To build without installing:

```bash
/Users/max/Documents/Code/path-drop/scripts/build-path-drop-pad --no-install
```

## GitHub release and auto-update

PathDropPad checks GitHub Releases on launch. If the latest release tag is newer than the app's `CFBundleShortVersionString`, it downloads `PathDropPad.app.zip`, verifies the `.sha256` asset when one is present, replaces the current app bundle, and relaunches.

The default update feed is:

```text
https://api.github.com/repos/z9t/path-drop/releases/latest
```

For a different GitHub repository, build with:

```bash
PDP_GITHUB_REPOSITORY=owner/repo /Users/max/Documents/Code/path-drop/scripts/package-release
```

The GitHub Actions release workflow sets this automatically to the real `${{ github.repository }}` value when building from GitHub.

To publish a release:

```bash
cd /Users/max/Documents/Code/path-drop
git init
git add .
git commit -m "Prepare PathDropPad release"
gh repo create z9t/path-drop --source . --public --push
git tag v0.2.1
git push origin v0.2.1
```

Pushing the tag creates a GitHub release containing:

- `PathDropPad.app.zip`
- `PathDropPad.app.zip.sha256`
- `PathDropPad-v0.2.1-macos-arm64.zip`
- `PathDropPad-v0.2.1-macos-arm64.zip.sha256`

Local release packaging:

```bash
/Users/max/Documents/Code/path-drop/scripts/package-release
```

Verification:

```bash
/Users/max/Documents/Code/path-drop/scripts/smoke-test
```

## Optional Quick Action launcher

If you want a Finder Quick Action that just opens the app:

1. Open `Automator`
2. Create a new `Quick Action`
3. Set:
   - `Workflow receives current`: `no input`
   - `in`: `Finder`
4. Add `Run AppleScript`
5. Paste the contents of [open-path-drop-pad.applescript](/Users/max/Documents/Code/path-drop/open-path-drop-pad.applescript)
6. Save it as `Open Path Drop Pad`

That Quick Action only launches the app. The drag-and-drop and export behavior lives in the app itself.

## Finder “Add to Path Drop Pad”

This repo also includes a thin launcher script:

- [scripts/add-to-path-drop-pad](/Users/max/Documents/Code/path-drop/scripts/add-to-path-drop-pad)

It opens `PathDropPad.app` with the selected Finder items so they are appended into the app and the window comes to the front.

## Tabs

- `Path Pad` — collect paths and links
- `Jot Spot` — write the note that travels with them

Both tabs include a mic button for lightweight macOS dictation handoff.

The menu bar icon changes with the app state:

- empty collection → paperclip
- collected paths → linked icon
- draft tab active → note icon

## Reference Codes

Inside the draft tab, use tokens like:

- `[[1]]`
- `[[2]]`
- `[[3]]`

These refer to the numbered path entries in the `Paths` tab.

Exports behave like this:

- plain text: tokens become `[1]`, `[2]`, etc. with numbered references appended below
- rich HTML / Notes: tokens become linked superscript references with the numbered path list below

## Notes

- The Notes export creates a new note in the default Notes account's `Notes` folder.
- The app preserves duplicates because order matters and the same path may be intentionally added twice.
- Copy and Notes export both combine the current paths and the draft text into one payload.

## Current status

- The app is close to the intended product shape.
- The main known unresolved issue is Notes export reliability.
- Finder selection and browser selected-links ingestion are scaffolded but still permission-sensitive.
