#!/usr/bin/env bash
# CPU Performance Patch BETA 1 - installer for Steam Deck / Linux (Proton).
#   bash Install-Linux-SteamDeck.sh [game folder]
# Run it from the extracted archive, wherever that is (for example Downloads).
# It finds the game itself: in every Steam library (native and Flatpak Steam, SD cards and other
# drives Steam knows about), else in ~/Games (Heroic, Lutris). A game folder given as the first
# argument wins over all of that.
# What it does (nothing else):
#   1. Checks the game is closed.
#   2. Copies install/KCDPerf.asi (the patch), install/KCDPerf.ini (its settings, kept if you
#      already have one) and install/version.dll (Ultimate ASI Loader) to Bin/Win64, next to
#      KingdomCome.exe. A different version.dll that is already there is left alone.
#   3. Steam/Proton: adds the line "version"="native,builtin" to the game's Proton prefix
#      (DLL overrides in user.reg, backup kept), so Proton loads version.dll from the game folder.
#   4. Steam: puts WINEDLLOVERRIDES="version=n,b" in front of the game's launch options (the same
#      setting, kept by Steam even if the prefix is reset). Steam has to be closed for this: it
#      rewrites its settings file when it exits. If Steam is running, the installer asks you to close
#      it, or tells you what to type into the launch options yourself. Backup kept.
#   5. Copies the uninstaller to the game folder as CPUPerformancePatch-Uninstall.sh.
#   6. If the graphics card has 8 GB of video memory or more: asks whether to turn on the optional
#      part "keep textures loaded" (KeepTextures in KCDPerf.ini). On the Steam Deck it stays off.
# No game file is changed.
set -u

# Started by double-click (no terminal): reopen in a terminal so the messages stay readable.
if [ ! -t 1 ] && [ -z "${KCP_TERM:-}" ] && { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; }; then
  command -v konsole >/dev/null && KCP_TERM=1 exec konsole --hold -e bash "$0" "$@"
  command -v xterm >/dev/null && KCP_TERM=1 exec xterm -hold -e bash "$0" "$@"
fi

ASI_SHA=@ASI_SHA@   # install/KCDPerf.asi
UAL_SHA=@UAL_SHA@   # install/version.dll
LINE='"version"="native,builtin"'
die() { echo; echo "ERROR: $*"; echo "Nothing more was changed."; exit 1; }
sha() { sha256sum "$1" | cut -d' ' -f1; }
sub() { find "$1" -maxdepth 1 -type d -iname "$2" 2>/dev/null | head -n 1; }   # folder by name, any case (GOG has "bin")
bin_dir() {  # the folder in Bin that holds KingdomCome.exe (its name differs: Win64, on Epic Win64MasterMasterEpicPGO)
  # more than one: the known names win, Epic's first (some have a copy of it named Win64); the others are backups
  local b l; b=$(sub "$1" bin); [ -n "$b" ] || return 1
  l=$(find "$b" -mindepth 2 -maxdepth 2 -type f -iname kingdomcome.exe -printf '%h\n' 2>/dev/null | sort); [ -n "$l" ] || return 1
  { grep -i '/win64mastermasterepicpgo$' <<< "$l"; grep -i '/win64$' <<< "$l"; echo "$l"; } | head -n 1
}
is_game() { bin_dir "$1" >/dev/null; }
heroic_dirs() {  # install folders of the Epic and GOG games in Heroic (native and Flatpak)
  local c
  for c in "$HOME/.config/heroic" "$HOME/.var/app/com.heroicgameslauncher.hgl/config/heroic"; do
    cat "$c/legendaryConfig/legendary/installed.json" "$c/gog_store/installed.json" 2>/dev/null |
      grep -oE '"install_path"[[:space:]]*:[[:space:]]*"[^"]+"' | sed 's/^.*:[[:space:]]*"//; s/"$//'
  done
}
steam_libs() {  # every Steam library folder, one per line
  local r
  for r in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.steam/root" \
           "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam" "$HOME/.var/app/com.valvesoftware.Steam/data/Steam"; do
    [ -d "$r/steamapps" ] || continue
    echo "$r"; sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$r/steamapps/libraryfolders.vdf" 2>/dev/null
  done
}
find_game() {  # candidate game folders, one per line
  local d lib
  for d in "$SELF/../.." "$SELF"; do is_game "$d" && { (cd "$d" && pwd -P); return; }; done
  steam_libs | while IFS= read -r lib; do d=$lib/steamapps/common/KingdomComeDeliverance; is_game "$d" && (cd "$d" && pwd -P); done
  heroic_dirs | while IFS= read -r d; do is_game "$d" && (cd "$d" && pwd -P); done
  find "$HOME/Games" -maxdepth 6 -type f -ipath '*/bin/*/kingdomcome.exe' -printf '%h\n' 2>/dev/null |
    while IFS= read -r d; do d=$(dirname "$(dirname "$d")"); is_game "$d" && (cd "$d" && pwd -P); done
}
steam_roots() {  # Steam installs (not libraries), each once
  local r
  for r in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.steam/root" \
           "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam" "$HOME/.var/app/com.valvesoftware.Steam/data/Steam"; do
    [ -d "$r/userdata" ] && (cd "$r" && pwd -P)
  done | awk '!seen[$0]++'
}
user_configs() {  # every Steam user's localconfig.vdf
  local r f
  steam_roots | while IFS= read -r r; do
    for f in "$r"/userdata/*/config/localconfig.vdf; do
      [ -f "$f" ] && [ "$(basename "$(dirname "$(dirname "$f")")")" != 0 ] && echo "$(stat -c %Y "$f") $f"
    done
  done | sort -rn | cut -d' ' -f2-   # newest first: the account in use
}
steam_running() { pgrep -x steam >/dev/null; }
lo_py() {  # Steam launch option editor (source: tools/release/launch_option.py)
  python3 -I - "$@" <<'GAF_PY'
@LAUNCH_OPTION_PY@
GAF_PY
}
wait_steam_closed() {  # 0 = Steam is closed now, 1 = the user skipped or nobody can answer
  local a i
  while steam_running; do
    echo "Steam is running. Steam saves its settings when it closes, which would undo this change."
    [ -t 0 ] || return 1
    echo "Close Steam now: Steam menu > Exit (Desktop Mode: right-click the Steam icon in the taskbar > Exit Steam)."
    read -r -p "Press Enter when Steam is closed, or type S and press Enter to skip this step: " a || return 1
    case $a in s|S) return 1;; esac
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do steam_running || break; read -r -t 1 _ < /dev/null; done
  done
  return 0
}
prefix_busy() {  # is a wineserver of this prefix still alive? (it rewrites user.reg when it exits)
  local p
  for p in $(pgrep -x wineserver); do
    tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null | grep -qxF "WINEPREFIX=$1" && return 0
  done
  return 1
}

SYS=${KCP_SYS:-/sys}   # KCP_SYS: only for the tests
is_deck() { case "$(cat "$SYS/class/dmi/id/product_name" 2>/dev/null)" in Jupiter|Galileo) return 0;; esac; return 1; }
vram_mb() {  # video memory of the biggest graphics card in MB, 0 = could not be read
  local f v max=0
  for f in "$SYS"/class/drm/card*/device/mem_info_vram_total; do   # AMD
    v=$(cat "$f" 2>/dev/null); [[ "$v" =~ ^[0-9]+$ ]] && v=$((v / 1048576)) && [ "$v" -gt "$max" ] && max=$v
  done
  for v in $(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null); do   # NVIDIA
    [[ "$v" =~ ^[0-9]+$ ]] && [ "$v" -gt "$max" ] && max=$v
  done
  echo "$max"
}
keep_on() {  # is KeepTextures on in KCDPerf.ini? (last line wins; "trim 0" is its first name)
  tr -d '\r' < "$1" | awk '{l = tolower($0)}
    match(l, /^[ \t]*keeptextures[ \t=]+/) {v = substr(l, RLENGTH + 1); on = !(v == "" || v ~ /^(0|n|f|of)/)}
    match(l, /^[ \t]*trim[ \t=]+/) {on = substr(l, RLENGTH + 1, 1) == "0"}
    END {exit !on}'
}
keep_set() {  # KeepTextures = 1 as the last line of KCDPerf.ini, everything else unchanged
  { LC_ALL=C grep -viE '^[[:space:]]*(KeepTextures|trim)[[:space:]=]' "$1"; printf 'KeepTextures = 1\r\n'; } > "$1.tmp" && cat "$1.tmp" > "$1" && rm -f "$1.tmp"
}
keep_textures() {  # the optional part: off, unless the user says yes
  local ini=$B/KCDPerf.ini mb gb a
  if keep_on "$ini"; then echo "Keep textures loaded: already on in KCDPerf.ini."; return; fi
  if is_deck; then echo "Keep textures loaded: off (Steam Deck)."; return; fi
  mb=$(vram_mb); gb=$(((mb + 512) / 1024))
  if [ "$mb" -gt 0 ] && [ "$mb" -lt 7680 ]; then
    echo "Keep textures loaded: off. It needs a graphics card with 8 GB, this one has $gb GB."; return
  fi
  if [ ! -t 0 ]; then
    echo "Keep textures loaded: off. To turn it on: KeepTextures = 1 in $BN/KCDPerf.ini."; return
  fi
  echo
  echo "QUESTION: KEEP TEXTURES LOADED?"
  echo "This optional part gives more fps in towns (6 to 10 % on top of the rest). The game then uses"
  echo "about 3 GB more video memory: 7 to 7.5 GB in total at 1080p, about 9 GB at 4K."
  if [ "$mb" = 0 ]; then
    echo "Your graphics card's memory could not be read. Say yes only if it has 8 GB or more."
  elif [ "$gb" -lt 10 ]; then
    echo "Your graphics card has $gb GB. That is tight at 1080p and not enough at 4K. If the game stutters, turn it off again."
  else
    echo "Your graphics card has $gb GB, that is enough."
  fi
  while :; do
    read -r -p "Turn it on? Type Y or N and press Enter: " a || { echo; a=n; }
    case $a in
      y|Y|yes|Yes|YES) keep_set "$ini" && echo "Keep textures loaded: ON." || echo "Could not change KCDPerf.ini."; break;;
      n|N|no|No|NO) echo "Keep textures loaded: off."; break;;
    esac
  done
  echo "To change it later: KeepTextures = 0 or 1 in $BN/KCDPerf.ini."
}

SELF=$(cd "$(dirname "$0")" && pwd -P)
echo "CPU Performance Patch BETA 1 - install"
if [ $# -ge 1 ]; then
  is_game "$1" || die "No Kingdom Come: Deliverance in $1 (it is the folder with Bin, Data and Engine)."
  GAME=$(cd "$1" && pwd -P)
else
  mapfile -t found < <(find_game | awk '!seen[$0]++')
  if [ ${#found[@]} -eq 0 ]; then
    die "Kingdom Come: Deliverance not found. Run it with the game folder:
  bash Install-Linux-SteamDeck.sh \"/path/to/KingdomComeDeliverance\""
  elif [ ${#found[@]} -eq 1 ]; then
    GAME=${found[0]}
  else
    echo "Found more than one copy of the game:"; for i in "${!found[@]}"; do echo "  $((i + 1))) ${found[$i]}"; done
    [ -t 0 ] || die "Run it again with the game folder as the first argument."
    read -r -p "Install into which one? Number: " n
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le ${#found[@]} ] || die "No such number."
    GAME=${found[$((n - 1))]}
  fi
fi
echo "Game folder: $GAME"
B=$(bin_dir "$GAME"); BN=${B#"$GAME"/}
pgrep -f '[K]ingdomCome\.exe' >/dev/null && die "The game is running. Close it first."
[ -f "$SELF/install/KCDPerf.asi" ] && [ -f "$SELF/install/KCDPerf.ini" ] && [ -f "$SELF/install/version.dll" ] || die "The install folder is missing from $SELF."
[ "$(sha "$SELF/install/KCDPerf.asi")" = "$ASI_SHA" ] || die "install/KCDPerf.asi is damaged. Download the mod again."
[ "$(sha "$SELF/install/version.dll")" = "$UAL_SHA" ] || die "install/version.dll is damaged. Download the mod again."

# 1. The two files next to KingdomCome.exe
cp -f "$SELF/install/KCDPerf.asi" "$B/KCDPerf.asi" || die "Could not copy KCDPerf.asi to $B."
echo "Plugin: $BN/KCDPerf.asi copied."
if [ -e "$B/KCDPerf.ini" ]; then
  echo "Settings: $BN/KCDPerf.ini is already there. Kept."
else
  cp -f "$SELF/install/KCDPerf.ini" "$B/KCDPerf.ini" || die "Could not copy KCDPerf.ini to $B."
  echo "Settings: $BN/KCDPerf.ini copied."
fi
if [ -e "$B/version.dll" ] && [ "$(sha "$B/version.dll")" != "$UAL_SHA" ]; then
  echo "Loader: $BN/version.dll is already there and is a different file. Left alone."
  echo "        If it is an ASI loader, the patch loads through it. Check $BN/KCDPerf.log after a start."
else
  cp -f "$SELF/install/version.dll" "$B/version.dll" || die "Could not copy version.dll to $B."
  cp -f "$SELF/install/Ultimate-ASI-Loader-LICENSE.txt" "$B/Ultimate-ASI-Loader-LICENSE.txt" 2>/dev/null
  echo "Loader: $BN/version.dll copied (Ultimate ASI Loader)."
fi

# 2. Proton: let it load version.dll from the game folder (Wine prefers its own copy otherwise)
PFX=0; PFXSEEN=0
while IFS= read -r r; do
  [ -n "$r" ] || continue
  PFXSEEN=1
  pfx=$(dirname "$r")
  for i in 1 2 3 4 5 6 7 8 9 10; do prefix_busy "$pfx" || break; read -r -t 1 _ < /dev/null; done
  prefix_busy "$pfx" && die "Proton is still running for this game. Wait a few seconds and run this again."
  if LC_ALL=C grep -qxF "$LINE" "$r"; then
    echo "Proton prefix: override already set."; PFX=1; continue
  fi
  if LC_ALL=C awk '/^\[Software\\\\Wine\\\\DllOverrides\]/ {f=1; next} f && /^$/ {f=0} f && /^"\*?version"=/ {found=1} END {exit !found}' "$r"; then
    echo "Proton prefix: a different setting for version.dll is already there. Left alone: $r"; continue
  fi
  LC_ALL=C grep -q '^\[Software\\\\Wine\\\\DllOverrides\]' "$r" || { echo "Proton prefix: no DLL override list in $r. Left alone."; continue; }
  cp -p "$r" "$r.kcdperf-backup" || die "Could not back up $r."
  LC_ALL=C awk -v line="$LINE" '
    /^\[Software\\\\Wine\\\\DllOverrides\]/ {f=1}
    f && /^$/ {print line; f=0}
    {print}
    END {if (f) print line}' "$r.kcdperf-backup" > "$r.kcdperf-tmp" && mv -f "$r.kcdperf-tmp" "$r" ||
    die "Could not edit $r (backup: $r.kcdperf-backup)."
  echo "Proton prefix: override added (backup: user.reg.kcdperf-backup)."; PFX=1
done < <(steam_libs | while IFS= read -r lib; do
           r=$lib/steamapps/compatdata/379430/pfx/user.reg; [ -f "$r" ] && echo "$(cd "$(dirname "$r")" && pwd -P)/user.reg"
         done | awk '!seen[$0]++')
[ $PFXSEEN = 1 ] || echo "Proton prefix: none found for this game yet (it appears after the first start)."

# 3. Steam launch option (Steam must be closed)
LO=0; LOSKIP=
mapfile -t cfgs < <(user_configs)
if [ ${#cfgs[@]} -eq 0 ]; then
  echo "Steam launch option: no Steam user settings found."; LOSKIP=nosteam
elif ! command -v python3 >/dev/null; then
  echo "Steam launch option: python3 is missing, so it can't be added automatically."; LOSKIP=nopython
elif lo_py check "${cfgs[@]}"; then
  echo "Steam launch option: already set."; LO=1
elif ! wait_steam_closed; then
  LOSKIP=running
else
  echo "Steam launch option:"
  lo_py add "${cfgs[@]}" && LO=1
fi
if [ $LO = 0 ]; then
  SUG=
  [ ${#cfgs[@]} -gt 0 ] && command -v python3 >/dev/null && SUG=$(lo_py suggest "${cfgs[0]}" 2>/dev/null)
  [ -n "$SUG" ] || SUG='WINEDLLOVERRIDES="version=n,b" %command%'
  echo
  if [ $PFX = 1 ]; then
    echo "Steam launch option: not added. The patch still loads through the Proton prefix setting."
    echo "To add the launch option as well (it survives a reset of the prefix), close Steam and run this"
    echo "again, or add it yourself:"
  else
    echo "IMPORTANT: the patch will not load yet. Close Steam and run this again, or add the launch option yourself:"
  fi
  echo "  Steam: right-click Kingdom Come: Deliverance > Properties > General > Launch Options, and set it to:"
  echo "    $SUG"
  echo "  Heroic/Lutris: add the environment variable WINEDLLOVERRIDES with the value version=n,b"
fi

cp -f "$SELF/Uninstall-Linux-SteamDeck.sh" "$GAME/CPUPerformancePatch-Uninstall.sh" &&
  echo "Uninstaller copied to the game folder: CPUPerformancePatch-Uninstall.sh"

# 4. The optional part
keep_textures
echo
echo "Done. Start the game. $BN/KCDPerf.log then says \"FarShadows on\". Settings: $BN/KCDPerf.ini (a text file)."
echo "If that file does not appear, the loader did not start: see README.txt."
