#!/usr/bin/env bash
# CPU Performance Patch BETA 2 - uninstaller for Steam Deck / Linux (Proton).
#   bash CPUPerformancePatch-Uninstall.sh            (in the game folder, put there by the installer)
#   bash Uninstall-Linux-SteamDeck.sh [game folder] (in the extracted archive)
# What it does (nothing else):
#   1. Checks the game is closed.
#   2. Deletes Bin/Win64/KCDPerf.asi, KCDPerf.ini, KCDPerf.log and KCDPerf.cmd.
#   3. Deletes Bin/Win64/version.dll if it is the loader this mod installed and no other .asi
#      plugin is left there (another plugin would still need it).
#   4. If the loader was deleted: removes the line "version"="native,builtin" from the game's
#      Proton prefix and WINEDLLOVERRIDES="version=n,b" from its Steam launch options (Steam has to
#      be closed for that; backups kept).
set -u

if [ ! -t 1 ] && [ -z "${KCP_TERM:-}" ] && { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; }; then
  command -v konsole >/dev/null && KCP_TERM=1 exec konsole --hold -e bash "$0" "$@"
  command -v xterm >/dev/null && KCP_TERM=1 exec xterm -hold -e bash "$0" "$@"
fi

UAL_SHA=@UAL_SHA@   # the version.dll this mod installs
LINE='"version"="native,builtin"'
die() { echo; echo "ERROR: $*"; echo "Nothing more was changed."; exit 1; }
@KCD_COMMON@

SELF=$(cd "$(dirname "$0")" && pwd -P)
echo "CPU Performance Patch BETA 2 - uninstall"
# the copy in the game folder is only for the game it lies in: if that one is gone, no other copy may lose the mod
[ $# = 0 ] && [ "$(basename "$0")" = CPUPerformancePatch-Uninstall.sh ] && set -- "$SELF"
if [ $# -ge 1 ]; then
  is_game "$1" || die "No Kingdom Come: Deliverance in $1 (it is the folder with Bin, Data and Engine)."
  GAME=$(cd "$1" && pwd -P)
else
  mapfile -t found < <(find_game | awk '!seen[$0]++')
  [ ${#found[@]} -ge 1 ] || die "Kingdom Come: Deliverance not found. Run it with the game folder as the first argument."
  [ ${#found[@]} -eq 1 ] || die "Found more than one copy of the game. Run it with the game folder as the first argument."
  GAME=${found[0]}
fi
echo "Game folder: $GAME"
B=$(bin_dir "$GAME"); BN=${B#"$GAME"/}
pgrep -f '[K]ingdomCome\.exe' >/dev/null && die "The game is running. Close it first."

rm -f "$B/KCDPerf.asi" "$B/KCDPerf.ini" "$B/KCDPerf.log" "$B/KCDPerf.cmd" "$B/KCDPerf.frames" || die "Could not delete the files in $B."
echo "Plugin: $BN/KCDPerf.asi removed."
LOADER_GONE=0
if [ ! -e "$B/version.dll" ]; then
  echo "Loader: no version.dll there."; LOADER_GONE=1
elif [ "$(sha "$B/version.dll")" != "$UAL_SHA" ]; then
  echo "Loader: $BN/version.dll is not the file this mod installs. Left alone."
elif other_asi; then
  echo "Loader: another .asi plugin is still in $BN. version.dll left in place for it."
else
  rm -f "$B/version.dll" "$B/Ultimate-ASI-Loader-LICENSE.txt" || die "Could not delete $BN/version.dll."
  echo "Loader: $BN/version.dll removed."; LOADER_GONE=1
fi

# A copy from Heroic or Lutris goes, but the game is also there in Steam: Steam's settings belong to that one.
if [ $LOADER_GONE = 1 ] && ! steam_copy && steam_libs | { while IFS= read -r lib; do is_game "$lib/steamapps/common/KingdomComeDeliverance" && exit 0; done; exit 1; }; then
  echo "Steam: not changed, the copy of the game there is another one."; LOADER_GONE=0
fi
if [ $LOADER_GONE = 1 ] && steam_copy && other_steam_copy; then
  echo "Steam: not changed, another Steam copy of the game still needs the setting."; LOADER_GONE=0
fi
if [ $LOADER_GONE = 1 ] && [ -n "$(lost_steam_copy)" ]; then
  echo "Steam: not changed. Steam also has the game in $(lost_steam_copy | head -n 1), a drive that is not connected now,"
  echo "and a copy there may still need the setting. Left there it does nothing without the patch."; LOADER_GONE=0
fi
steam_copy || echo "Heroic/Lutris: take the environment variable WINEDLLOVERRIDES out of the game's settings again (left there it does nothing)."
if [ $LOADER_GONE = 1 ]; then
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    prefix_has "$r" || continue
    pfx=$(dirname "$r")
    for i in 1 2 3 4 5 6 7 8 9 10; do prefix_busy "$pfx" || break; sleep 1; done
    prefix_busy "$pfx" && die "Proton is still running for this game. Wait a few seconds and run this again."
    cp -p "$r" "$r.kcdperf-backup" || die "Could not back up $r."
    LC_ALL=C awk -v line="$LINE" '
      /^\[Software\\\\Wine\\\\DllOverrides\]/ {f=1}
      f && /^$/ {f=0}
      f && $0 == line {next}
      {print}' "$r.kcdperf-backup" > "$r.kcdperf-tmp" && mv -f "$r.kcdperf-tmp" "$r" ||
      die "Could not edit $r (backup: $r.kcdperf-backup)."
    echo "Proton prefix: override removed (backup: user.reg.kcdperf-backup)."
  done < <(steam_libs | while IFS= read -r lib; do
             r=$lib/steamapps/compatdata/379430/pfx/user.reg; [ -f "$r" ] && echo "$(cd "$(dirname "$r")" && pwd -P)/user.reg"
           done | awk '!seen[$0]++')
  mapfile -t cfgs < <(user_configs)
  if [ ${#cfgs[@]} -gt 0 ] && command -v python3 >/dev/null && { lo_py check "${cfgs[@]}"; [ $? = 3 ]; }; then
    echo "Steam launch option: not set, nothing to remove."
  elif [ ${#cfgs[@]} -gt 0 ]; then
    if ! command -v python3 >/dev/null || ! wait_steam_closed; then
      echo "Steam launch option: not changed. Remove WINEDLLOVERRIDES=\"version=n,b\" from the game's launch options"
      echo "yourself (Properties > General > Launch Options). Left in place it does nothing without the loader."
    else
      echo "Steam launch option:"
      lo_py remove "${cfgs[@]}" || echo "  Remove WINEDLLOVERRIDES=\"version=n,b\" from the launch options yourself. Left there it does nothing without the loader."
    fi
  fi
fi

rm -f "$GAME/CPUPerformancePatch-Uninstall.sh"
echo
echo "Done. The game draws its far shadows and streams its textures the stock way again."
