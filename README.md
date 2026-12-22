<img src="assets/icon.svg" width="64" height="64" alt="">

# Desktop Jungle

A Mac menu bar app that makes neglected desktop files look overgrown: dust after
about a week, moss after a month, full jungle after three months. Open, move or
delete a file and it blooms and clears. Purely visual: it draws a click-through
layer over the desktop and never changes your files.

## Current state

It draws **plain colored squares** where the plants will go. Finding the icons
and keeping up with them works, including with Desktop Stacks.

```sh
./scripts/build-app.sh
open "build/Desktop Jungle.app"
swift test
```

A 🌿 appears in the menu bar. Allow **Accessibility** and **Desktop folder**
access when asked.

| Drawn                          | Meaning                                       |
| ------------------------------ | --------------------------------------------- |
| white outline                  | fresh file                                    |
| tan / light green / dark green | dust / moss / jungle                          |
| pink "bloom!"                  | an overgrown file was opened, moved or deleted |
| red dashed "?"                 | a Stack whose files couldn't be worked out    |

Disks and servers get nothing.

## How it works

- **Icon positions** come from Finder's accessibility tree, which gives exact
  frames and file URLs. Without that permission it falls back to a Finder script,
  which only works while Stacks are off. With Stacks on it draws nothing instead.
- **Stacks** are drawn at the stage of the most neglected file inside. Finder
  doesn't list a stack's files, so they are sorted by kind using macOS's own
  rules and translated names. When stacks are grouped by date or tag and there is
  more than one, the files can't be told apart and the stack shows "?".
- **Age** counts from when a file was last modified, added to the Desktop or
  opened. macOS doesn't record opening web links, so the app also notes
  double-clicks on desktop icons, in its own preferences.
- **Changes**: Finder sends no notification when an icon moves. The app reacts to
  desktop selection changes, mouse releases while Finder is active, folder writes
  and disks mounting, with a check every 30 seconds for anything else.

**Demo ages** in the menu fakes stages so every color appears, and **Copy debug
info** copies what the app sees. To log it as it changes:

```sh
open --stdout /tmp/jungle.txt "build/Desktop Jungle.app" --args --debug
```

## Version one scope

Three growth stages, the bloom, and an on/off switch in the menu bar. No sounds,
seasons or themes yet.
