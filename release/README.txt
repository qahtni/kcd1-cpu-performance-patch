CPU PERFORMANCE PATCH BETA 2
Kingdom Come: Deliverance (Steam, 1.9.8)
Author: mrtaxerman

THIS IS A BETA
It was measured with recorded rides through Rattay and the country around it
and with long flights over the whole map, but it has only been played normally
for a short time so far. If you see a problem, please report it and attach
Bin\Win64\KCDPerf.log.

In towns the game is held back by the processor, not the graphics card. A
large share of its work is for shadows that are far away, and for checks that
it repeats in every frame. This plugin removes that wasted work. No game
file is changed and the picture settings stay as they are.

1. FAR SHADOWS (on by default)
The sun's shadows are drawn in rings around you ("cascades"). The game
redraws the two outer rings, everything further than about 27 m, together
on every second frame: one frame is cheap, the next one is expensive. With
the patch the outer rings are redrawn every 8th and every 16th frame, never
both in the same frame, and at once when you move or turn far enough to
need it. Shadows closer than about 27 m are redrawn exactly as
often as before.

2. KEEP TEXTURES LOADED (off by default, for graphics cards with 8 GB or more)
On almost every texture load the game searches its whole list of loaded
textures for one to throw out, and that search never finds anything it can
use. With "KeepTextures = 1" the search is skipped. Textures then stay
loaded until the game's own memory limit steps in, so the game uses about
3 GB more video memory: 7 to 7.5 GB in total at 1080p, about 9 GB at 4K.
With an 8 GB card that is tight at 1080p and too much at 4K. The installer
asks if you want this part when your card has 8 GB or more. On the Steam
Deck it stays off.

3. OWN CORES (off by default, for processors with 8 or more cores)
The two threads that decide the fps often share a processor core with a helper
thread, which slows them down. With "OwnCores = 1" each of the two gets a core
of its own. Two Ryzen 7 gained 6 to 12 % where the processor is the limit;
6 cores are not measured properly yet. Below 6 cores, or on cores that run
only one thread each, it switches itself off. Leave it off if a recorder or
another busy program runs next to the game. Not tested yet on Intel processors
with two kinds of cores and on Ryzen processors with two core groups.

4. FEWER REPEATED CHECKS (on by default)
Three things the game does in every frame, now at a steady pace:
TextureChecks (which textures to load next), CompassMarks (far marks on the
compass) and CrosshairCheck (the thing or person under the crosshair, at most
about 80 times a second).

5. NO FILE WAITS (on by default)
With the free HD Sound Pack DLC, the game unpacks a whole 43 or 71 MB sound
file for almost every sound it loads, and until that is done nothing else in
the game can open a file. When the picture needs one at that moment, it
stands still for up to 0.15 seconds. With this part the others go on, and the
unpacked file is kept for a minute, so it is not unpacked again for the next
sound. That needs about 115 MB of memory.

6. NO SLOW READS (on by default)
For every object it draws, the game reads three numbers back from graphics
memory that it has just written there. Under Proton (Steam Deck, Linux) such
a read is slow. With this part the same numbers come from normal memory:
up to 2 % more fps on my Linux PC. The picture is exactly the same. On Windows
with an NVIDIA card there is nothing to gain.

MEASURED
The same recorded rides each time, with all quality settings and the three
distance sliders at their maximum and a small picture, so that only the
processor counts:
- Windows, Ryzen 7 5800X3D + RTX 4070, through Rattay:
    90 fps  ->  112 fps (+24 %)  ->  126 fps (+40 %) with OwnCores
    all parts on: 138 fps (+53 %)
- the same PC, long ride to Rattay:
    131 fps  ->  166 fps (+27 %)  ->  177 fps (+35 %) with OwnCores
    all parts on: 186 fps (+42 %)
- Linux (Bazzite, Proton), Ryzen 7 5700X + RX 9070 XT, through Rattay:
    67 fps  ->  82 fps (+23 %)  ->  87 fps (+31 %) with OwnCores
    all parts on: 93 fps (+39 %)
- the same PC, long ride to Rattay:
    92 fps  ->  118 fps (+28 %)  ->  125 fps (+36 %) with OwnCores
    all parts on: 130 fps (+41 %)
"All parts on" = OwnCores = 1 and KeepTextures = 1.
Both PCs ran the same save, the same settings and
the same mods.
Measured again on 30 December with the game's own frame counter, standard
settings: +23 % and +25 % on Windows, +21 % and +29 % on Linux.
At everyday settings, long ride (Windows, 1080p with DLSS Performance):
    163 -> 194 fps (+19 %)
Where the graphics card is the limit the gain is small.
Short stalls the first time in an area (up to about 0.12 seconds) come from
the game: the graphics driver builds the shaders then. They also happen with
the patch switched off, and are gone the next time.

WHAT YOU MAY NOTICE
The far shadows follow the sun and moving things in steps of 8 or 16 frames.
Shadows of people and animals further than about 27 m away can move a
little less smoothly. If that bothers you, set "FarShadowFrames = 2,4,16" in
KCDPerf.ini (about 3 % slower). Far marks on the compass move in small
steps.

FILES IN THIS ARCHIVE
- install\KCDPerf.asi: the patch, a small plugin. When the game starts it
  finds the code it changes in WHGame.dll and changes it in memory only.
- install\KCDPerf.ini: the settings, a text file with explanations.
- install\version.dll: Ultimate ASI Loader 10.0.2 by ThirteenAG (MIT
  license, install\Ultimate-ASI-Loader-LICENSE.txt). It loads .asi plugins.
  On Windows the installer also puts a second copy next to it as
  dinput8.dll, for PCs where version.dll alone does not load.
- Install-Windows.bat, Uninstall-Windows.bat
- Install-Linux-SteamDeck.sh, Uninstall-Linux-SteamDeck.sh
  Plain text: open them in a text editor to see exactly what they do.

INSTALL (WINDOWS)
1. Extract the archive anywhere, for example to Downloads.
2. Double-click Install-Windows.bat in the extracted folder.
3. If your graphics card has 8 GB or more, it asks if you want to keep
   textures loaded (part 2 above). Press Y or N.
It finds Steam, GOG and Epic copies of the game (the mod is not tested on GOG
and Epic) and puts KCDPerf.asi,
KCDPerf.ini and version.dll (also as dinput8.dll) next to KingdomCome.exe:
Bin\Win64, on Epic Bin\Win64MasterMasterEpicPGO. If it can't find the game,
drag the game folder onto Install-Windows.bat. Windows needs no launch
options.

INSTALL ON STEAM DECK / LINUX
1. Switch to Desktop Mode and extract the archive anywhere, for example to
   Downloads.
2. Exit Steam: right-click the Steam icon in the taskbar > Exit Steam.
3. Right-click an empty spot in the extracted folder > Open Terminal Here,
   type
     bash Install-Linux-SteamDeck.sh
   and press Enter.
4. If your graphics card has 8 GB or more, it asks if you want to keep
   textures loaded (part 2 above). Type Y or N. On the Steam Deck there is
   no question and this part stays off.
It finds the game in every Steam library (SD card included, also Flatpak
Steam), in Heroic and in ~/Games, copies the three files to Bin/Win64 (on
Epic Bin/Win64MasterMasterEpicPGO) and tells Proton to load version.dll from
the game folder. Proton prefers its own built-in version.dll otherwise, and
the patch would not load. It does that in two places:
- the game's launch options in Steam get WINEDLLOVERRIDES="version=n,b" in
  front of what is already there. Steam must be closed for this, because
  Steam rewrites its settings when it exits. If Steam is still running, the
  installer asks you to close it, or you can skip that step;
- the game's Proton prefix gets the same setting (works without closing
  Steam, but only after the game has been started once).
If neither was possible, the installer says so and shows the exact launch
options to type in: right-click the game > Properties > General > Launch
Options.
For a copy in Heroic or Lutris nothing is set by itself. Add this environment
variable in the game's settings there:
  name WINEDLLOVERRIDES, value version=n,b
For a game somewhere else, add its folder:
  bash Install-Linux-SteamDeck.sh "/path/to/KingdomComeDeliverance"

INSTALL BY HAND (NO SCRIPT)
To open the game folder: in Steam, right-click Kingdom Come: Deliverance >
Manage > Browse local files.
1. Copy install\KCDPerf.asi, install\KCDPerf.ini and install\version.dll
   into Bin\Win64, on Epic Bin\Win64MasterMasterEpicPGO (the folder with
   KingdomCome.exe).
2. Windows only: copy version.dll a second time and name the copy
   dinput8.dll.
3. Steam Deck / Linux only: set the game's launch options to
     WINEDLLOVERRIDES="version=n,b" %command%
   If there was something in the box already, keep it after %command%,
   for example: WINEDLLOVERRIDES="version=n,b" %command% -devmode

CHECK THAT IT WORKS
After starting the game, Bin\Win64\KCDPerf.log has a line that starts with
"settings: FarShadows on, FarShadowFrames 2,8,16" and names every setting.

COMING FROM BETA 1
Install over it. Your KCDPerf.ini is kept, and the new settings use the
standard values below. To get the new file with their explanations, delete
the old one first.

SETTINGS (Bin\Win64\KCDPerf.ini, read when the game starts)
  FarShadows = 1            far shadow patch on (0 = off, like the game)
  FarShadowFrames = 2,8,16  redraw the shadow rings 2, 3 and 4 every 2nd,
                            8th and 16th frame (the game: 2,2,2)
  KeepTextures = 0          texture search like the game (1 = skip it,
                            about 3 GB more video memory)
  OwnCores = 0              cores shared like in the game (1 = one core each
                            for the two busiest threads)
  TextureChecks = 1         texture loading order checked at a steady pace
  CompassMarks = 1          far compass marks updated less often
  CrosshairCheck = 1        crosshair search at most 80 times a second
  NoFileWaits = 1           no freezes while a big sound file is unpacked
  NoSlowReads = 1           object positions read from normal memory
The file explains each one. Everything off, same as the game: all of them at
0 except FarShadowFrames. Without the file the plugin uses the
values above. The first names of these settings (smart, stagger, trim)
still work in an older KCDPerf.ini.

THE HD SOUND PACK (FREE DLC)
BETA 1 advised turning this DLC off on Steam Deck and Linux. NoFileWaits
(part 5) ended these freezes on my Windows PC (10 laps through Rattay). On
Linux it is the same code, but not measured in a ride with the DLC yet. If
the game still stops for a moment now and then, turn the DLC off:
Steam > right-click the game > Properties > DLC > untick HD Sound Pack.

OTHER MODS BY THE SAME AUTHOR
All of them can be installed together, in any order: 30 FPS Grass & Water
Fix, Native DLSS Support, Far Contact Shadows. The plugin mods share the
loader. Each uninstaller removes it only when no other .asi plugin is left
in Bin\Win64.

UNINSTALL
- With the script: in the game folder, double-click
  CPUPerformancePatch-Uninstall.bat (Windows), or run
    bash CPUPerformancePatch-Uninstall.sh
  (Steam Deck / Linux, with Steam closed). Uninstall-Windows.bat /
  Uninstall-Linux-SteamDeck.sh in the extracted archive do the same.
- By hand: delete KCDPerf.asi, KCDPerf.ini, KCDPerf.log, version.dll and
  dinput8.dll from Bin\Win64 (keep the last two if you use other .asi mods).
  On Linux also remove WINEDLLOVERRIDES="version=n,b" from the launch
  options.

GOOD TO KNOW
- Made for the Steam version 1.9.8. On another version, every part that does
  not find the code it knows stays off and says so in KCDPerf.log.
- The far shadow patch needs the game's own setting e_ShadowsSparseGSMUpdate
  at 1, which is the default.
- Works next to other mods; pak mods and the Mods folder are not involved.
  If you already use another ASI loader as version.dll or dinput8.dll, the
  installer leaves it alone and the patch loads through it.
- Tested on Windows 11 and on Linux with Proton (Bazzite). Not tested: a real
  Steam Deck, Windows with an AMD graphics card, GOG and Epic copies.

CHANGES
BETA 2
- New: TextureChecks, CompassMarks and CrosshairCheck, all on.
- New: NoFileWaits (on), no more freezes from the HD Sound Pack.
- New: NoSlowReads (on), up to 2 % more fps under Proton.
- New: OwnCores for processors with 8 or more cores, off by default.
BETA 1
- First public beta.
