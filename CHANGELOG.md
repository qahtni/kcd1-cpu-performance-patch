# Changelog

## BETA 2

- New: `TextureChecks`, `CompassMarks` and `CrosshairCheck` (all on): three checks the game repeats in every frame run at a steady pace.
- New: `NoFileWaits` (on): no more freezes of up to 0.15 seconds from the HD Sound Pack. The game unpacked a whole 43 or 71 MB sound file for almost every sound and let nothing else open a file meanwhile.
- New: `NoSlowReads` (on): up to 2 % more fps under Proton (Steam Deck, Linux). For every object it draws, the game read three numbers back from graphics memory; now they come from normal memory. Same picture.
- New: `OwnCores` (off): the two busiest threads of the game get a processor core each. For processors with 8 or more cores.
- Measured with the processor as the limit and object quality, shadows and distances at their maximum, ride through Rattay: Windows (Ryzen 7 5800X3D) 90 -> 112 fps, 126 with `OwnCores`; Linux (Ryzen 7 5700X) 67 -> 82 fps, 87 with `OwnCores`.
- An older `KCDPerf.ini` keeps working; settings it does not name use the standard values.
- Fixed: a comment behind the numbers of `FarShadowFrames` changed the last number; fewer than three numbers made the far shadows slower than in the game.
- Fixed: `KCDPerf.ini` saved as "UTF-8 with BOM" lost its first setting.
- Fixed: the code is changed in one step now. Before, there was a very small chance of a crash at the start of the game.
- Fixed, Windows installer: folders with `%` or `^` in the name; it finds the game when the archive was unpacked into the game folder; `KeepTextures` is changed in its place and `KCDPerf.ini` cannot get lost.
- Fixed, Linux installer: linked game folders; copies in Heroic and Lutris; other Steam accounts and unusual launch options; it waits until Steam and Proton have really closed.
- Fixed, both: the uninstaller leaves the loader for plugins in subfolders and says when it could not delete something. Kingdom Come: Deliverance II is not taken for this game. Where a mod manager placed a file as a link to its own store, the link is replaced and the file in the store stays as it is.

## BETA 1 (2026-12-24)

- First public beta. It was on GitHub as 1.0.0 since 2026-11-11 and is now labelled a beta, because it has not been played normally for long yet.
- 2026-12-23, archive updated: the Windows installer also installs the loader as `dinput8.dll`, for PCs where `version.dll` alone does not load. The settings have readable names (`FarShadows`, `FarShadowFrames`, `KeepTextures`; the first names `smart`, `stagger`, `trim` still work) and `KCDPerf.ini` explains them. Both installers read the graphics card's memory and ask about `KeepTextures` when it is 8 GB or more; on the Steam Deck it stays off. What the patch does in the game is unchanged.
- 2026-12-25, archive updated: the installers find GOG and Epic copies too (Epic: `Bin\Win64MasterMasterEpicPGO`; on Linux also through Heroic). The mod itself is unchanged and not tested on GOG or Epic.
