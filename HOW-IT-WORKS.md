# How it works

Everything here was measured on the Steam version 1.9.8 with a recorded ride through Rattay, replayed with the game's own time demo.

## The cause: two far shadow rings redrawn on every second frame

The sun's shadow is split into five cascades, each covering about three times the distance of the one before (roughly 3, 9, 27, 81 and 243 m). The engine has a "sparse update" table that says how often each cascade is redrawn: cascades 0 and 1 every frame, cascades 2, 3 and 4 every 2nd frame. Cascades 3 and 4 share the same frame. At the Very High preset they carry about 1900 and 4700 shadow casters per redraw, so every second frame pays for about 6600 extra objects and the frame times alternate (11 ms / 17 ms in a town on the test PC). The thread that submits draw calls is the limit there, so this shows up directly as frame rate.

Raising the periods in the table does nothing in the stock game: on a skipped frame the game empties the cascade's caster list, and an empty list forbids the next skip. So a cascade is redrawn every 2nd frame whatever its period says.

## The fix

`KCDPerf.asi` replaces the call that sets up each sun cascade (`InitShadowFrustum_SUN_Conserv`) with its own decision per cascade and frame:

- a cascade that is not due keeps its old shadow map and its old projection, and the game's caster gathering for it is skipped;
- cascade 2 is redrawn every 2nd frame (as before), cascade 3 every 8th, cascade 4 every 16th, on different frames;
- a cascade is redrawn early, but not more often than every 2nd frame, when the camera has moved more than 5 % of the cascade's size or turned more than 10 degrees since its last redraw;
- at most one of the far cascades is redrawn per frame; the other waits one frame;
- a cascade that the engine's own shadow cache handles is never skipped.

The "empty list forbids the next skip" jump is removed (6 bytes), because the plugin itself knows whether a cascade has been drawn. Everything is done in memory; the code sites are found by byte patterns that must match exactly once, otherwise that part stays off.

## The texture search

`CPlanningTextureStreamer::TrimTexture` walks the whole list of trimmable textures looking for one in the same pool, on nearly every mip request, because the pool probe before it can never succeed in this build. `KeepTextures = 1` makes the function return "nothing found" at once (one aligned 8-byte write). The request then takes the normal allocation path, and the streamer's own memory-pressure trimming still works. The texture pool then fills up to its limit instead of staying about 3 GB below it.

## Checks repeated in every frame (BETA 2)

With the shadow work gone, the main thread becomes the limit. A sampling profiler with call chains showed three jobs there that the game repeats in every frame, whatever the frame rate:

- **Texture checks.** The pass that sorts objects by how urgently their textures are needed gets a fixed slice of 0.4 ms per frame (`e_StreamPredictionUpdateTimeSlice`), about 8 to 10 % of the main thread. `TextureChecks = 1` gives it 0.4 ms per 25 ms instead, the pace it has at 40 fps. A full pass (after a jump to another place) is left alone.
- **Compass marks.** Every mark is sent to the interface again after 1 m of distance change. `CompassMarks = 1` makes that 1 m or 3 % of the distance, whichever is more. Turning is not affected.
- **Crosshair.** The search for the thing or person you look at runs in every frame. `CrosshairCheck = 1` runs it at most every 12 ms.

## File waits (BETA 2)

In long rides two frames took 0.09 to 0.15 seconds, with and without the patch. A recorder that keeps the call stacks of slow frames only showed the same picture each time: the render thread waits to open or close a small shader file, the main thread waits for the render thread, and FMOD's loading thread unpacks a sound bank.

The archive code (`CCryPak`) keeps one table of open files behind a read/write lock. Reading a file holds it as a reader, and the first read of a compressed file unpacks all of it. Opening or closing any file needs the same lock as a writer, so it waits until the unpacking is done; the thread that streams textures and models waits too. The normal sound archive is not compressed, the one of the HD Sound Pack is. The game also makes a new object for each time a file is opened and shares nothing: in 275 seconds of game time it unpacked the same two banks (43 and 71 MB) 88 times, 4.4 GB in total, 13 seconds of work for one core.

`NoFileWaits = 1` replaces the two read functions in the class's function table. Before the game's own function runs, a compressed file of 64 KB or more is unpacked with the game's own code, but outside the lock: the table is locked only to look up the file and to take a reference. Files of 16 to 160 MB from the sound archive are kept until nothing has read them for a minute (160 MB at most in total), and later reads of the same file are copied from there. Files of other archives are not kept, because a kept file also keeps its archive from being closed.

## Slow reads (BETA 2)

Before drawing, the render thread copies the position matrix of every object into a constant buffer that the driver has mapped for writing, and then subtracts the camera position from its last column. The game does that on the copy: it loads the three values back from the mapped buffer. Such a buffer is meant to be written only. Under DXVK it is graphics memory that the processor does not cache, and the samples put 13 to 15 % of the render thread on these three loads. Part of that is waiting that then happens elsewhere: the rides themselves became 1 % (town) and 4 % (long ride) faster. NVIDIA's Windows driver hands out normal memory; there the whole function takes 0.6 %.

The object itself still holds the same three values, and its address is still in a register. `NoSlowReads = 1` changes the base register of the three loads, one byte each. The game's own function, run outside the game with and without the change, writes the same bytes.

## Own cores (BETA 2, off by default)

On processors with two threads per core, a helper thread of the game (job worker, driver) was busy on the other half of the main thread's core 36 to 49 % of the time, and on the render thread's core 38 to 58 %. `OwnCores = 1` sets thread affinities: the main thread gets the third core, the render thread the fourth, everything else in the game the remaining ones. New threads are picked up within seconds. Other programs are not touched, and nothing outlasts the game.

It needs 6 cores of the fastest kind with two threads each, one processor group, and no other tool that has already limited the game to some cores. With only 4 cores there is no core to spare, so it stays off there (the first tests with 4 and 6 cores were not valid rides and have to be repeated).

## What was tried and left out

- The engine's own shadow cache (`r_ShadowsCache`): only 1.5 to 5 % on top, with visible defects (walls under eaves darkening during each refill, no character shadows from cached cascades).
- Skipping empty per-draw state calls on the render thread, changing the batching mode, occlusion settings: no measurable gain.
- Repacking the game's archives without compression: no confirmed gain.
- Calming the grass's search for bodies that bend it: 0.08 ms saved, no gain in fps.

## Testing

- The release plugin was run on Linux (Bazzite, Proton) with no settings file: all code sites found, cascade 3 redrawn 1 frame in 8 and cascade 4 1 frame in 16 while standing, settings switched while the game ran, clean exit. The same code with its measuring tools was benchmarked on Windows 11 and Bazzite (numbers in the README).
- BETA 2: frame times of every single frame were recorded from outside the game, with the graphics card's load next to them, for recorded rides with every part off, BETA 1 and BETA 2. With shaders already built, two things still made single long frames. One was the file lock described under "File waits": 90 to 146 ms in rides of 7 and 10 laps, in the unpatched game too, and gone with `NoFileWaits`. The other is the graphics driver reserving video memory: one frame of 40 to 47 ms in some rides, also in the unpatched game; the patch does not change that. The core selection was also checked against made-up processor layouts (Intel with two kinds of cores, 4 to 64 threads); that shows which cores it picks, not how fast they are.
- [release/test_linux_install.sh](release/test_linux_install.sh): tests of the Linux installer and uninstaller against fake Steam setups (Steam running or closed, several libraries, launch options already set, a foreign `version.dll`, a damaged download, the settings file kept on update, the other plugin mods installed next to it).
