# Changelog

## BETA 1 (2026-12-24)

- First public beta. It was on GitHub as 1.0.0 since 2026-11-11 and is now labelled a beta, because it has not been played normally for long yet.
- 2026-12-23, archive updated: the Windows installer also installs the loader as `dinput8.dll`, for PCs where `version.dll` alone does not load. The settings have readable names (`FarShadows`, `FarShadowFrames`, `KeepTextures`; the first names `smart`, `stagger`, `trim` still work) and `KCDPerf.ini` explains them. Both installers read the graphics card's memory and ask about `KeepTextures` when it is 8 GB or more; on the Steam Deck it stays off. What the patch does in the game is unchanged.
- 2026-12-25, archive updated: the installers find GOG and Epic copies too (Epic: `Bin\Win64MasterMasterEpicPGO`; on Linux also through Heroic). The mod itself is unchanged and not tested on GOG or Epic.
