#!/usr/bin/env bash
# Unit tests for Install-/Uninstall-Linux-SteamDeck.sh against fake Steam setups (no real game,
# no real Steam is touched: HOME points into a temp folder, pgrep is a stand-in).
#   bash test_linux_install.sh BUILT_FOLDER [a|b|c]   (dist/single/CPUPerformancePatch, made by build_release.sh;
#   a, b, c = one third of the tests, they can run at the same time)
set -u
PKG=$(cd "$1" && pwd -P)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0; TTYN=0; ONLY=${2:-}
part() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }
ok() { PASS=$((PASS + 1)); echo "  ok   $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL $1"; [ -n "${OUT:-}" ] && sed 's/^/       | /' "$T/out" | tail -n 25; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
mkdir -p "$T/bin"
cat > "$T/bin/pgrep" <<'P'
#!/bin/bash
case "$1 $2" in
  "-x steam") [ -e "$FAKE/steam_until" ] && { [ "$(date +%s)" -lt "$(cat "$FAKE/steam_until")" ] && { echo 4242; exit 0; }; exit 1; }
              n=$(cat "$FAKE/steam_left" 2>/dev/null || echo 0)
              if [ "$n" -gt 0 ]; then echo $((n - 1)) > "$FAKE/steam_left"; echo 4242; exit 0; fi; exit 1;;
  "wineserver "|"-x wineserver") [ -e "$FAKE/wine" ] && { cat "$FAKE/wine"; exit 0; }; exit 1;;
  "-f "*) [ -e "$FAKE/game" ] && { echo 4343; exit 0; }; exit 1;;
esac
exit 1
P
cat > "$T/bin/nvidia-smi" <<'P'
#!/bin/bash
[ -e "$FAKE/nvidia" ] && cat "$FAKE/nvidia" || exit 9
P
chmod 755 "$T/bin/pgrep" "$T/bin/nvidia-smi"
amd() {  # fake AMD card NUMBER with MB of video memory
  mkdir -p "$T/fake/sys/class/drm/card$1/device"; echo $(($2 * 1048576)) > "$T/fake/sys/class/drm/card$1/device/mem_info_vram_total"
}
model() { mkdir -p "$T/fake/sys/class/dmi/id"; echo "$1" > "$T/fake/sys/class/dmi/id/product_name"; }

setup() {  # fresh fake home: Steam root + second library holding the game and its prefix
  rm -rf "$T/h" "$T/lib2" "$T/fake"; mkdir -p "$T/fake"
  H=$T/h; ST=$H/.local/share/Steam; L2=$T/lib2
  GAME=$L2/steamapps/common/KingdomComeDeliverance; B=$GAME/Bin/Win64
  REG=$L2/steamapps/compatdata/379430/pfx/user.reg
  LC1=$ST/userdata/111/config/localconfig.vdf; LC2=$ST/userdata/222/config/localconfig.vdf
  mkdir -p "$ST/steamapps" "$B" "$(dirname "$REG")" "$(dirname "$LC1")" "$(dirname "$LC2")" "$H/.steam"
  ln -s "$ST" "$H/.steam/steam"
  printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' "$ST" "$L2" > "$ST/steamapps/libraryfolders.vdf"
  echo exe > "$B/KingdomCome.exe"
  printf 'WINE REGISTRY Version 2\n;; All keys relative to \\\\User\\\\S-1-5-21-0-0-0-1000\n\n#arch=win64\n\n[Control Panel\\\\Desktop] 1793000000\n#time=1dc4e0000000000\n"ActiveWndTrkTimeout"=dword:00000000\n\n[Software\\\\Wine\\\\DllOverrides] 1793000000\n#time=1dc4e0000000000\n"atl100"="native,builtin"\n"msvcp140"="native,builtin"\n\n[Software\\\\Wine\\\\Drivers] 1793000000\n"Audio"="pulse"\n' > "$REG"
  for u in 1 2; do
    f=$LC1; [ $u = 2 ] && f=$LC2
    {
      printf '"UserLocalConfigStore"\n{\n\t"Software"\n\t{\n\t\t"Valve"\n\t\t{\n\t\t\t"Steam"\n\t\t\t{\n\t\t\t\t"apps"\n\t\t\t\t{\n'
      printf '\t\t\t\t\t"220"\n\t\t\t\t\t{\n\t\t\t\t\t\t"LastPlayed"\t\t"1700000000"\n\t\t\t\t\t\t"LaunchOptions"\t\t"-novid \\"quoted\\""\n\t\t\t\t\t}\n'
      [ $u = 1 ] && printf '\t\t\t\t\t"379430"\n\t\t\t\t\t{\n\t\t\t\t\t\t"LastPlayed"\t\t"1793894029"\n\t\t\t\t\t\t"cloud"\n\t\t\t\t\t\t{\n\t\t\t\t\t\t\t"last_sync_state"\t\t"synchronized"\n\t\t\t\t\t\t}\n\t\t\t\t\t\t"LaunchOptions"\t\t"+exec user.cfg -devmode"\n\t\t\t\t\t\t"Playtime2wks"\t\t"969"\n\t\t\t\t\t}\n'
      printf '\t\t\t\t}\n\t\t\t\t"other"\t\t"x"\n\t\t\t}\n\t\t}\n\t}\n\t"friends"\n\t{\n\t\t"x"\t\t"y"\n\t}\n}\n'
    } > "$f"
  done
  touch -d "1 hour ago" "$LC2"   # the account in use is the newest one
  cp -p "$REG" "$T/fake/reg.orig"; cp -p "$LC1" "$T/fake/lc1.orig"; cp -p "$LC2" "$T/fake/lc2.orig"
}
run() {  # run SCRIPT [args]; stdin from $IN if set; output in $T/out, status in RC
  env -u DISPLAY -u WAYLAND_DISPLAY HOME="$H" PATH="$T/bin:$PATH" FAKE="$T/fake" KCP_SYS="$T/fake/sys" KCP_TERM=1 bash "$@" < "${IN:-/dev/null}" > "$T/out" 2>&1; RC=$?
}
run_tty() {  # same with a terminal (script), answers in $1
  local cmd; printf -v cmd '%q ' env -u DISPLAY -u WAYLAND_DISPLAY HOME="$H" PATH="$T/bin:$PATH" FAKE="$T/fake" KCP_SYS="$T/fake/sys" KCP_TERM=1 bash "$@"
  local d=$T/done$((++TTYN)); { sleep 0.3; printf '%s\n' "$ANSWER"; for _ in {1..200}; do [ -e "$d" ] && break; sleep 0.1; done; } | { script -qec "$cmd" /dev/null > "$T/out" 2>&1; r=$?; touch "$d"; exit $r; }; RC=$?
}
cat > "$T/lo.py" <<'P'
import re, sys
s = open(sys.argv[1]).read()
i = s.find('"379430"')
if i < 0: print("<none>"); sys.exit()
d, j = 0, s.index("{", i)
for k in range(j, len(s)):
    d += {"{": 1, "}": -1}.get(s[k], 0)
    if d == 0: break
m = re.search(r'"LaunchOptions"\s+"((?:[^"\\]|\\.)*)"', s[j:k])
print(m.group(1) if m else "<none>")
P
lo() { python3 -I "$T/lo.py" "$1"; }
WANT='WINEDLLOVERRIDES=\"version=n,b\" %command% +exec user.cfg -devmode'
asi_sha() { sha256sum "$PKG/install/$1" | cut -d' ' -f1; }
regline() { grep -cxF '"version"="native,builtin"' "$REG"; }
OUT=1

if part a; then
echo "1. install, Steam closed"
setup; run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0" '[ $RC = 0 ]'
check "plugin + loader copied" '[ "$(sha256sum "$B/KCDPerf.asi" | cut -d" " -f1)" = "$(asi_sha KCDPerf.asi)" ] && [ "$(sha256sum "$B/version.dll" | cut -d" " -f1)" = "$(asi_sha version.dll)" ]'
check "prefix line added once, inside DllOverrides" '[ "$(regline)" = 1 ] && awk "/DllOverrides/{f=1} f&&/^\$/{exit} f&&/\"version\"=\"native,builtin\"/{ok=1} END{exit !ok}" "$REG"'
check "prefix: only that line changed" '[ "$(diff "$T/fake/reg.orig" "$REG" | grep -c "^[<>]")" = 1 ]'
check "launch option user 111" '[ "$(lo "$LC1")" = "$WANT" ]'
check "user 111: only that line changed" '[ "$(diff "$T/fake/lc1.orig" "$LC1" | grep -c "^[<>]")" = 2 ]'
check "launch option user 222 (block created)" '[ "$(lo "$LC2")" = "WINEDLLOVERRIDES=\\\"version=n,b\\\" %command%" ]'
check "other game untouched" 'grep -qF "\"-novid \\\"quoted\\\"\"" "$LC1"'
check "backups kept" '[ -f "$REG.kcdperf-backup" ] && [ -f "$LC1.kcdperf-backup" ]'
check "uninstaller in game folder" '[ -x "$GAME/CPUPerformancePatch-Uninstall.sh" ] || [ -f "$GAME/CPUPerformancePatch-Uninstall.sh" ]'
cp -p "$LC1" "$T/fake/lc1.after"

echo "2. install again"
run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0, says already set" '[ $RC = 0 ] && grep -q "already set" "$T/out"'
check "no second prefix line" '[ "$(regline)" = 1 ]'
check "launch options unchanged" 'cmp -s "$LC1" "$T/fake/lc1.after"'

echo "3. uninstall from the game folder"
run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "exit 0" '[ $RC = 0 ]'
check "files gone" '[ ! -e "$B/KCDPerf.asi" ] && [ ! -e "$B/version.dll" ] && [ ! -e "$B/Ultimate-ASI-Loader-LICENSE.txt" ] && [ ! -e "$GAME/CPUPerformancePatch-Uninstall.sh" ]'
check "prefix back to the original bytes" 'cmp -s "$REG" "$T/fake/reg.orig"'
check "user 111 back to the original bytes" 'cmp -s "$LC1" "$T/fake/lc1.orig"'
check "user 222 has no override left" '! grep -q WINEDLLOVERRIDES "$LC2"'
check "game exe still there" '[ -f "$B/KingdomCome.exe" ]'

echo "4. install, Steam running, no terminal"
setup; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0, prefix set" '[ $RC = 0 ] && [ "$(regline)" = 1 ]'
check "launch options not touched" 'cmp -s "$LC1" "$T/fake/lc1.orig" && cmp -s "$LC2" "$T/fake/lc2.orig"'
check "tells the user, with their full launch line" 'grep -q "still loads through the Proton prefix" "$T/out" && grep -qF "WINEDLLOVERRIDES=\"version=n,b\" %command% +exec user.cfg -devmode" "$T/out"'

echo "4b. install again with Steam running, launch option already there"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "says already set, no prompt, no note" '[ $RC = 0 ] && grep -q "launch option: already set" "$T/out" && ! grep -q "Steam is running" "$T/out"'
echo "4c. uninstall, Steam running, launch option never set"
setup; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "nothing to remove, no prompt" '[ $RC = 0 ] && grep -q "not set, nothing to remove" "$T/out" && ! grep -q "Steam is running" "$T/out" && cmp -s "$REG" "$T/fake/reg.orig"'

echo "5. install, Steam running, game never started (no prefix)"
setup; rm -rf "$T/lib2/steamapps/compatdata"; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0, IMPORTANT note" '[ $RC = 0 ] && grep -q "IMPORTANT: the patch will not load yet" "$T/out"'

echo "6. install, no prefix, Steam closed"
setup; rm -rf "$T/lib2/steamapps/compatdata"; run "$PKG/Install-Linux-SteamDeck.sh"
check "launch option set, no IMPORTANT note" '[ $RC = 0 ] && [ "$(lo "$LC1")" = "$WANT" ] && ! grep -q IMPORTANT "$T/out"'

if command -v script >/dev/null; then
  echo "7. install in a terminal, Steam running, user closes it and presses Enter"
  setup; amd 0 4096; echo 1 > "$T/fake/steam_left"; ANSWER=""; run_tty "$PKG/Install-Linux-SteamDeck.sh"
  check "asked to close Steam" 'grep -q "Close Steam now" "$T/out"'
  check "launch option set after Enter" '[ "$(lo "$LC1")" = "$WANT" ]'
  echo "8. install in a terminal, Steam running, user types S"
  setup; amd 0 4096; echo 1000 > "$T/fake/steam_left"; ANSWER=s; run_tty "$PKG/Install-Linux-SteamDeck.sh"
  check "skipped, launch options untouched, told what to type" 'cmp -s "$LC1" "$T/fake/lc1.orig" && grep -q "add it yourself" "$T/out"'
else
  echo "7./8. skipped: no 'script' command for a terminal"
fi

echo "9. game running"
setup; touch "$T/fake/game"; run "$PKG/Install-Linux-SteamDeck.sh"
check "refused, nothing changed" '[ $RC = 1 ] && [ ! -e "$B/KCDPerf.asi" ] && cmp -s "$REG" "$T/fake/reg.orig" && cmp -s "$LC1" "$T/fake/lc1.orig"'

echo "10. another version.dll already there"
setup; echo other > "$B/version.dll"; run "$PKG/Install-Linux-SteamDeck.sh"
check "left alone, plugin copied" '[ $RC = 0 ] && [ "$(cat "$B/version.dll")" = other ] && [ -f "$B/KCDPerf.asi" ] && grep -q "different file. Left alone" "$T/out"'
run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "uninstall keeps the other version.dll" '[ "$(cat "$B/version.dll")" = other ] && [ ! -e "$B/KCDPerf.asi" ]'

echo "11. damaged download"
setup; cp -a "$PKG" "$T/pkg"; echo x >> "$T/pkg/install/KCDPerf.asi"; run "$T/pkg/Install-Linux-SteamDeck.sh"; rm -rf "$T/pkg"
check "refused, nothing changed" '[ $RC = 1 ] && [ ! -e "$B/KCDPerf.asi" ] && grep -q damaged "$T/out"'

echo "12. uninstall while another .asi plugin remains"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo p > "$B/Other.asi"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "loader, prefix line and launch option kept" '[ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ] && [ ! -e "$B/KCDPerf.asi" ]'

echo "13. prefix already sets version.dll differently"
setup; sed -i 's/^"atl100"=/"version"="builtin"\n"atl100"=/' "$REG"; cp -p "$REG" "$T/fake/reg.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "prefix left alone, launch option still set" 'cmp -s "$REG" "$T/fake/reg.orig" && [ "$(lo "$LC1")" = "$WANT" ]'

echo "14. uninstall with Steam running, no terminal"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo 1000 > "$T/fake/steam_left"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "files + prefix removed, launch option left, user told" '[ ! -e "$B/version.dll" ] && cmp -s "$REG" "$T/fake/reg.orig" && [ "$(lo "$LC1")" = "$WANT" ] && grep -q "Remove WINEDLLOVERRIDES" "$T/out"'

echo "15. settings file"
setup; run "$PKG/Install-Linux-SteamDeck.sh"
check "KCDPerf.ini copied" 'cmp -s "$B/KCDPerf.ini" "$PKG/install/KCDPerf.ini"'
echo "trim 0" > "$B/KCDPerf.ini"; run "$PKG/Install-Linux-SteamDeck.sh"
check "an existing KCDPerf.ini is kept on a second install" '[ $RC = 0 ] && [ "$(cat "$B/KCDPerf.ini")" = "trim 0" ] && grep -q "already there. Kept" "$T/out"'
run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "uninstall removes it" '[ ! -e "$B/KCDPerf.ini" ] && [ ! -e "$B/KCDPerf.asi" ]'

echo "16. next to the other plugin mods (grass + water fix, Native DLSS Support)"
setup; for f in KCDWater.asi KCDDLSS.asi KCDGrassFix.asi.off; do echo x > "$B/$f"; done; cp "$PKG/install/version.dll" "$B/version.dll"; run "$PKG/Install-Linux-SteamDeck.sh"
check "installed, the others untouched" '[ $RC = 0 ] && [ -f "$B/KCDPerf.asi" ] && [ "$(cat "$B/KCDWater.asi")" = x ] && [ "$(cat "$B/KCDDLSS.asi")" = x ] && [ "$(cat "$B/KCDGrassFix.asi.off")" = x ]'
run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "uninstall: the others, loader, prefix line and launch option kept" '[ $RC = 0 ] && [ ! -e "$B/KCDPerf.asi" ] && [ "$(cat "$B/KCDWater.asi")" = x ] && [ "$(cat "$B/KCDDLSS.asi")" = x ] && [ "$(cat "$B/KCDGrassFix.asi.off")" = x ] && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'

fi
if part b; then
echo "17. optional part: no question"
KEEPOFF='grep -q "^KeepTextures = 0" "$B/KCDPerf.ini"'; KEEPON='[ "$(grep -ciE "^(keeptextures|trim)" "$B/KCDPerf.ini")" = 1 ] && tr -d "\r" < "$B/KCDPerf.ini" | grep -qx "KeepTextures = 1"'
setup; amd 0 16368; run "$PKG/Install-Linux-SteamDeck.sh"
check "no terminal: off, says how to turn it on" '[ $RC = 0 ] && eval "$KEEPOFF" && grep -q "off. To turn it on: KeepTextures = 1" "$T/out"'
setup; printf 'FarShadows = 1\r\nkeeptextures=1\r\n' > "$B/KCDPerf.ini"; amd 0 16368; run "$PKG/Install-Linux-SteamDeck.sh"
check "already on (new name, small letters)" 'grep -q "already on" "$T/out" && ! grep -q QUESTION "$T/out"'
setup; echo "trim 0" > "$B/KCDPerf.ini"; amd 0 16368; run "$PKG/Install-Linux-SteamDeck.sh"
check "already on (first name: trim 0)" 'grep -q "already on" "$T/out" && [ "$(cat "$B/KCDPerf.ini")" = "trim 0" ]'
if command -v script >/dev/null; then
  ask() { ANSWER=$1; run_tty "$PKG/Install-Linux-SteamDeck.sh"; }
  for d in Jupiter Galileo; do setup; model $d; amd 0 16384; ask y; check "Steam Deck ($d): off, no question" 'eval "$KEEPOFF" && grep -q "off (Steam Deck)" "$T/out" && ! grep -q QUESTION "$T/out"'; done
  setup; amd 0 4096; ask y; check "4 GB card: off, no question" 'eval "$KEEPOFF" && grep -q "the biggest one found here has 4 GB" "$T/out" && ! grep -q QUESTION "$T/out"'
  echo "18. optional part: the question"
  setup; model "ROG Ally"; amd 0 512; amd 1 8176; ask y; check "8 GB card (second one), Y: on, says tight" 'eval "$KEEPON" && grep -q "found here has 8 GB. That is tight at 1080p and not enough at 4K" "$T/out"'
  check "all other lines of the file unchanged" '[ "$(diff "$PKG/install/KCDPerf.ini" "$B/KCDPerf.ini" | grep -c "^[<>]")" = 2 ] && [ ! -e "$B/KCDPerf.ini.tmp" ]'
  setup; amd 0 8176; ask n; check "8 GB card, N: off" 'cmp -s "$B/KCDPerf.ini" "$PKG/install/KCDPerf.ini" && grep -q "loaded: off" "$T/out"'
  setup; amd 0 16368; ask Y; check "16 GB card, Y: on" 'eval "$KEEPON" && grep -q "has 16 GB, that is enough" "$T/out"'
  setup; echo 12282 > "$T/fake/nvidia"; ask yes; check "NVIDIA 12 GB, yes: on" 'eval "$KEEPON" && grep -q "has 12 GB, that is enough" "$T/out"'
  setup; echo 6144 > "$T/fake/nvidia"; ask y; check "NVIDIA 6 GB: off, no question" 'eval "$KEEPOFF" && ! grep -q QUESTION "$T/out"'
  setup; amd 0 8176; ask y; check "8 GB card, Y: line changed in its place" 'diff <(sed "s/^KeepTextures = 0/KeepTextures = 1/" "$PKG/install/KCDPerf.ini") "$B/KCDPerf.ini"'
  setup; iconv -f UTF-8 -t UTF-16 "$PKG/install/KCDPerf.ini" > "$B/KCDPerf.ini"; amd 0 8176; ask y; check "file saved as UTF-16, Y: on, readable text" 'diff <(sed "s/^KeepTextures = 0/KeepTextures = 1/" "$PKG/install/KCDPerf.ini") "$B/KCDPerf.ini"'
  setup; { printf '\376\377'; iconv -f UTF-8 -t UTF-16BE "$PKG/install/KCDPerf.ini"; } > "$B/KCDPerf.ini"; amd 0 8176; ask y; check "file saved as UTF-16 big endian, Y: the same" 'diff <(sed "s/^KeepTextures = 0/KeepTextures = 1/" "$PKG/install/KCDPerf.ini") "$B/KCDPerf.ini"'
  setup; printf 'FarShadows = 1\r\nNoSlowReads = 1' > "$B/KCDPerf.ini"; amd 0 8176; ask y; check "no line for it and no line break at the end, Y" '[ "$(tr -d "\r" < "$B/KCDPerf.ini" | tr "\n" "|")" = "FarShadows = 1|NoSlowReads = 1|KeepTextures = 1|" ]'
  card() { mkdir -p "$T/fake/sys/devices/$2" "$T/fake/sys/class/drm/card$1"; ln -sfn "$T/fake/sys/devices/$2" "$T/fake/sys/class/drm/card$1/device"; echo "$3" > "$T/fake/sys/devices/$2/vendor"; }
  setup; amd 0 512; card 1 0000:01:00.0 0x10de; ask y; check "small AMD graphics + NVIDIA card that cannot be read: asks" 'grep -q "could not be read" "$T/out"'
  setup; amd 0 512; card 1 0000:03:00.0 0x8086; ask n; check "small AMD graphics + Intel card: asks" 'grep -q "could not be read" "$T/out"'
  setup; amd 1 6128; card 0 0000:00:02.0 0x8086; ask y; check "Intel graphics in the processor + AMD 6 GB: off, no question" 'eval "$KEEPOFF" && ! grep -q QUESTION "$T/out"'
  setup; ask y; check "memory unknown: asks, says so" 'eval "$KEEPON" && grep -q "could not be read" "$T/out"'
  setup; printf 'smart 1\r\nstagger 2,4,16\r\ntrim 1\r\n' > "$B/KCDPerf.ini"; amd 0 16368; ask y
  check "old settings file, Y: trim replaced, the rest kept" 'eval "$KEEPON" && grep -q "^stagger 2,4,16" "$B/KCDPerf.ini"'
  setup; amd 0 16368; ANSWER=$'x\n\nn'; run_tty "$PKG/Install-Linux-SteamDeck.sh"; check "other keys: asks again, then N: off" 'eval "$KEEPOFF" && [ "$(grep -o "Turn it on" "$T/out" | wc -l)" = 3 ]'
fi

fi
if part c; then
echo "19. where the game is"
setup; mv "$L2/steamapps/common/KingdomComeDeliverance" "$T/h/moved game"; ln -s "$T/h/moved game" "$L2/steamapps/common/KingdomComeDeliverance"; run "$PKG/Install-Linux-SteamDeck.sh"
check "game folder is a link: installed, Steam set" '[ $RC = 0 ] && [ -f "$T/h/moved game/Bin/Win64/KCDPerf.asi" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
run "$GAME/CPUPerformancePatch-Uninstall.sh"; check "and uninstalled" '[ $RC = 0 ] && [ ! -e "$T/h/moved game/Bin/Win64/KCDPerf.asi" ] && cmp -s "$REG" "$T/fake/reg.orig"'
setup; mv "$GAME/Bin" "$T/h/Bin real"; ln -s "$T/h/Bin real" "$GAME/Bin"; run "$PKG/Install-Linux-SteamDeck.sh" "$GAME"; check "Bin is a link" '[ $RC = 0 ] && [ -f "$T/h/Bin real/Win64/KCDPerf.asi" ]'
setup; mkdir -p "$T/lib ö 2"; mv "$L2/steamapps" "$T/lib ö 2/"; sed -i "s|$L2|$T/lib ö 2|" "$ST/steamapps/libraryfolders.vdf"; run "$PKG/Install-Linux-SteamDeck.sh"; check "library folder with a space and an umlaut" '[ $RC = 0 ] && [ -f "$T/lib ö 2/steamapps/common/KingdomComeDeliverance/Bin/Win64/KCDPerf.asi" ]'
heroic() { HG="$T/h/Spiele/K$1nigreich/KCD"; mkdir -p "$HG/Bin/Win64MasterMasterEpicPGO" "$T/h/.config/heroic/legendaryConfig/legendary"; echo exe > "$HG/Bin/Win64MasterMasterEpicPGO/KingdomCome.exe"; echo "{\"Eel\": {\"app_name\": \"Eel\", \"install_path\": \"$T/h/Spiele/K$2nigreich/KCD\"}}" > "$T/h/.config/heroic/legendaryConfig/legendary/installed.json"; }
setup; mv "$L2/steamapps/common" "$T/fake/gone"; heroic ö '\u00f6'; run "$PKG/Install-Linux-SteamDeck.sh"
check "Heroic copy: found (letters written as \\u00f6), Steam not touched, says what is left to do" '[ $RC = 0 ] && [ -f "$HG/Bin/Win64MasterMasterEpicPGO/KCDPerf.asi" ] && cmp -s "$LC1" "$T/fake/lc1.orig" && cmp -s "$LC2" "$T/fake/lc2.orig" && cmp -s "$REG" "$T/fake/reg.orig" && grep -q "IMPORTANT: one step is left" "$T/out" && grep -q "version=n,b" "$T/out" && ! grep -q "Done. Start" "$T/out"'
run "$HG/CPUPerformancePatch-Uninstall.sh"; check "Heroic copy: uninstalled" '[ $RC = 0 ] && [ ! -e "$HG/Bin/Win64MasterMasterEpicPGO/version.dll" ] && cmp -s "$LC1" "$T/fake/lc1.orig"'
setup; run "$PKG/Install-Linux-SteamDeck.sh" "$GAME"; heroic o o; run "$PKG/Install-Linux-SteamDeck.sh" "$HG"; run "$HG/CPUPerformancePatch-Uninstall.sh"
check "Heroic copy removed, the Steam copy keeps its settings" '[ $RC = 0 ] && [ ! -e "$HG/Bin/Win64MasterMasterEpicPGO/KCDPerf.asi" ] && [ -f "$B/KCDPerf.asi" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'

setup; cp -a "$PKG" "$GAME/CPUPerformancePatch"; sed -i 's/"path"/"nopath"/' "$ST/steamapps/libraryfolders.vdf"; run "$GAME/CPUPerformancePatch/Install-Linux-SteamDeck.sh"; check "archive unpacked into the game folder" '[ $RC = 0 ] && [ -f "$B/KCDPerf.asi" ]'
for n in KingdomComeDeliverance2 "Kingdom Come Deliverance II"; do setup; mkdir -p "$T/h/Games/$n/Bin/Win64MasterMasterSteamPGO"; echo exe > "$T/h/Games/$n/Bin/Win64MasterMasterSteamPGO/KingdomCome.exe"; run "$PKG/Install-Linux-SteamDeck.sh"; check "$n is not taken for the game" '[ $RC = 0 ] && [ -f "$B/KCDPerf.asi" ] && [ ! -e "$T/h/Games/$n/Bin/Win64MasterMasterSteamPGO/KCDPerf.asi" ]'; done
setup; run "$PKG/Install-Linux-SteamDeck.sh"; chmod 555 "$B"; run "$GAME/CPUPerformancePatch-Uninstall.sh"; chmod 755 "$B"; check "files cannot be deleted: says so, Steam's settings stay" '[ $RC = 1 ] && grep -q "Could not delete" "$T/out" && ! grep -q "^Done" "$T/out" && [ "$(regline)" = 1 ]'

echo "20. Steam accounts"
noapps() { printf '"UserLocalConfigStore"\n{\n\t"friends"\n\t{\n\t\t"x"\t\t"y"\n\t}\n}\n' > "$1"; }
noprefix() { mv "$L2/steamapps/compatdata" "$T/fake/nopfx"; }
setup; noprefix; noapps "$LC2"; touch -d "1 hour ago" "$LC2"; run "$PKG/Install-Linux-SteamDeck.sh"
check "an old account without games does not count" '[ "$(lo "$LC1")" = "$WANT" ] && ! grep -q IMPORTANT "$T/out"'
run "$PKG/Install-Linux-SteamDeck.sh"; check "second time: already set" 'grep -q "launch option: already set" "$T/out"'
setup; noprefix; noapps "$LC1"; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "the newest account has no games: a real launch option is suggested" 'grep -qx "    WINEDLLOVERRIDES=\"version=n,b\" %command%.*" "$T/out" && ! grep -q "    no games" "$T/out"'
setup; LC_ALL=C sed -i "s/\"x\"\t\t\"y\"/\"x\"\t\t\"caf\xe9\"/" "$LC1"; cp -p "$LC1" "$T/fake/lc1.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "a damaged letter in the file: option set, the letter stays" 'LC_ALL=C grep -a -qF "$WANT" "$LC1" && [ "$(LC_ALL=C diff -a "$T/fake/lc1.orig" "$LC1" | LC_ALL=C grep -a -c "^[<>]")" = 2 ] && LC_ALL=C grep -a -q "caf.\"" "$LC1"'

echo "21. launch options that are already there"
python3 -I - "$(dirname "$0")/launch_option.py" <<'P' > "$T/out"
import importlib.util, sys
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("lo", sys.argv[1]); lo = importlib.util.module_from_spec(spec); spec.loader.exec_module(lo)
W, V = "WINEDLLOVERRIDES=", '"version=n,b"'
T = [  # before, after, state, after removing it again
    ("", W + V + " %command%", "added", ""),
    ("-devmode", W + V + " %command% -devmode", "added", "-devmode"),
    ("gamemoderun %command% -x", W + V + " gamemoderun %command% -x", "added", "gamemoderun %command% -x"),
    (W + V + " %command%", None, "already", ""),
    (W + "version=n,b %command%", None, "already", ""),
    (W + "'dxgi=n;version=native' %command%", None, "already", W + "'dxgi=n;version=native' %command%"),
    (W + '"dinput8,version=n,b" %command%', None, "already", W + '"dinput8,version=n,b" %command%'),
    (W + '"dinput8=n,b" mangohud %command%', W + '"dinput8=n,b;version=n,b" mangohud %command%', "added", W + '"dinput8=n,b" mangohud %command%'),
    (W + '"version=b" %command%', None, "other", W + '"version=b" %command%'),
    (W + V, W + V + " %command%", "added", ""),
    (W + '"dinput8=n,b" -devmode', W + '"dinput8=n,b;version=n,b" %command% -devmode', "added", W + '"dinput8=n,b" %command% -devmode'),
    (W + '"dinput8=n,b;version=n,b" ' + W + '"dxgi=n,b" %command%', W + '"dinput8=n,b;version=n,b" ' + W + '"dxgi=n,b;version=n,b" %command%', "added", W + '"dinput8=n,b" ' + W + '"dxgi=n,b" %command%'),
    (W + 'dinput8="n,b" %command%', None, "odd", W + 'dinput8="n,b" %command%'),
    ("%command% " + W + V, W + V + " %command% " + W + V, "added", W + V),
]
bad = 0
for before, after, state, back in T:
    new, st = lo.add_value(before); want = before if after is None else after
    rem = lo.remove_value(new); again = lo.add_value(new)
    good = new == want and st == state and rem == back and (state in ("other", "odd") or again == (new, "already"))
    bad += not good
    print("ok  " if good else "BAD ", repr(before), "->", repr(new), st, "->", repr(rem))
for before, want in ((W + '"version=b" %command%', W + V + " %command%"), (W + '"a,version=b;x=n" %command%', W + '"x=n;a=b;version=n,b" %command%')):
    new = lo.add_value(before, True)[0]; good = new == want; bad += not good; print("ok  " if good else "BAD ", "suggest", repr(before), "->", repr(new))
print("table bad:", bad)
P
check "table of launch options" 'grep -qx "table bad: 0" "$T/out"'

echo "22. waiting"
if command -v script >/dev/null; then
  setup; amd 0 4096; echo $(($(date +%s) + 4)) > "$T/fake/steam_until"; ANSWER=""; run_tty "$PKG/Install-Linux-SteamDeck.sh"
  check "Steam needs 4 seconds to close: asked once, then set" '[ "$(grep -c "Close Steam now" "$T/out")" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
fi
setup; coproc WS { exec env WINEPREFIX="$(dirname "$REG")/" sleep 3; }; ws=$WS_PID; echo $ws > "$T/fake/wine"; t0=$(date +%s); run "$PKG/Install-Linux-SteamDeck.sh"; t1=$(date +%s); wait $ws 2>/dev/null
check "Proton still closing (folder written with / at the end): waits for it, then sets the prefix" '[ $RC = 0 ] && [ $((t1 - t0)) -ge 2 ] && [ "$(regline)" = 1 ]'

echo "23. uninstall while a plugin remains in a folder below"
for d in plugins/Other scripts update/a/b Plugins SCRIPTS/x; do
  setup; run "$PKG/Install-Linux-SteamDeck.sh"; mkdir -p "$B/$d"; echo p > "$B/$d/Other.asi"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
  check "$d: loader, prefix line and launch option kept" '[ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ] && [ ! -e "$B/KCDPerf.asi" ]'
done

echo "24. more than one copy, foreign settings"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; heroic o o; run "$PKG/Install-Linux-SteamDeck.sh" "$HG"; rm "$B/KingdomCome.exe"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "game gone, its left-over uninstaller: does not touch the other copy" '[ $RC = 1 ] && [ -f "$HG/Bin/Win64MasterMasterEpicPGO/KCDPerf.asi" ] && [ -f "$HG/Bin/Win64MasterMasterEpicPGO/version.dll" ]'
setup; run "$PKG/Install-Linux-SteamDeck.sh"; cp -r "$GAME" "$GAME-backup"; run "$PKG/Uninstall-Linux-SteamDeck.sh" "$GAME-backup"
check "uninstall from a backup folder next to the game: Steam settings of the real one stay" '[ $RC = 0 ] && [ ! -e "$GAME-backup/Bin/Win64/version.dll" ] && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
setup; sed -i "s|+exec user.cfg -devmode|WINEDLLOVERRIDES=version=b %command%|" "$LC1"; cp "$LC1" "$T/fake/lc1.b"; run "$PKG/Install-Linux-SteamDeck.sh"
check "launch options switch version.dll off: left alone, says that the patch will not load" 'cmp -s "$LC1" "$T/fake/lc1.b" && grep -q "will not load yet" "$T/out" && ! grep -q "still loads" "$T/out"'
setup; sed -i "s|+exec user.cfg -devmode|WINEDLLOVERRIDES=dinput8='n,b' %command%|" "$LC1"; cp "$LC1" "$T/fake/lc1.b"; run "$PKG/Install-Linux-SteamDeck.sh"
check "launch options too unusual to edit: left alone, not told to replace them" 'cmp -s "$LC1" "$T/fake/lc1.b" && grep -q "already, keep it" "$T/out" && ! grep -q "set it to:" "$T/out"'
setup; sed -i "s|+exec user.cfg -devmode|cd /tmp \&\& gamemoderun %command%|" "$LC1"; cp "$LC1" "$T/fake/lc1.b"; run "$PKG/Install-Linux-SteamDeck.sh"
check "launch options with two commands: left alone, whole line shown with the entry in the right place" 'grep -q "cd /tmp && gamemoderun" "$LC1" && cmp -s "$LC1" "$T/fake/lc1.b" && grep -q "cd /tmp && gamemoderun env WINEDLLOVERRIDES=version=n,b %command%" "$T/out"'
setup; run "$PKG/Install-Linux-SteamDeck.sh"; F=$H/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/common/KingdomComeDeliverance; mkdir -p "$F"; cp -r "$GAME/." "$F/"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "two Steam copies, one uninstalled: Steam settings stay for the other" '[ $RC = 0 ] && [ ! -e "$B/version.dll" ] && [ -f "$F/Bin/Win64/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
lostlib() { sed -i "s|^}\$|\t\"2\"\n\t{\n\t\t\"path\"\t\t\"$T/sdcard\"\n\t\t\"apps\"\n\t\t{\n\t\t\t\"$1\"\t\t\"123\"\n\t\t}\n\t}\n}|" "$ST/steamapps/libraryfolders.vdf"; }
setup; run "$PKG/Install-Linux-SteamDeck.sh"; lostlib 379430; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "the game is also on a drive that is not connected: Steam settings stay, says so" '[ $RC = 0 ] && [ ! -e "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ] && grep -q "$T/sdcard, a drive that is not connected" "$T/out"'
setup; run "$PKG/Install-Linux-SteamDeck.sh"; lostlib 440; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "another game on a drive that is not connected: Steam settings removed" '[ $RC = 0 ] && [ "$(regline)" = 0 ] && [ "$(lo "$LC1")" != "$WANT" ]'
setup; run "$PKG/Install-Linux-SteamDeck.sh"; sed -i 's|"LaunchOptions".*version=n,b.*|"LaunchOptions"\t\t"WINEDLLOVERRIDES=\\"version=n,b\\" bash -c \\"export WINEDLLOVERRIDES=x=n; %command%\\""|' "$LC1"; cp "$LC1" "$T/fake/lc1.b"; run "$GAME/CPUPerformancePatch-Uninstall.sh"
check "our entry in options that cannot be edited: says what is left to do" 'grep -q "version=n,b" "$T/fake/lc1.b" && cmp -s "$LC1" "$T/fake/lc1.b" && grep -q "from the launch options yourself" "$T/out"'
if [ "$(id -u)" != 0 ]; then
  setup; run "$PKG/Install-Linux-SteamDeck.sh"; chmod 555 "$(dirname "$LC1")"; run "$GAME/CPUPerformancePatch-Uninstall.sh"; chmod 755 "$(dirname "$LC1")"
  check "Steam settings cannot be written: says what is left to do" 'grep -q "from the launch options yourself" "$T/out"'
fi
if command -v script >/dev/null; then
  setup; amd 0 8176; { printf '\377\376'; printf 'FarShadows = 0\nOwnCores = 1\n' | iconv -f UTF-8 -t UTF-16LE; printf 'K'; } > "$B/KCDPerf.ini"; cp "$B/KCDPerf.ini" "$T/fake/ini"; ANSWER=y; run_tty "$PKG/Install-Linux-SteamDeck.sh"
  check "settings file with half a character at its end: not lost" 'cmp -s "$B/KCDPerf.ini" "$T/fake/ini" && grep -q "Could not change KCDPerf.ini" "$T/out" && [ ! -e "$B/KCDPerf.ini.tmp" ]'
fi
fi

echo
echo "passed $PASS, failed $FAIL"
[ $FAIL = 0 ]
