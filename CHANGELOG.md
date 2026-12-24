# Changelog

## 1.0.0 (2026-11-11)

- First release.
- 2026-12-23, archive updated: the Windows installer also installs the loader as `dinput8.dll`, for PCs where `version.dll` alone does not load. The settings have readable names (`FarShadows`, `FarShadowFrames`, `KeepTextures`; the first names `smart`, `stagger`, `trim` still work) and `KCDPerf.ini` explains them. Both installers read the graphics card's memory and ask about `KeepTextures` when it is 8 GB or more; on the Steam Deck it stays off. What the patch does in the game is unchanged.
