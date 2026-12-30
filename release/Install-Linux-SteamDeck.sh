#!/usr/bin/env bash
# CPU Performance Patch BETA 2 - installer for Steam Deck / Linux (Proton).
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
#   3. Steam copy: adds the line "version"="native,builtin" to the game's Proton prefix
#      (DLL overrides in user.reg, backup kept), so Proton loads version.dll from the game folder.
#   4. Steam copy: puts WINEDLLOVERRIDES="version=n,b" in front of the game's launch options (the same
#      setting, kept by Steam even if the prefix is reset). Steam has to be closed for this: it
#      rewrites its settings file when it exits. If Steam is running, the installer asks you to close
#      it, or tells you what to type into the launch options yourself. Backup kept.
#      A copy from Heroic or Lutris: nothing is set there, the installer tells you what to enter.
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
@KCD_COMMON@

SYS=${KCP_SYS:-/sys}   # KCP_SYS: only for the tests
is_deck() { case "$(cat "$SYS/class/dmi/id/product_name" 2>/dev/null)" in Jupiter|Galileo) return 0;; esac; return 1; }
vram_mb() {  # video memory of the biggest graphics card in MB, 0 = could not be read
  local f v max=0 nv=0
  for f in "$SYS"/class/drm/card*/device/mem_info_vram_total; do   # AMD
    v=$(cat "$f" 2>/dev/null); [[ "$v" =~ ^[0-9]+$ ]] && v=$((v / 1048576)) && [ "$v" -gt "$max" ] && max=$v
  done
  for v in $(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null); do   # NVIDIA
    [[ "$v" =~ ^[0-9]+$ ]] && nv=1 && [ "$v" -gt "$max" ] && max=$v
  done
  # a second card whose memory nobody tells us (NVIDIA without nvidia-smi, an Intel card that is not the one in the processor)
  if [ "$max" -lt 7680 ]; then
    for f in "$SYS"/class/drm/card*/device/vendor; do
      v=$(cat "$f" 2>/dev/null)
      case $v in
        0x10de) [ $nv = 1 ] || max=0;;
        0x8086) [ "$(basename "$(readlink -f "$(dirname "$f")")")" = 0000:00:02.0 ] || max=0;;
      esac
    done
  fi
  echo "$max"
}
ini_text() {  # KCDPerf.ini as plain text (an editor may have saved it as UTF-16)
  if [ "$(head -c 2 "$1" | od -An -tx1 | tr -d ' \n')" = fffe ] || [ "$(head -c 2 "$1" | od -An -tx1 | tr -d ' \n')" = feff ]; then iconv -f UTF-16 -t UTF-8 "$1"; else cat "$1"; fi
}
keep_on() {  # is KeepTextures on in KCDPerf.ini? (last line wins; "trim 0" is its first name)
  ini_text "$1" | tr -d '\r' | LC_ALL=C awk '{l = tolower($0)}
    match(l, /^[ \t]*keeptextures[ \t=]+/) {v = substr(l, RLENGTH + 1); on = !(v == "" || v ~ /^(0|n|f|of)/)}
    match(l, /^[ \t]*trim[ \t=]+/) {on = substr(l, RLENGTH + 1, 1) == "0"}
    END {exit !on}'
}
keep_set() (  # KeepTextures = 1 in the place of the line that counts (the last one), else as a new last line; everything else unchanged
  set -o pipefail   # a file that cannot be read or converted is left as it is
  ini_text "$1" | LC_ALL=C awk '{l[NR] = $0} tolower($0) ~ /^[ \t]*(keeptextures|trim)[ \t=]/ {at = NR}
    END {for (i = 1; i <= NR; i++) print (i == at ? "KeepTextures = 1\r" : l[i]); if (!at) print "KeepTextures = 1\r"}' > "$1.tmp" &&
    keep_on "$1.tmp" && cat "$1.tmp" > "$1" && rm -f "$1.tmp"
)
keep_textures() {  # the optional part: off, unless the user says yes
  local ini=$B/KCDPerf.ini mb gb a
  if keep_on "$ini"; then echo "Keep textures loaded: already on in KCDPerf.ini."; return; fi
  if is_deck; then echo "Keep textures loaded: off (Steam Deck)."; return; fi
  mb=$(vram_mb); gb=$(((mb + 512) / 1024))
  if [ "$mb" -gt 0 ] && [ "$mb" -lt 7680 ]; then
    echo "Keep textures loaded: off. It needs a graphics card with 8 GB, the biggest one found here has $gb GB."; return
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
    echo "The biggest graphics card found here has $gb GB. That is tight at 1080p and not enough at 4K. If the game stutters, turn it off again."
  else
    echo "The biggest graphics card found here has $gb GB, that is enough."
  fi
  while :; do
    read -r -p "Turn it on? Type Y or N and press Enter: " a || { echo; a=n; }
    case $a in
      y|Y|yes|Yes|YES) keep_set "$ini" && echo "Keep textures loaded: ON." || { rm -f "$ini.tmp"; echo "Could not change KCDPerf.ini. Write KeepTextures = 1 into it yourself."; }; break;;
      n|N|no|No|NO) echo "Keep textures loaded: off."; break;;
    esac
  done
  echo "To change it later: KeepTextures = 0 or 1 in $BN/KCDPerf.ini."
}

SELF=$(cd "$(dirname "$0")" && pwd -P)
echo "CPU Performance Patch BETA 2 - install"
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

# 1. The two files next to KingdomCome.exe. The old file is removed first: a link there (mod managers place links to
#    their own store) would be written through, into the file in the other folder.
rm -f "$B/KCDPerf.asi"; cp -f "$SELF/install/KCDPerf.asi" "$B/KCDPerf.asi" || die "Could not copy KCDPerf.asi to $B."
echo "Plugin: $BN/KCDPerf.asi copied."
if [ -e "$B/KCDPerf.ini" ]; then
  echo "Settings: $BN/KCDPerf.ini is already there. Kept."
else
  rm -f "$B/KCDPerf.ini"; cp -f "$SELF/install/KCDPerf.ini" "$B/KCDPerf.ini" || die "Could not copy KCDPerf.ini to $B."
  echo "Settings: $BN/KCDPerf.ini copied."
fi
if [ -e "$B/version.dll" ] && [ "$(sha "$B/version.dll")" != "$UAL_SHA" ]; then
  echo "Loader: $BN/version.dll is already there and is a different file. Left alone."
  echo "        If it is an ASI loader, the patch loads through it. Check $BN/KCDPerf.log after a start."
else
  rm -f "$B/version.dll" "$B/Ultimate-ASI-Loader-LICENSE.txt"; cp -f "$SELF/install/version.dll" "$B/version.dll" || die "Could not copy version.dll to $B."
  cp -f "$SELF/install/Ultimate-ASI-Loader-LICENSE.txt" "$B/Ultimate-ASI-Loader-LICENSE.txt" 2>/dev/null
  echo "Loader: $BN/version.dll copied (Ultimate ASI Loader)."
fi

# 2. Proton: let it load version.dll from the game folder (Wine prefers its own copy otherwise)
PFX=0; PFXSEEN=0; LO=0
if steam_copy; then
while IFS= read -r r; do
  [ -n "$r" ] || continue
  PFXSEEN=1
  pfx=$(dirname "$r")
  for i in 1 2 3 4 5 6 7 8 9 10; do prefix_busy "$pfx" || break; sleep 1; done
  prefix_busy "$pfx" && die "Proton is still running for this game. Wait a few seconds and run this again."
  if prefix_has "$r"; then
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
mapfile -t cfgs < <(user_configs)
if [ ${#cfgs[@]} -eq 0 ]; then
  echo "Steam launch option: no Steam user settings found."
elif ! command -v python3 >/dev/null; then
  echo "Steam launch option: python3 is missing, so it can't be added automatically."
elif lo_py check "${cfgs[@]}"; then
  echo "Steam launch option: already set."; LO=1
elif wait_steam_closed; then
  echo "Steam launch option:"
  lo_py add "${cfgs[@]}" && LO=1
fi
if [ $LO = 0 ]; then
  SUG=
  [ ${#cfgs[@]} -gt 0 ] && command -v python3 >/dev/null && SUG=$(lo_py suggest "${cfgs[@]}" 2>/dev/null)
  echo
  if [ ${#cfgs[@]} -gt 0 ] && command -v python3 >/dev/null && lo_py conflict "${cfgs[@]}"; then
    echo "IMPORTANT: the patch will not load yet. The game's launch options give version.dll another setting, and that one wins."
  elif [ $PFX = 1 ]; then
    echo "Steam launch option: not added. The patch still loads through the Proton prefix setting."
    echo "To add the launch option as well (it survives a reset of the prefix), close Steam and run this"
    echo "again, or add it yourself:"
  else
    echo "IMPORTANT: the patch will not load yet. Close Steam and run this again, or add the launch option yourself:"
  fi
  if [ -n "$SUG" ]; then
    echo "  Steam: right-click Kingdom Come: Deliverance > Properties > General > Launch Options, and set it to:"
    echo "    $SUG"
  else
    echo "  Steam: right-click Kingdom Come: Deliverance > Properties > General > Launch Options."
    echo "  If the field is empty, enter: WINEDLLOVERRIDES=\"version=n,b\" %command%"
    echo "  If something is there already, keep it:"
    echo "  - without a WINEDLLOVERRIDES in it, put this directly in front of %command%: env WINEDLLOVERRIDES=version=n,b"
    echo "    (no %command% in it: put the line above in front of it);"
    echo "  - with one, put its whole value in single quotes and start it with version=n,b, for example"
    echo "    WINEDLLOVERRIDES='version=n,b;dxgi=n,b'"
  fi
fi
else
  echo "This copy of the game is not from Steam, so nothing was set in Steam."
  echo
  echo "IMPORTANT: one step is left, without it the patch does not load."
  echo "  Heroic: the game's Settings > Advanced > Environment Variables. Lutris: Configure > System options >"
  echo "  Environment variables. Add the name WINEDLLOVERRIDES with the value version=n,b"
  echo "  If you added the game to Steam yourself, set its launch options there to:"
  echo "    WINEDLLOVERRIDES=\"version=n,b\" %command%"
fi

rm -f "$GAME/CPUPerformancePatch-Uninstall.sh"; cp -f "$SELF/Uninstall-Linux-SteamDeck.sh" "$GAME/CPUPerformancePatch-Uninstall.sh" &&
  echo "Uninstaller copied to the game folder: CPUPerformancePatch-Uninstall.sh"

# 4. The optional part
keep_textures
echo
steam_copy && echo "Done. Start the game." || echo "Done, except for the step under IMPORTANT. Then start the game."
echo "$BN/KCDPerf.log then says \"FarShadows on\". Settings: $BN/KCDPerf.ini (a text file)."
echo "If that file does not appear, the loader did not start: see README.txt."
