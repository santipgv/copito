# Copito ❄︎

Snow on your Mac desktop. It lives in the menu bar, with no Dock icon, and uses very little memory and battery.

**[Download the latest version](https://github.com/santipgv/copito/releases/latest)** · [Install](#install) · [Español](README.es.md)

## What it does

- **Falling snow** in three depths, with soft gusts of wind.
- **Snow settles** on top of windows and desktop widgets, follows rounded corners and slides off when you move a window. Close a window and its snow falls.
- **Ground snow** builds up along the bottom of the screen and on the Dock. When it fills up, a snowplow pushes it into snowballs that pile up in the bottom-left corner.
- **Frost** creeps into the screen corners while it snows; wipe it with the pointer. **Icicles** grow under the menu bar and on windows; touch one and it snaps.
- **The pointer blows the snow:** move fast to kick up flakes, move slowly along the ground to leave a trail.
- **Christmas visitors:** Santa, the Three Kings with their star, elves walking on windows, shooting stars on the Geminid nights.
- **Sounds** for all of the above (can be turned off).

## Playing with it (no menus needed)

| Gesture | Result |
|---|---|
| Drag a snowball and let go gently | Starts a snowman. Drop a second and a third ball on top to finish it. |
| Drag a snowball and throw it | It splats against your windows. |
| Double-click the snow along the bottom of the screen | Plants a Christmas tree. |
| Click a tree | Adds decorations: lights, baubles, candy canes, star. |
| Right-click a snowman or tree | An elf comes to melt the snowman or chop the tree and drag it away. |
| Click the snow greeting | A Christmas surprise. |

A short welcome tour explains this the first time Copito opens. It can be replayed from the menu.

## Copito's Nightly Mischief

Copito, the app's mascot, is a little white gorilla in a Santa hat, inspired by Snowflake (Copito de Nieve), the albino gorilla of Barcelona Zoo. Every night of the season he gets up to some mischief that you find in the morning. If the Mac was off or asleep, he does it the next time Copito starts or the screen wakes, from 5 a.m. on. Only one per day: the date is saved.

Mischief in this version (all built on existing features). The closer it gets to Christmas, the more he overdoes it:

| Mischief | What you find |
|---|---|
| Snowmen | Six or more snowmen along the bottom of the screen, plus a couple of trees. |
| Forest | Six or more Christmas trees, randomly decorated, plus a couple of snowmen. |
| Snowstorm | 25 minutes of real blizzard plus a few snowmen and trees (skipped when saving battery). |
| Message | A funny message written in snow instead of the greeting, plus snowmen and a tree. |
| Wild Night | All of the above at once (skipped when saving battery). |

Everything is placed outside the Dock so Copito and his work are always clickable. "Replay mischief" in the panel replays today's mischief in front of you.

After the mischief, Copito walks in on his knuckles and sits at the bottom of the desktop, above the icons and below your windows. Click him: he waves and shows a card with a funny line, "Who was Snowflake the gorilla?" (opens Wikipedia only if you click it) and "Undo the mischief". You can drag him elsewhere.

- Menu: "Copito's Nightly Mischief" (on/off) and "Undo Copito's Mischief". Option-click the menu for "Let Copito Make Mischief" to try it now.
- Respects every pause (calls, presentations, low battery, covered desktop) and the season.
- Never touches files, wallpaper or system settings; everything can be undone.

## Advent calendar (December 1–24)

Each day the greeting becomes "Advent · day N". Click it for that day's surprise: a Christmas reading (King James Version) or a true, heartwarming Christmas story, sometimes with a visit or a shower of stars.

## Wallpaper

Copito never changes your wallpaper on its own. If you pick one of its wallpapers in the menu, it saves the one you had, keeps a copy in `~/Library/Application Support/Copito` (so deleting the app never leaves you with a grey desktop) and gives yours back at the end of the season or with "Restore Original Wallpaper".

## Season

Copito snows from December 1 to January 6. The day after Epiphany everything thaws, snowmen melt into puddles and Copito sleeps until December 1. Trees are kept for next year. "Let It Snow Anyway" in the menu overrides this.

## Pauses

- During video calls (microphone in use) and Keynote or PowerPoint presentations, Copito hides everything and comes back 20 seconds after the call ends.
- With battery saving on: less snow on battery, and no snow below 20 %.
- No new snow when windows cover the whole desktop.

## Versions

The version lives in the `VERSION` file ([semantic versioning](https://semver.org): `MAJOR.MINOR.PATCH`).

- `build.sh` writes it into the app, with the number of commits as the build number and the commit hash, and also leaves `dist/Copito-<version>.zip`.
- The app shows it in the header of the settings panel, at the end of the snowflake menu (right-click), in "About Copito" and in the diagnostics log.
- After an update, Copito says hello with the new version once; "What's New" in the menu opens that version's release notes.
- Changes are listed in [CHANGELOG.md](CHANGELOG.md).

To publish a version:

```bash
./release.sh 1.1.0        # or: ./release.sh patch | minor | major
git push origin main --tags
```

`release.sh` checks the tree is clean, updates `VERSION`, turns the "Unreleased" section of the changelog into that version, commits, tags `v1.1.0` and builds the zip. If the GitHub CLI (`gh`) is installed, it offers to create the GitHub release with the zip attached.

## Install

You don't need to build anything.

1. Download **Copito-x.y.z.zip** from the [latest release](https://github.com/santipgv/copito/releases/latest) (under "Assets"). Don't use "Code → Download ZIP": that is the source code, not the app.
2. Unzip it and drag **Copito** into **Applications**.
3. Open it. Copito isn't signed with an Apple developer account yet, so the first time macOS says it can't verify it and offers to move it to the Bin. Click **Done**, not "Move to Bin".
4. Open **System Settings → Privacy & Security**, scroll to the bottom and click **Open Anyway** next to Copito. Confirm with your password. You only do this once.
5. In the snowflake menu, turn on **Open at Login**.

On recent macOS versions, right-click → Open no longer skips this warning; step 4 is the way.

## Build from source (developers)

`Install Copito.command` builds the app from the code, copies it to Applications and opens it. It needs Apple's command line developer tools (`xcrun`, `swiftc`); if they're missing, the script opens their installer. Equivalent in Terminal:

```bash
xcode-select --install   # once
bash build.sh            # leaves Copito.app, Copito.zip and dist/Copito-<version>.zip
```

Each GitHub release gets its zip automatically: publishing a release (tag `vX.Y.Z`) runs the "Release" workflow, which builds the app on a Mac runner and attaches `Copito-X.Y.Z.zip`.

## Why it's light

- Falling snow and gusts are animated by Core Animation on the GPU; the app does no per-frame work.
- To settle snow, Copito only reads window positions (not titles or content), a few times per second.
- Each snow pile is redrawn only when it changes.
- Everything stops when the screen sleeps, and snow pauses on battery saving, calls and presentations.
