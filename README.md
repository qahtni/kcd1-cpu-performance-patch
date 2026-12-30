# CPU Performance Patch

A small plugin for **Kingdom Come: Deliverance** (the first game) that removes wasted processor work: far sun shadows that are redrawn far more often than needed, checks that the game repeats in every frame although nothing has changed, sound files that are unpacked again and again, and slow reads from graphics memory. Windows, Steam Deck and Linux. No game file is changed.

**This is a beta (BETA 2).** It was measured with recorded rides through Rattay and the country around it and with long flights over the whole map, but it has only been played normally for a short time so far. If you see a problem, please open an issue and attach `Bin\Win64\KCDPerf.log`.

## What it does

In towns the game is held back by the processor, not the graphics card: one thread prepares every draw call, and a large share of them are for shadows that are far away.

**1. Far shadows (on by default).** The sun's shadows are drawn in rings around you ("cascades"). The game redraws the two outer rings, everything further than about 27 m, together on every second frame: one frame is cheap, the next one is expensive. With the patch the outer rings are redrawn every 8th and every 16th frame, never both in the same frame, and at once when you move or turn far enough to need it. Shadows closer than about 27 m are redrawn exactly as often as before.

**2. Keep textures loaded (off by default).** On almost every texture load the game searches its whole list of loaded textures for one to throw out, and that search never finds anything it can use. `KeepTextures = 1` skips the search. Textures then stay loaded until the game's own memory limit steps in, so the game uses about 3 GB more video memory. Flying over the whole map for 25 minutes at 1080p it went up to 7.2 GB in total within six minutes and stayed there (4.2 GB without this part); at 4K it stayed at 8.8 GB. For cards with 8 GB or more; 8 GB is tight at 1080p and not enough at 4K. The installer asks when the card has 8 GB or more; on the Steam Deck it stays off.

**3. Own cores (off by default).** The two threads that decide the fps often share a processor core with a helper thread, which slows them down. `OwnCores = 1` gives each of the two a core of its own. Worth trying on processors with 8 or more cores (6 to 12 % more fps on two Ryzen 7 where the processor is the limit); with 6 cores it is not measured properly yet. Below 6 cores, or on cores that run only one thread each, it switches itself off, because there is nothing to spare there. Leave it off if a recorder or another busy program runs next to the game. Not tested yet on Intel processors with two kinds of cores and on Ryzen processors with two core groups.

**4. Fewer repeated checks (on by default).** Three things the game does in every frame, now at a steady pace: deciding which textures to load next (`TextureChecks`), updating far marks on the compass (`CompassMarks`), and looking for the thing or person under the crosshair (`CrosshairCheck`, at most about 80 times a second). The more fps you have, the more this saves.

**5. No file waits (on by default).** With the free HD Sound Pack DLC, the game unpacks a whole 43 or 71 MB sound file for almost every sound it loads, and until that is done nothing else in the game can open a file. When the picture needs one at that moment, it stands still: up to 0.15 seconds in my rides, with or without BETA 1. `NoFileWaits = 1` lets the others go on and keeps the unpacked file for a minute, so it is not unpacked again for the next sound. That needs about 115 MB of memory.

**6. No slow reads (on by default).** For every object it draws, the game reads three numbers back from graphics memory that it has just written there. Under Proton (Steam Deck, Linux) such a read is slow. `NoSlowReads = 1` takes the same numbers from normal memory: up to 2 % more fps on my Linux PC. The picture is exactly the same. On Windows with an NVIDIA card there is nothing to gain, because the driver uses normal memory anyway; Windows with an AMD card is not tested.

How it works in detail: [HOW-IT-WORKS.md](HOW-IT-WORKS.md).

## Measured

The same recorded rides each time. For these numbers all quality settings and the three distance sliders are at their maximum, and the picture is drawn at 640x360, so that only the processor counts:

| Machine | Ride | Game | BETA 2 | with Own cores | all parts on |
|---|---|---|---|---|---|
| Windows, Ryzen 7 5800X3D + RTX 4070 | through Rattay | 90 fps | 112 fps (+24 %) | 126 fps (+40 %) | 138 fps (+53 %) |
|  | long ride to Rattay | 131 fps | 166 fps (+27 %) | 177 fps (+35 %) | 186 fps (+42 %) |
| Linux (Bazzite, Proton), Ryzen 7 5700X + RX 9070 XT | through Rattay | 67 fps | 82 fps (+23 %) | 87 fps (+31 %) | 93 fps (+39 %) |
|  | long ride to Rattay | 92 fps | 118 fps (+28 %) | 125 fps (+36 %) | 130 fps (+41 %) |

Both PCs ran the same save, the same settings and the same mods. "All parts on" = `OwnCores = 1` and `KeepTextures = 1`. Measured again on 30 December, two days later, with the game's own frame counter: +23 % and +25 % on Windows, +21 % and +29 % on Linux with the standard settings.

At everyday settings on the long ride (Windows, 1080p with DLSS Performance): 163 -> 194 fps (+19 %).

BETA 1 without DLSS, at 1080p with the Very High preset on the Windows PC: 90 fps, 112 fps with the shadow part, 119 fps with `KeepTextures = 1` too. Where the graphics card is the limit, the gain is small.

**Short stalls the first time in an area** come from the game, not from the patch: while the graphics driver builds the shaders for the first time (after a driver or game update, or in a new place), single frames took up to 0.12 seconds with the patch switched off. They are gone the next time.

**What you may notice:** far marks on the compass move in small steps. The far shadows follow the sun and moving things in steps of 8 or 16 frames. Shadows of people and animals further than about 27 m away can move a little less smoothly. `FarShadowFrames = 2,4,16` in `KCDPerf.ini` is gentler and about 3 % slower.

## Download

`CPUPerformancePatch-BETA-2.7z` from the Releases page. It contains:

- `install/KCDPerf.asi`: the patch. When the game starts it finds the code it changes in `WHGame.dll` and changes it in memory only.
- `install/KCDPerf.ini`: the settings, a text file with explanations.
- `install/version.dll`: [Ultimate ASI Loader](https://github.com/ThirteenAG/Ultimate-ASI-Loader) 10.0.2 by ThirteenAG (MIT license, included). It loads `.asi` plugins. On Windows the installer also copies it as `dinput8.dll`, for PCs where `version.dll` alone does not load.
- Installers and uninstallers for Windows and Steam Deck / Linux. They are plain text: open them in a text editor to see exactly what they do.

## Requirements

- Kingdom Come: Deliverance, Steam version 1.9.8. On another version, every part that does not find the code it knows stays off and says so in the log.
- Windows: nothing else.
- Steam Deck / Linux: Proton must load `version.dll` from the game folder: `WINEDLLOVERRIDES="version=n,b"`. The installer sets this for you.

## Install

- **Windows:** extract the archive anywhere and double-click **Install-Windows.bat**. It finds Steam, GOG and Epic copies of the game (the mod is not tested on GOG and Epic); if it can't, drag the game folder onto it. If the graphics card has 8 GB or more it asks about part 2 (Y or N).
- **Steam Deck / Linux:** extract the archive, exit Steam, open a terminal in the extracted folder and run `bash Install-Linux-SteamDeck.sh`. It copies the files and sets the launch option and the Proton prefix override. For a copy in Heroic or Lutris it tells you the one setting to enter there yourself: the environment variable `WINEDLLOVERRIDES` with the value `version=n,b`. If the graphics card has 8 GB or more it asks about part 2, except on the Steam Deck.
- **By hand:** copy `install\KCDPerf.asi`, `install\KCDPerf.ini` and `install\version.dll` into `Bin\Win64`, on Epic `Bin\Win64MasterMasterEpicPGO` (the folder with `KingdomCome.exe`). Windows only: copy `version.dll` a second time as `dinput8.dll`. Steam Deck / Linux only: set the launch options to `WINEDLLOVERRIDES="version=n,b" %command%`.

- **Coming from BETA 1:** install over it. Your `KCDPerf.ini` is kept, and the new settings use the standard values from the table below. To get the new file with their explanations, delete the old one first.

After starting the game, `Bin\Win64\KCDPerf.log` has a line that starts with `settings: FarShadows on, FarShadowFrames 2,8,16` and names every setting. The full instructions are in `README.txt` inside the archive.

## Settings

`Bin\Win64\KCDPerf.ini`, read when the game starts:

| Line | Meaning |
|---|---|
| `FarShadows = 1` | far shadow patch on (`0` = off, like the game) |
| `FarShadowFrames = 2,8,16` | redraw shadow rings 2, 3 and 4 every 2nd, 8th and 16th frame (the game: `2,2,2`) |
| `KeepTextures = 0` | texture search like the game (`1` = skip it, about 3 GB more video memory) |
| `OwnCores = 0` | cores shared like in the game (`1` = one core each for the two busiest threads) |
| `TextureChecks = 1` | texture loading order checked at a steady pace (`0` = every frame, like the game) |
| `CompassMarks = 1` | far compass marks updated less often (`0` = like the game) |
| `CrosshairCheck = 1` | crosshair search at most about 80 times a second (`0` = every frame, like the game) |
| `NoFileWaits = 1` | no freezes while a big sound file is unpacked (`0` = like the game) |
| `NoSlowReads = 1` | object positions read from normal memory instead of graphics memory (`0` = like the game) |

The file explains each one. Everything off, same as the game: all of them at `0` except `FarShadowFrames`. Without the file the plugin uses the values in the table. The first names of these settings (`smart`, `stagger`, `trim`) still work in an older `KCDPerf.ini`.

## The HD Sound Pack (free DLC)

BETA 1 advised turning this DLC off on Steam Deck and Linux. `NoFileWaits` ended these freezes on my Windows PC (10 laps through Rattay). On Linux it is the same code, but not measured in a ride with the DLC yet. If the game still stops for a moment now and then, turn the DLC off: Steam > right-click the game > Properties > DLC > untick HD Sound Pack.

## Uninstall

`CPUPerformancePatch-Uninstall.bat` (Windows) or `bash CPUPerformancePatch-Uninstall.sh` (Steam Deck / Linux, Steam closed) in the game folder, or the uninstallers in the extracted archive. By hand: delete `KCDPerf.asi`, `KCDPerf.ini`, `KCDPerf.log`, `version.dll` and `dinput8.dll` from `Bin\Win64` (keep the last two if you use other `.asi` mods).

## Compatibility and limits

- Made for the Steam version 1.9.8. Tested on Windows 11 and on Linux with Proton (Bazzite).
- Not tested: a real Steam Deck (same Proton, but only 4 cores), Windows with an AMD graphics card, and GOG and Epic copies (the plugin refuses code it does not recognise and logs it).
- Works together with the author's other mods, installed in any order: [30 FPS Grass & Water Fix](https://github.com/qahtni/kcd1-30fps-grass-fix), [Native DLSS Support](https://github.com/qahtni/kcd1-dlss) and [Far Contact Shadows](https://github.com/qahtni/kcd1-far-contact-shadows). The plugin mods share the loader; each uninstaller removes it only when no other `.asi` plugin is left.
- The far shadow patch needs the game's own setting `e_ShadowsSparseGSMUpdate` at 1, which is the default.

## Building from source

Needs mingw-w64 (x86_64-w64-mingw32-gcc).

```sh
src/build.sh                                                        # -> src/out/KCDPerf.asi
src\build.bat                                                       # the same on Windows with Visual Studio or its Build Tools (x64 Native Tools prompt)
release/build_release.sh /path/to/dinput8.dll /path/to/UAL-LICENSE   # -> dist/CPUPerformancePatch-BETA-2.7z
bash release/test_linux_install.sh dist/single/CPUPerformancePatch  # installer tests against fake Steam setups
```

`build_release.sh` takes `dinput8.dll` from `Ultimate-ASI-Loader-NoPDB_x64.zip` of [Ultimate ASI Loader v10.0.2](https://github.com/ThirteenAG/Ultimate-ASI-Loader/releases/tag/v10.0.2) and that project's license file; neither is stored in this repository.

## Credits

- By mrtaxerman.
- Building with Microsoft's compiler: [Dzitu](https://github.com/Dzitu).
- [Ultimate ASI Loader](https://github.com/ThirteenAG/Ultimate-ASI-Loader) by ThirteenAG (MIT license), see [THIRD_PARTY.md](THIRD_PARTY.md).

## License

The code in this repository is released into the public domain under [The Unlicense](LICENSE). Game files are not included and not covered; the files in `src/parts/` hold short byte patterns of the game's `WHGame.dll`, used only to find the code it changes.
