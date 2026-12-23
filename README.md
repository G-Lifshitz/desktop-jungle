<img src="assets/icon.png" width="128" height="128" alt="">

# Desktop Jungle

A Mac menu bar app that makes neglected desktop files look overgrown: dust after
about a week, moss after a month, full jungle after three months. Open, move or
delete a file and it blooms and clears. Purely visual: it draws a click-through
layer over the desktop and never changes your files.

## Install

You need macOS 13 or later, and Xcode or its command line tools
(`xcode-select --install`) with Swift 6.

```sh
git clone https://github.com/G-Lifshitz/desktop-jungle.git
cd desktop-jungle
./scripts/install.sh
```

That builds the app, puts it in Applications and opens it. A 🌿 appears in the menu
bar, and a welcome window explains the two permissions it needs:

- **Desktop folder**, to see how long files have been ignored.
- **Accessibility**, to see where each icon is.

It has no network code: nothing leaves your Mac.

### From a disk image

`./scripts/make-dmg.sh` makes one that runs on Apple silicon and Intel. It isn't
notarized by Apple, so macOS blocks it the first time it's opened on another Mac.
To allow it, open **System Settings > Privacy & Security**, scroll down and click
**Open Anyway**.

### Uninstall

Turn off **Open at Login** in the 🌿 menu, quit, and move the app to the Trash.

## Using it

The menu has three art styles (Botanical, Paper Cut, Pixel), a switch for the
squirrels that live in jungle files, and an on/off switch. Disks and servers get
nothing. **Pretend Everything Is Old** shows every stage on a tidy desktop.

## How it works

- **Icon positions** come from Finder's accessibility tree, which gives exact
  frames and file URLs. Without that permission it falls back to a Finder script,
  which only works while Stacks are off. With Stacks on it draws nothing instead.
- **Stacks** are drawn at the stage of the most neglected file inside. Finder
  doesn't list a stack's files, so they are sorted by kind using macOS's own
  rules and translated names. When stacks are grouped by date or tag and there is
  more than one, the files can't be told apart and nothing grows on them.
- **Age** counts from when a file was last modified, added to the Desktop or
  opened. macOS doesn't record opening web links, so the app also notes
  double-clicks on desktop icons, in its own preferences.
- **Changes**: Finder sends no notification when an icon moves. The app reacts to
  desktop selection changes, mouse releases while Finder is active, folder writes
  and disks mounting, with a check every 30 seconds for anything else.

- **Art** is drawn in code. `Plant` decides once per file where everything grows,
  from the file's name and its icon's outline; `PlantPainter` draws it at a given
  age and style. Finished pictures are kept, so nothing is redrawn unless a plant
  changes or something is animating.
- **Squirrels** peek out every 3 to 8 minutes, only where the desktop is visible,
  and not in Low Power Mode or with Reduce Motion on.

## Development

```sh
./scripts/build-app.sh   # makes build/Desktop Jungle.app
swift test
./scripts/make-icon.sh   # redraws the app icon with the app's own art
```

To log what the app sees, and speed things up for testing:

```sh
open --stdout /tmp/jungle.txt "build/Desktop Jungle.app" --args --debug -pretendOld YES -squirrelSeconds 10
```

To get a picture of all the art without running the app:

```sh
JUNGLE_SHEET=/tmp/sheet.png swift test --filter testContactSheet
```

## Version one scope

Three growth stages, the bloom, three art styles, squirrels, and an on/off switch
in the menu bar. No sounds or seasons yet.

## License

[MIT](LICENSE)
