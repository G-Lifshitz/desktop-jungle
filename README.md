<div align="center">

<img src="assets/icon.png" width="128" height="128" alt="Desktop Jungle icon: a squirrel on an overgrown folder">

# Desktop Jungle

**The files you ignore get overgrown.**

A tiny Mac menu bar app that lets nature reclaim your messy desktop.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-2f9c6b) ![Swift 6](https://img.shields.io/badge/Swift-6-e0924e) [![MIT license](https://img.shields.io/badge/license-MIT-7d7596)](LICENSE)

<img src="assets/demo.gif" width="640" alt="A desktop of overgrown files. A squirrel peeks out of one, then three files are deleted and burst into flowers.">

</div>

## What happens

| Ignored for | Your file |
|---|---|
| 🌫️ **A week** | gathers dust |
| 🌱 **A month** | grows moss |
| 🌿 **Three months** | is swallowed by jungle, and a squirrel moves in |
| 🌸 **Then you open, move or delete it** | it bursts into flowers and comes up clean |

It only draws on top of the desktop. You can click straight through the plants, and
your files are never changed.

## Pick a scenery

Open **Settings…** in the 🌿 menu. Each one dresses the whole desktop, and old files get
overgrown in its own way.

| | On your desktop | In files you ignore |
|---|---|---|
| 🌿 **Jungle** | ferns, grass and fireflies | moss, vines and a squirrel |
| 🌵 **Desert** | dunes, cacti and a tumbleweed | sand, cacti and a meerkat |
| ❄️ **Snow** | falling snow, a snowman, snow on every icon | frost, icicles, fir trees and a penguin |
| 🐠 **Ocean** | coral, bubbles and passing fish | seaweed, a reef and a crab |
| 🍂 **Seasonal** | snow in winter, blossom in spring, ocean in summer, leaves in autumn | also cherry branches and a rabbit in spring, red creeper and a squirrel in autumn |

## Pick a style

| | Dust → moss → jungle → bloom |
|---|---|
| **Botanical** | <img src="assets/style-botanical.png" width="600" alt="Botanical style"> |
| **Paper Cut** | <img src="assets/style-paper-cut.png" width="600" alt="Paper Cut style"> |
| **Pixel** | <img src="assets/style-pixel.png" width="600" alt="Pixel style"> |

## Install

You need macOS 13 or later, on Apple silicon or Intel.

1. **[Download Desktop Jungle](https://github.com/G-Lifshitz/desktop-jungle/releases/latest)**
   (the `.dmg` file), open it and drag the app into Applications.
2. Open the app. macOS will block it, because it isn't notarized by Apple.
3. Open **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.
   You only do this once.

Look for 🌿 in the menu bar.

<details>
<summary><b>Or build it yourself</b></summary>

<br>

This skips the macOS warning. You need Xcode or its command line tools
(`xcode-select --install`) with Swift 6.

```sh
git clone https://github.com/G-Lifshitz/desktop-jungle.git
cd desktop-jungle
./scripts/install.sh
```

That builds the app, puts it in Applications and opens it.

</details>

A welcome window explains the two permissions it needs:

- **Desktop folder**, to see how long files have been ignored.
- **Accessibility**, to see where each icon is.

🔒 There is no network code in the app. Nothing leaves your Mac.

<details>
<summary><b>Uninstalling</b></summary>

<br>

Turn off **Open at login** in Settings, quit, and move the app to the Trash.

</details>

## Things to try

- 🐿️ **Call a Squirrel** if you can't wait for one. They visit jungle files every 3 to 8 minutes. Other sceneries send their own animal.
- 🕰️ **Pretend Everything Is Old** to see a jungle on a tidy desktop.
- 🌸 **Preview Bloom** to make everything flower without touching a file.

All of them are in the 🌿 menu.

<details>
<summary><b>How it works</b></summary>

<br>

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
- **Moving things** only move while the desktop is visible, and not in Low Power Mode
  or with Reduce Motion on. Disks and servers get no plants.
- **Seasonal** goes by the date and your Mac's region, so July is winter in Australia.

</details>

<details>
<summary><b>Development</b></summary>

<br>

```sh
./scripts/build-app.sh   # makes build/Desktop Jungle.app
swift test
./scripts/make-icon.sh   # redraws the app icon and preview picture
./scripts/make-dmg.sh    # makes a disk image for Apple silicon and Intel
```

Log what the app sees, and speed things up for testing:

```sh
open --stdout /tmp/jungle.txt "build/Desktop Jungle.app" --args --debug -pretendOld YES -squirrelSeconds 10 -scenery ocean
```

Get a picture of all the art without running the app:

```sh
JUNGLE_SHEET=/tmp/sheet.png swift test --filter testContactSheet
```

Fill the Desktop with made-up overgrown files for a screenshot or clip, then take
them away again:

```sh
swift scripts/clip-files.swift start
swift scripts/clip-files.swift stop
```

</details>

## License

[MIT](LICENSE)
