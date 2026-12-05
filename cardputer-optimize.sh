#!/bin/bash
# cardputer-optimize - memory and CPU tuning toolkit for the M5 CardputerZero
# (Raspberry Pi Compute Module 0, 512MB RAM), with an optional low-memory
# Claude Code install.
#
#   sudo ./cardputer-optimize.sh            interactive menu
#   sudo ./cardputer-optimize.sh --help     command-line use
#
# Every change is recorded under /var/lib/cardputer-optimize and can be undone.
# Translations live in lang/<code>.sh; English is built in below.
VERSION="1.5.0"
set -u

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
STATE_DIR=/var/lib/cardputer-optimize
LOG_FILE=/var/log/cardputer-optimize.log
REBOOT_FLAG=/run/cardputer-optimize.reboot-needed
TAG=90-cardputer-optimize
NODE_DIR=/opt/node
CLAUDE_DIR=/opt/claude-code
CLAUDE_BIN=/usr/local/bin/claude
HEAP_MB=640
RELEASE_URL="https://github.com/xnohat/optimize-cardputer-zero/releases/latest/download"
CLAUDE_ASSET="claude-code-linux-arm64.tar.gz"
ZT_REPO="xnohat/zeroterm"
ZB_REPO="xnohat/zerobrowser"
VN_REPO="xnohat/vnime"
LS_REPO="https://github.com/xnohat/cardputerzero-launcher.git"
LS_BRANCH="feat/applaunch-alt-tab-app-switcher"
USB_LAN_VENDOR=0fe6
USB_LAN_PRODUCT=9900

TWEAKS="gpu swap wifi reconnect services usb audio desktop"
# wifi saves no memory or CPU and costs battery, so it stays opt-in
RECOMMENDED="gpu swap services usb audio"
LANGS="en vi zh ko ja"

UI_LANG=en
TITLE="Cardputer Optimize $VERSION"

# ------------------------------------------------------------ English text ---
# Keys are looked up in TR (the chosen language) first, then here.
# Values are printf formats: \n is a new line, %s takes an argument.

declare -A EN=() TR=()
EN[lang.name]='English'
EN[menu.language]='Language'

EN[title.gpu]='Give unused graphics memory back (+94 MB RAM)'
EN[title.swap]='Smarter swap: zswap, with overflow to the SD card'
EN[title.wifi]='Turn off Wi-Fi power saving (optional, costs battery)'
EN[title.services]='Stop background services nobody uses'
EN[title.usb]='Let the idle USB network adapter sleep'
EN[title.audio]='Larger audio buffer (less background CPU)'
EN[title.desktop]='Turn off the Raspberry Pi desktop (+150 MB RAM)'

EN[short.gpu]='Free unused GPU memory (+94MB)'
EN[short.swap]='Swap: zswap + SD card'
EN[short.wifi]='Wi-Fi power saving off'
EN[short.services]='Stop unused services'
EN[short.usb]='Let idle USB network sleep'
EN[short.audio]='Bigger audio buffer'
EN[short.desktop]='Desktop off (+150MB)'
EN[desc.gpu]='The system reserves 128 MB of the 512 MB for the graphics chip, but the screen driver on this device barely uses it. This lowers it to 32 MB so programs get the rest.\n\nTrade-off: none seen. Screen, launcher and camera kept working.\nNeeds a reboot.'
EN[desc.swap]='When memory runs out, zswap squeezes idle data into compressed memory. When that fills up, it moves the data idle the longest to a 1 GB swap file on the SD card, so what you are using stays fast. Big programs slow down instead of crashing.\n\nThis replaces the stock zram swap, which sends new data straight to the card once it is full. It starts 10 s after boot, so a problem can never stop the device from starting. To skip it, put a file named no-zswap on the SD card boot partition.\n\nTrade-off: more SD card writes while memory is tight. Needs 3 GB free.\nNeeds a reboot.'
EN[desc.wifi]='Wi-Fi naps between packets to save battery. Over SSH this now and then delays a key press by about 100 ms. This keeps Wi-Fi awake.\n\nIt saves no memory or CPU. Measured on one device: the usual delay stayed about 10 ms, the worst delay went from 120 ms to 31 ms.\n\nTrade-off: more battery use. Not part of Quick optimize.\nWorks immediately.'

EN[title.reconnect]='Keep Wi-Fi reconnecting after a drop (optional)'
EN[short.reconnect]='Wi-Fi auto-reconnect'
EN[desc.reconnect]='NetworkManager gives up after a few failed association attempts. On this board the Wi-Fi chip (BCM43439) sometimes fails to associate right after a resume or a power blip, and without this the device stays offline until someone reconnects it by hand.\n\nThis does two things: it sets the saved Wi-Fi profile to retry forever, and it adds a one-minute watchdog that pings the default gateway twice (2 s apart) and reconnects wlan0 if both fail, restarting NetworkManager as a last resort.\n\nTrade-off: one ping per minute, and a reconnect takes a few seconds. Not part of Quick optimize.\nWorks immediately.'
EN[desc.services]='Stops the network file sharing helpers (rpcbind, nfs-blkmap) and the graphical software updater (packagekit, about 40 MB at boot).\n\nTrade-off: NFS shares and the desktop software store stop working. apt still works.\nWorks immediately.'
EN[desc.usb]='The USB network adapter stays awake even with no cable, which interrupts the processor about 8000 times a second. This lets it sleep while idle.\n\nTrade-off: other USB devices are not affected. If a network cable is not detected after plugging it in, undo this.\nWorks immediately.'
EN[desc.audio]='The launcher keeps a sound channel open all the time, waking the sound system 200 times a second. A larger buffer cuts that background work to about a quarter.\n\nTrade-off: sounds play about 40 ms later (key clicks, games).\nNeeds a reboot.'
EN[desc.desktop]='The full Raspberry Pi desktop runs in the background and uses about 150 MB. The Cardputer launcher on the small screen does not need it.\n\nTrade-off: no desktop on an HDMI monitor. The launcher, SSH and the terminal keep working.\nThe desktop closes immediately.'

EN[res.na]='not available on this system'
EN[res.already_on]='already on'
EN[res.turned_on]='turned on'
EN[res.failed]='FAILED'
EN[res.already_off]='already off'
EN[res.undone]='undone'
EN[res.undo_failed]='FAILED to undo'
EN[reboot.finish]='Restart the device to finish: sudo reboot'

EN[st.device]='Device'
EN[st.memory]='Memory'
EN[st.memval]='%s MB usable, %s MB free now'
EN[st.graphics]='graphics'
EN[st.swapval]='%s / %s MB used'
EN[st.startup]='Startup'
EN[st.boot_running]='finished normally'
EN[st.boot_starting]='still starting (something is waiting)'
EN[st.boot_degraded]='finished, some services failed'
EN[st.not_installed]='not installed'
EN[st.opts]='Optimizations:'
EN[st.reboot_needed]='* A restart is needed for some changes to take effect.'

EN[node.unsupported]='Unsupported processor type: %s'
EN[node.no_curl]='curl is missing. Run: sudo apt install curl'
EN[node.lookup]='Looking up the latest Node.js 22...'
EN[node.no_reach]='Could not reach nodejs.org. Check the internet connection.'
EN[node.unpack_fail]='Could not unpack Node.js.'
EN[node.installed]='Node.js installed: %s'
EN[dl.doing]='Downloading %s ...'
EN[dl.failed]='Download failed.'
EN[dl.failed_net]='Download failed. Check the internet connection.'
EN[dl.bad_sum]='The download is damaged (checksum mismatch). Nothing was installed.'

EN[cl.need_node]='Node.js is needed first. Installing it now.'
EN[cl.running]='Claude Code is running. Close it first, then try again.'
EN[cl.arm64_only]='The published build is for 64-bit ARM only.'
EN[cl.downloading]='Downloading the optimized Claude Code build...'
EN[cl.not_found]='File not found: %s'
EN[cl.bad_archive]='That file is not a valid .tar.gz archive.'
EN[cl.not_build]='That archive is not a Claude Code build (cli.js and _bundle.js not found).'
EN[cl.rollback]='The new build does not start. Putting the previous one back.'
EN[cl.installed]='Claude Code installed: %s'
EN[cl.how_start]='Type claude to start it, then /login to sign in.'
EN[cl.removed]='Claude Code removed. Your settings in ~/.claude were kept.'
EN[cl.missing]='Claude Code is not installed.'
EN[cl.no_script]='The script command is missing.'
EN[cl.waiting]='Starting Claude Code and waiting %s seconds...'
EN[cl.not_stay]='Claude Code did not stay running.'
EN[cl.uses]='Claude Code at its start screen uses %s MB RAM, %s MB swap.'
EN[cl.real_session]='A real working session uses more (about 250 to 300 MB).'

EN[btn.ok]='Ok'
EN[btn.cancel]='Cancel'
EN[btn.yes]='Yes'
EN[btn.no]='No'
EN[btn.exit]='Exit'
EN[btn.back]='Back'
EN[ui.press_enter]='Press Enter to continue...'
EN[ui.done]='Done.'
EN[ui.continue]='Continue?'
EN[ui.no_whiptail]='The menu needs whiptail. Install it with: sudo apt install whiptail'
EN[ui.device_warn]='This toolkit was made for the M5 CardputerZero (Raspberry Pi Compute Module 0).\n\nThis device reports:\n  %s\n\nSome settings may not fit it. Continue anyway?'
EN[ui.remember_reboot]='Remember to restart: sudo reboot'

EN[main.memory]='Memory: %s / %s MB free'
EN[main.reboot_needed]='* Restart needed to finish some changes.'
EN[main.1]='Show device status'
EN[main.2]='Quick optimize (recommended)'
EN[main.3]='Choose optimizations one by one'
EN[main.4]='What does each optimization do?'
EN[main.5]='Claude Code'
EN[main.6]='Undo all optimizations'
EN[main.7]='Back up current settings'
EN[main.8]='Restart the device'

EN[quick.confirm]='Quick optimize turns on the recommended settings:\n\n - give unused graphics memory back\n - smarter compressed swap (zswap)\n - stop unused background services\n - let the idle USB network adapter sleep\n - larger audio buffer\n\nEverything can be undone later from this menu.\n\nContinue?'
EN[quick.optional]='One more, optional:'
EN[quick.desktop_q]='Turn the desktop off too?'
EN[choose.help]='Space = tick or untick, Enter = confirm.\nTicked items are turned on, unticked items are undone.'
EN[choose.nothing]='Nothing to change.'
EN[choose.will]='These changes will be made:'
EN[choose.on]='TURN ON'
EN[choose.undo]='UNDO'
EN[explain.pick]='Pick an item to read what it does.'
EN[undoall.confirm]='Undo every optimization and put the original settings back?\n\nClaude Code and Node.js stay installed.'
EN[undoall.nothing]='Nothing was on.'
EN[backup.saved]='A copy of the current settings was saved in:\n\n%s'
EN[reboot.confirm]='Restart the device now?\n\nSSH will disconnect. Wait about one minute, then connect again.'
EN[lang.pick]='Choose the menu language.'

EN[cm.title]='Claude Code: %s'
EN[cm.1]='Install or update Claude Code'
EN[cm.2]='Install from my own file or link'
EN[cm.3]='Install or update Node.js only'
EN[cm.4]='Check its memory use'
EN[cm.5]='Remove Claude Code'
EN[cm.6]='How do I sign in?'
EN[cm.src_prompt]='Path or web link of a Claude Code .tar.gz build.\nOnly install builds from someone you trust.'
EN[cm.remove_q]='Remove Claude Code from this device?'
EN[main.zt]='ZeroTerm terminal'
EN[zt.title]='ZeroTerm: %s'
EN[zt.1]='Install or update ZeroTerm'
EN[zt.2]='Install from my own .deb or link'
EN[zt.3]='Remove ZeroTerm'
EN[zt.4]='What is ZeroTerm?'
EN[zt.about]='ZeroTerm is a tiny terminal made for the CardputerZero screen and keyboard. It uses about 2 MB of memory.\n\n - Open it from the launcher: find the ZeroTerm icon and press Enter.\n - Fn+H: help.  Alt+1 / Alt+2: smaller or bigger text.\n - Alt+S: select and copy.  Alt+V: paste.\n - Alt+Q: shows a QR code; scan it with your phone to send text to the device.\n\nMore: github.com/xnohat/zeroterm'
EN[zt.src_prompt]='Path or web link of a zeroterm .deb package.\nOnly install packages from someone you trust.'
EN[zt.remove_q]='Remove ZeroTerm from this device?\n\nYour clipboard history and settings in your home folder are kept.'
EN[zt.checking]='Checking the latest ZeroTerm release...'
EN[zt.no_reach]='Could not reach GitHub. Check the internet connection.'
EN[zt.no_asset]='The latest ZeroTerm release has no package for this device.'
EN[zt.no_digest]='GitHub did not report a checksum for the package, so it was not installed.'
EN[zt.arm64_only]='The published ZeroTerm package is for 64-bit ARM only.'
EN[zt.up_to_date]='ZeroTerm %s is already the latest version.'
EN[zt.not_deb]='That file is not a ZeroTerm .deb package.'
EN[zt.install_fail]='ZeroTerm did not install. See the messages above.'
EN[zt.installed]='ZeroTerm %s installed.'
EN[zt.removed]='ZeroTerm removed. Clipboard history and settings in your home folder were kept.'
EN[zt.missing]='ZeroTerm is not installed.'
EN[zt.launcher_restarted]='The launcher was restarted so its app list is up to date.'
EN[zt.launcher_later]='ZeroTerm is open, so the launcher was not restarted (that would close it). Close ZeroTerm, then run: systemctl --user restart APPLaunch  (or restart the device).'
EN[zt.open_hint]='Open it from the launcher: find the ZeroTerm icon and press Enter. Fn+H shows its help.'
EN[main.zb]='ZeroBrowser web browser'
EN[zb.title]='ZeroBrowser: %s'
EN[zb.1]='Install or update ZeroBrowser'
EN[zb.3]='Remove ZeroBrowser'
EN[zb.4]='What is ZeroBrowser?'
EN[zb.about]='ZeroBrowser is a keyboard web browser made for the CardputerZero. It uses the Chromium engine, so modern sites work, and plays YouTube full screen with sound.\n\n - Open it from the launcher: find the ZeroBrowser icon and press Enter.\n - F/X/Z/C: move the pointer.  Enter: click.  Tab: click links by letters.\n - O: type an address or search.  M: menu.  ?: all keys.  Q: quit.\n - It shares its clipboard with ZeroTerm.\n\nMemory is tight: close Claude Code and other big programs before browsing.\n\nMore: github.com/xnohat/zerobrowser'
EN[zb.src_prompt]='Path or web link of a zerobrowser .deb package.\nOnly install packages from someone you trust.'
EN[zb.remove_q]='Remove ZeroBrowser from this device?\n\nYour bookmarks, history and logins in your home folder are kept.'
EN[zb.checking]='Checking the latest ZeroBrowser release...'
EN[zb.no_asset]='The latest ZeroBrowser release has no package for this device.'
EN[zb.arm64_only]='The published ZeroBrowser package is for 64-bit ARM only.'
EN[zb.up_to_date]='ZeroBrowser %s is already the latest version.'
EN[zb.not_deb]='That file is not a ZeroBrowser .deb package.'
EN[zb.deps]='ZeroBrowser also needs the Chromium engine and ffmpeg. If they are missing, this is a big download and can take several minutes.'
EN[zb.install_fail]='ZeroBrowser did not install. See the messages above.'
EN[zb.installed]='ZeroBrowser %s installed.'
EN[zb.removed]='ZeroBrowser removed. Bookmarks, history and logins in your home folder were kept.'
EN[zb.missing]='ZeroBrowser is not installed.'
EN[zb.launcher_later]='ZeroBrowser is open, so the launcher was not restarted (that would close it). Close ZeroBrowser, then run: systemctl --user restart APPLaunch  (or restart the device).'
EN[zb.open_hint]='Open it from the launcher: find the ZeroBrowser icon and press Enter. ? shows all keys.'
EN[main.ls]='Launcher with Alt+Tab app switcher'
EN[main.vn]='Vietnamese typing (vnimed)'
EN[vn.title]='Vietnamese typing (vnimed): %s'
EN[vn.1]='Install or update Vietnamese typing'
EN[vn.3]='Remove Vietnamese typing'
EN[vn.4]='How do I use it?'
EN[vn.about]='vnimed lets you type Vietnamese (Telex or VNI) everywhere on the device.\n\n - Alt+Z: Vietnamese on / off. A red VN (or VNI) tag shows in the top-right corner while it is on; nothing shows when it is off.\n - Alt+K: switch Telex <-> VNI.\n - Telex: aa=â aw=ă ee=ê oo=ô ow=ơ uw=ư dd=đ; s f r x j = sắc huyền hỏi ngã nặng; z removes the tone; ww gives a plain w.\n - VNI: 6=^ 7=horn 8=breve 9=đ; 1-5 tones; 0 removes the tone.\n - Ctrl+Alt+Backspace: emergency stop, the keyboard is given back as before.\n\nThe Vietnamese letters show in ZeroTerm 0.1.9+, ZeroBrowser 0.1.8+ and the Alt+Tab launcher. Other apps do not understand them: turn Vietnamese off (Alt+Z) before using those.\n\nMore: github.com/xnohat/vnime'
EN[vn.src_prompt]='Path or web link of a vnimed .deb package.\nOnly install packages from someone you trust.'
EN[vn.remove_q]='Remove Vietnamese typing (vnimed) from this device?'
EN[vn.checking]='Checking the latest vnimed release...'
EN[vn.no_asset]='The latest vnimed release has no package for this device.'
EN[vn.arm64_only]='The published vnimed package is for 64-bit ARM only.'
EN[vn.up_to_date]='vnimed %s is already the latest version.'
EN[vn.not_deb]='That file is not a vnimed .deb package.'
EN[vn.install_fail]='vnimed did not install. See the messages above.'
EN[vn.installed]='vnimed %s installed and running.'
EN[vn.removed]='vnimed removed. The keyboard works as before.'
EN[vn.missing]='vnimed is not installed.'
EN[vn.open_hint]='Press Alt+Z to turn Vietnamese on (a red VN tag appears top-right), Alt+Z again to turn it off. For the letters to show, also install or update ZeroTerm, ZeroBrowser and the Alt+Tab launcher from this menu.'
EN[ls.title]='Launcher: %s'
EN[ls.state_custom]='Alt+Tab build installed'
EN[ls.state_stock]='original'
EN[ls.1]='Build and install the Alt+Tab launcher'
EN[ls.2]='Put the original launcher back'
EN[ls.3]='What is the Alt+Tab launcher?'
EN[ls.about]='This replaces the CardputerZero launcher with a build that can switch between apps without closing them.

 - Alt+Tab (press, then let go): list of running apps, from anywhere, also inside ZeroTerm.
 - Tab or arrows: choose.  Enter: switch.  Del: close that app.  Esc: hide the list.
 - Apps you switch away from are paused and continue exactly where they were.
 - Vietnamese typing in its text fields (Alt+Z), and the letters typed with vnimed show here.

The launcher is built on this device from github.com/xnohat/cardputerzero-launcher. The first build downloads about 440 MB and can take an hour or more; later builds are much faster. The original launcher is backed up and "Put the original launcher back" restores it.'
EN[ls.build_q]='Build and install the Alt+Tab launcher?

The first build downloads about 440 MB and can take an hour or more. Keep the device charged.

When it is installed the launcher restarts, which closes ZeroTerm and this menu.'
EN[ls.rollback_q]='Put the original launcher back?

The launcher restarts, which closes ZeroTerm and this menu.'
EN[ls.fetching]='Getting the launcher source...'
EN[ls.dirty]='%s has local changes, so it was used as it is (not updated).'
EN[ls.no_git]='git is needed to get the launcher source.'
EN[ls.fetch_fail]='Could not get the launcher source. Check the network.'
EN[ls.build_fail]='The launcher did not build. See the messages above. The installed launcher was not changed.'
EN[ls.installed]='Alt+Tab launcher installed. The launcher restarts in a few seconds; ZeroTerm and this menu close with it.'
EN[ls.no_backup]='The original launcher is already in place.'
EN[ls.restored]='Original launcher restored. The launcher restarts in a few seconds.'
EN[cm.signin]='1. Leave this menu and type:  claude\n2. The first start takes 10 to 20 seconds. Pick a colour theme with Enter.\n3. Type  /login  and press Enter.\n4. A web link appears. Open it in a browser on your phone or computer and sign in to your Claude account.\n5. Copy the code the website shows and paste it back into the terminal.\n\nIf you have an API key instead, run this before starting:\n  export ANTHROPIC_API_KEY=sk-ant-...'

# ---------------------------------------------------------------- helpers ---

# t KEY [ARGS...]: translated text, formatted like printf
t() {
  local k="$1"; shift
  local f="${TR[$k]:-${EN[$k]:-$k}}"
  # shellcheck disable=SC2059
  printf -- "$f" "$@"
}
say() { printf '%s\n' "$*"; }
log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG_FILE" 2>/dev/null || true; }
need_reboot() { : > "$REBOOT_FLAG" 2>/dev/null || true; }
reboot_pending() { [ -f "$REBOOT_FLAG" ]; }

# remember KEY VALUE: keep the first value ever seen, so undo restores the original
remember() { [ -f "$STATE_DIR/$1" ] || printf '%s\n' "$2" > "$STATE_DIR/$1"; }
recall() { cat "$STATE_DIR/$1" 2>/dev/null || true; }
forget() { rm -f "$STATE_DIR/$1"; }

unit_exists() { systemctl cat "$1" >/dev/null 2>&1; }
as_user() { sudo -u "$TARGET_USER" XDG_RUNTIME_DIR="/run/user/$TARGET_UID" "$@"; }
have() { command -v "$1" >/dev/null 2>&1; }
# display width of a string (wide CJK characters count as 2)
width() { printf '%s' "$1" | wc -L; }

load_lang() {
  TR=()
  case " $LANGS " in *" $UI_LANG "*) ;; *) UI_LANG=en ;; esac
  if [ "$UI_LANG" != en ] && [ -f "$SCRIPT_DIR/lang/$UI_LANG.sh" ]; then
    # shellcheck disable=SC1090
    . "$SCRIPT_DIR/lang/$UI_LANG.sh"
  fi
}

lang_name() {
  local code="$1" saved="$UI_LANG"
  UI_LANG="$code"; load_lang
  t lang.name
  UI_LANG="$saved"; load_lang
}

init_env() {
  TARGET_USER="${SUDO_USER:-}"
  if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = root ]; then
    TARGET_USER="$(getent passwd 1000 | cut -d: -f1)"
  fi
  [ -n "$TARGET_USER" ] || TARGET_USER=root
  TARGET_UID="$(id -u "$TARGET_USER")"
  TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
  mkdir -p "$STATE_DIR"
  # translated text needs a UTF-8 locale to line up in dialogs
  case "$(locale charmap 2>/dev/null)" in UTF-8) ;; *) export LC_ALL=C.UTF-8 ;; esac
  if [ -n "${CARDPUTER_LANG:-}" ]; then UI_LANG="$CARDPUTER_LANG"
  elif [ -f "$STATE_DIR/lang" ]; then UI_LANG="$(cat "$STATE_DIR/lang")"; fi
  load_lang
}

device_model() { tr -d '\0' < /proc/device-tree/model 2>/dev/null || echo unknown; }
is_supported_device() { device_model | grep -q "Compute Module 0"; }

tweak_title() { t "title.$1"; }
tweak_desc() { t "desc.$1"; }

# ----------------------------------------------------------------- tweaks ---
# Each tweak has: <id>_state (on | off | na), <id>_apply, <id>_undo.

# --- gpu
boot_cfg() {
  local f
  for f in /boot/firmware/config.txt /boot/config.txt; do
    if [ -f "$f" ]; then echo "$f"; return 0; fi
  done
  return 1
}
gpu_current() { sed -n 's/^gpu_mem=\([0-9][0-9]*\).*/\1/p' "$1" | tail -1; }
gpu_state() {
  local c v
  c="$(boot_cfg)" || { echo na; return; }
  v="$(gpu_current "$c")"
  if [ -n "$v" ] && [ "$v" -le 32 ]; then echo on; else echo off; fi
}
gpu_apply() {
  local c v
  c="$(boot_cfg)" || return 1
  v="$(gpu_current "$c")"
  remember gpu_mem.orig "${v:-none}"
  [ -f "$STATE_DIR/config.txt.orig" ] || cp "$c" "$STATE_DIR/config.txt.orig"
  if grep -q '^gpu_mem=' "$c"; then
    sed -i 's/^gpu_mem=.*/gpu_mem=32/' "$c"
  else
    sed -i '1i gpu_mem=32' "$c"
  fi
  need_reboot
}
gpu_undo() {
  local c orig
  c="$(boot_cfg)" || return 1
  orig="$(recall gpu_mem.orig)"
  case "$orig" in
    ''|none) sed -i '/^gpu_mem=/d' "$c" ;;
    *)       sed -i "s/^gpu_mem=.*/gpu_mem=$orig/" "$c" ;;
  esac
  forget gpu_mem.orig
  need_reboot
}

# --- swap
# zswap instead of the stock zram. zram never moves anything to the SD card on
# its own, so once it is full every newly swapped page goes to the card and
# the device stalls on data it is using. zswap keeps recent pages compressed
# in RAM and writes the longest-idle ones to a swap file.
#
# Nothing here touches early boot: rpi-swap is told to set up no swap at all,
# and a timer turns on zswap and the swap file 10 s after boot. Switching
# rpi-swap's own swap file type at boot once left a device in a reboot loop
# (it died inside rpi-resize-swap-file, with the 1 min watchdog armed). If
# this ever fails the device still boots, only without swap.
# /boot/firmware/no-zswap skips it.
ZSWAP_BIN=/usr/local/sbin/cardputer-zswap
ZSWAP_UNIT=/etc/systemd/system/cardputer-zswap
ZSWAP_FILE="$STATE_DIR/swapfile"
ZSWAP_MB=1024
ZSWAP_CLEANUP="/etc/tmpfiles.d/$TAG-swapfile.conf"
ZSWAP_OLD_CLEANUP="/etc/tmpfiles.d/$TAG-old-zswap.conf"
swap_active() { awk -v f="$1" '$1 == f { found = 1 } END { exit !found }' /proc/swaps; }
swap_state() {
  local c="/etc/rpi/swap.conf.d/$TAG.conf"
  [ -f /etc/rpi/swap.conf ] && [ -d /sys/module/zswap ] || { echo na; return; }
  [ -f "$c" ] || { echo off; return; }
  # "old": the zram setup of earlier versions, or a half-written one.
  # Applying upgrades it, undoing removes it.
  if grep -q '^Mechanism=none' "$c" && [ -x "$ZSWAP_BIN" ] && \
     systemctl is-enabled -q cardputer-zswap.timer 2>/dev/null; then echo on; else echo old; fi
}
swap_apply() {
  # a dropped SSH connection must not stop this half way
  trap '' HUP INT TERM PIPE
  mkdir -p /etc/rpi/swap.conf.d
  cat > "$ZSWAP_BIN" <<EOF
#!/bin/sh
# Written by cardputer-optimize. Started by cardputer-zswap.timer once the
# system is up, never during early boot: if anything here fails the device
# still starts, only without swap.
F=$ZSWAP_FILE
MB=$ZSWAP_MB
Z=/sys/module/zswap/parameters

# zswap in front of zram would compress every page twice. zram is only there
# until the first reboot after turning this on.
if awk '\$1 ~ /^\/dev\/zram/ { found = 1 } END { exit !found }' /proc/swaps; then
    echo N > \$Z/enabled 2>/dev/null
    echo "zram swap is still on: zswap stays off until the next reboot"
else
    echo zstd > \$Z/compressor 2>/dev/null || echo lz4 > \$Z/compressor 2>/dev/null
    # also write cold pages to the card before the pool is full
    echo Y > \$Z/shrinker_enabled 2>/dev/null
    echo Y > \$Z/enabled
fi

awk -v f="\$F" '\$1 == f { found = 1 } END { exit !found }' /proc/swaps && exit 0
if [ ! -f "\$F" ] || [ "\$(stat -c %s "\$F")" -ne \$((MB * 1024 * 1024)) ]; then
    mkdir -p "\${F%/*}"
    free_mb=\$(df --output=avail -m "\${F%/*}" | tail -1)
    if [ "\$free_mb" -lt \$((MB * 3)) ]; then
        echo "less than \$((MB * 3)) MB free on the card: no swap file"
        exit 0
    fi
    rm -f "\$F"
    (umask 077; fallocate -l \${MB}M "\$F") || { rm -f "\$F"; exit 0; }
    mkswap "\$F" >/dev/null || exit 0
fi
swapon -p 10 "\$F" 2>/dev/null || { mkswap "\$F" >/dev/null && swapon -p 10 "\$F"; } || true
exit 0
EOF
  chmod 755 "$ZSWAP_BIN"
  cat > "$ZSWAP_UNIT.service" <<EOF
# Written by cardputer-optimize.
[Unit]
Description=Turn on zswap and the swap file (after boot)
ConditionPathExists=!/boot/firmware/no-zswap

[Service]
Type=oneshot
ExecStart=$ZSWAP_BIN
TimeoutStartSec=120
EOF
  cat > "$ZSWAP_UNIT.timer" <<'EOF'
# Written by cardputer-optimize.
[Unit]
Description=Turn on zswap and the swap file 10 s after boot

[Timer]
OnBootSec=10s

[Install]
WantedBy=timers.target
EOF
  rm -f "$ZSWAP_CLEANUP"
  systemctl daemon-reload
  # The swap file must be running before rpi-swap is told to stop. If it
  # cannot start (card too full, no-zswap file, ...) nothing else changes and
  # the device keeps the swap it boots with now.
  systemctl start cardputer-zswap.service >/dev/null 2>&1 || true
  if ! swap_active "$ZSWAP_FILE" || ! systemctl enable cardputer-zswap.timer >/dev/null 2>&1; then
    log "swap: the zswap swap file did not start, nothing changed (see: journalctl -u cardputer-zswap)"
    swap_remove_units
    swap_drop_file
    trap - HUP INT TERM PIPE
    return 1
  fi
  sync
  # Before removing anything else, so that from here on every boot takes the
  # no-swap-at-boot path
  write_safely "/etc/rpi/swap.conf.d/$TAG.conf" <<'EOF'
# Written by cardputer-optimize.
# No swap from rpi-swap: cardputer-zswap.timer sets up zswap after boot.
[Main]
Mechanism=none
EOF
  # an earlier hand-made zswap setup (zswap-setup.timer) does the same job
  if [ -f /etc/systemd/system/zswap-setup.timer ]; then
    systemctl disable --now zswap-setup.timer >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/zswap-setup.timer /etc/systemd/system/zswap-setup.service \
          /usr/local/sbin/zswap-setup /etc/rpi/swap.conf.d/95-zswap.conf
    systemctl daemon-reload
  fi
  # Its swap file may hold hundreds of MB: rather than pull that through the
  # card now, keep it until the reboot and delete it during that boot
  if swap_active /var/lib/zswap/swapfile; then
    printf '# Written by cardputer-optimize.\nr /var/lib/zswap/swapfile\n' > "$ZSWAP_OLD_CLEANUP"
  else
    rm -f /var/lib/zswap/swapfile "$ZSWAP_OLD_CLEANUP"
    rmdir /var/lib/zswap 2>/dev/null || true
  fi
  # the stock swap file, unless zram still writes to it until the reboot
  if ! grep -qsv '^none$' /sys/block/zram*/backing_dev && ! swap_active /var/swap; then
    rm -f /var/swap
  fi
  remember swappiness.orig "$(cat /proc/sys/vm/swappiness)"
  printf '# Written by cardputer-optimize.\nvm.swappiness = 100\n' > "/etc/sysctl.d/$TAG.conf"
  sysctl -q -p "/etc/sysctl.d/$TAG.conf" 2>/dev/null || /sbin/sysctl -q -p "/etc/sysctl.d/$TAG.conf"
  sync
  # zram is still running: zswap turns on after the reboot
  if awk '$1 ~ /^\/dev\/zram/ { f = 1 } END { exit !f }' /proc/swaps; then need_reboot; fi
  trap - HUP INT TERM PIPE
}
swap_remove_units() {
  systemctl disable --now cardputer-zswap.timer >/dev/null 2>&1 || true
  rm -f "$ZSWAP_UNIT.timer" "$ZSWAP_UNIT.service" "$ZSWAP_BIN"
  systemctl daemon-reload
}
# after a failed apply: the file was only just turned on, so it is nearly empty
swap_drop_file() {
  local used avail
  if swap_active "$ZSWAP_FILE"; then
    # Taking the file away pulls its pages back into RAM: only when they fit
    used="$(awk -v f="$ZSWAP_FILE" '$1 == f { print $4 }' /proc/swaps)"
    avail="$(awk '$1 == "MemAvailable:" { print $2 }' /proc/meminfo)"
    if [ $((used + 65536)) -lt "$avail" ] && swapoff "$ZSWAP_FILE" 2>/dev/null; then
      rm -f "$ZSWAP_FILE"
    else
      printf '# Written by cardputer-optimize.\nr %s\n' "$ZSWAP_FILE" > "$ZSWAP_CLEANUP"
    fi
  else
    rm -f "$ZSWAP_FILE"
  fi
}
# Stock rpi-swap sizes and formats its swap file (/var/swap) during early boot.
# Do that work now, while the system is up, so the next boot finds the file
# ready and only repeats what every normal boot does.
# It only reads the [File] settings, which our drop-in does not set, so it can
# run while zswap is still the active setup.
swap_prepare_stock() {
  [ -x /usr/lib/rpi-swap/bin/rpi-resize-swap-file ] || return 0
  # never resize a file a running zram or swap is using (version 1.2 setup)
  if grep -qsv '^none$' /sys/block/zram*/backing_dev || swap_active /var/swap; then return 0; fi
  if /usr/lib/rpi-swap/bin/rpi-resize-swap-file >/dev/null 2>&1; then sync; return 0; fi
  log "swap: could not prepare the stock swap file, zswap kept"
  return 1
}
# write_safely FILE: stdin to FILE, so a power cut leaves the old or the new
# file, never an empty one (an empty swap drop-in means stock swap at boot)
write_safely() {
  cat > "$1.tmp" && sync "$1.tmp" && mv -f "$1.tmp" "$1" && sync "$(dirname "$1")"
}
swap_undo() {
  local orig
  trap '' HUP INT TERM PIPE
  # if the stock swap cannot be prepared, keep zswap rather than risk the boot
  swap_prepare_stock || { trap - HUP INT TERM PIPE; return 1; }
  rm -f "/etc/rpi/swap.conf.d/$TAG.conf" "/etc/sysctl.d/$TAG.conf"
  sync /etc/rpi/swap.conf.d
  swap_remove_units
  # pages already in the pool stay readable; new ones go straight to the file
  echo N > /sys/module/zswap/parameters/enabled 2>/dev/null || true
  orig="$(recall swappiness.orig)"
  echo "${orig:-60}" > /proc/sys/vm/swappiness
  forget swappiness.orig
  # The stock swap only starts at the next boot: keep using the file until
  # then, and delete it during that boot, before anything can use it
  if swap_active "$ZSWAP_FILE"; then
    printf '# Written by cardputer-optimize.\nr %s\n' "$ZSWAP_FILE" > "$ZSWAP_CLEANUP"
  else
    rm -f "$ZSWAP_FILE"
  fi
  sync
  need_reboot
  trap - HUP INT TERM PIPE
}

# --- wifi
wifi_file="/etc/NetworkManager/conf.d/$TAG-wifi.conf"
iw_bin() { command -v iw 2>/dev/null || { [ -x /sbin/iw ] && echo /sbin/iw; } || true; }
wifi_state() {
  if [ ! -d /etc/NetworkManager/conf.d ] || [ ! -e /sys/class/net/wlan0 ]; then echo na; return; fi
  if [ -f "$wifi_file" ]; then echo on; else echo off; fi
}
wifi_apply() {
  local iw
  printf '# Written by cardputer-optimize.\n[connection]\nwifi.powersave = 2\n' > "$wifi_file"
  iw="$(iw_bin)"
  if [ -n "$iw" ]; then "$iw" dev wlan0 set power_save off 2>/dev/null || true; fi
}
wifi_undo() {
  local iw
  rm -f "$wifi_file"
  iw="$(iw_bin)"
  if [ -n "$iw" ]; then "$iw" dev wlan0 set power_save on 2>/dev/null || true; fi
}

# --- reconnect
# NetworkManager stops retrying after a handful of failed association attempts.
# The BCM43439 on this board sometimes misses the first association after a
# resume or a power blip, so the device can stay offline until it is poked by
# hand. Two independent things cause that: the retry limit and the lack of any
# recovery once NetworkManager has given up. This tweak removes both.
reconnect_wd=/usr/local/bin/$TAG-wifi-watchdog
reconnect_unit=/etc/systemd/system/$TAG-wifi-watchdog
reconnect_con() {
  local con
  con="$(nmcli -t -f NAME,TYPE,DEVICE con show 2>/dev/null |
    awk -F: '$2=="802-11-wireless" && $3=="wlan0" {print $1; exit}')"
  # No active Wi-Fi right now: still harden the saved profile that will be used.
  [ -n "$con" ] || con="$(nmcli -t -f NAME,TYPE con show 2>/dev/null |
    awk -F: '$2=="802-11-wireless" {print $1; exit}')"
  printf '%s' "$con"
}
reconnect_state() {
  have nmcli || { echo na; return; }
  [ -e /sys/class/net/wlan0 ] || { echo na; return; }
  if systemctl is-enabled -q "$TAG-wifi-watchdog.timer" 2>/dev/null; then echo on; else echo off; fi
}
reconnect_apply() {
  local con
  con="$(reconnect_con)"
  if [ -n "$con" ]; then
    remember reconnect.con "$con"
    remember reconnect.retries "$(nmcli -g connection.autoconnect-retries con show "$con" 2>/dev/null || true)"
    nmcli con mod "$con" connection.autoconnect yes connection.autoconnect-retries 0 >/dev/null 2>&1 || true
  fi
  cat > "$reconnect_wd" <<'WDEOS'
#!/bin/sh
# Written by cardputer-optimize. Reconnect Wi-Fi when the gateway stops
# answering: two probes 2 s apart, so a single lost ping is not enough.
GW=$(ip route | awk '/^default/ {print $3; exit}')
[ -n "$GW" ] || exit 0
ping -c1 -W2 "$GW" >/dev/null 2>&1 && exit 0
sleep 2
ping -c1 -W2 "$GW" >/dev/null 2>&1 && exit 0
logger -t cardputer-optimize "Wi-Fi watchdog: $GW unreachable, reconnecting wlan0"
nmcli device disconnect wlan0 >/dev/null 2>&1
sleep 2
nmcli device connect wlan0 >/dev/null 2>&1 || systemctl restart NetworkManager
WDEOS
  chmod +x "$reconnect_wd"
  cat > "$reconnect_unit.service" <<'WDEOS'
[Unit]
Description=cardputer-optimize Wi-Fi watchdog
After=NetworkManager.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/90-cardputer-optimize-wifi-watchdog
WDEOS
  cat > "$reconnect_unit.timer" <<'WDEOS'
[Unit]
Description=Run the cardputer-optimize Wi-Fi watchdog every minute

[Timer]
OnBootSec=90
OnUnitActiveSec=60

[Install]
WantedBy=timers.target
WDEOS
  systemctl daemon-reload
  systemctl enable --now "$TAG-wifi-watchdog.timer" >/dev/null 2>&1
}
reconnect_undo() {
  local con retries
  systemctl disable --now "$TAG-wifi-watchdog.timer" >/dev/null 2>&1 || true
  rm -f "$reconnect_unit.service" "$reconnect_unit.timer" "$reconnect_wd"
  systemctl daemon-reload
  con="$(recall reconnect.con)"
  retries="$(recall reconnect.retries)"
  if [ -n "$con" ] && [ -n "$retries" ]; then
    nmcli con mod "$con" connection.autoconnect-retries "$retries" >/dev/null 2>&1 || true
  fi
  forget reconnect.con
  forget reconnect.retries
}

# --- services
SERVICE_UNITS="rpcbind.socket rpcbind.service nfs-blkmap.service"
services_state() {
  if [ -f "$STATE_DIR/services.orig" ]; then echo on; return; fi
  if [ "$(systemctl is-enabled packagekit.service 2>/dev/null)" = masked ]; then echo on; else echo off; fi
}
services_apply() {
  local u list=""
  for u in $SERVICE_UNITS; do
    if [ "$(systemctl is-enabled "$u" 2>/dev/null)" = enabled ]; then list="$list $u"; fi
  done
  remember services.orig "enabled:$list packagekit:$(systemctl is-enabled packagekit.service 2>/dev/null || true)"
  for u in $SERVICE_UNITS; do
    if unit_exists "$u"; then systemctl disable --now "$u" >/dev/null 2>&1 || true; fi
  done
  if unit_exists packagekit.service; then
    systemctl stop packagekit.service >/dev/null 2>&1 || true
    systemctl mask packagekit.service >/dev/null 2>&1 || true
  fi
}
services_undo() {
  local orig u list pk
  orig="$(recall services.orig)"
  if [ -n "$orig" ]; then
    list="$(printf '%s' "$orig" | sed 's/^enabled:\(.*\) packagekit:.*$/\1/')"
    pk="$(printf '%s' "$orig" | sed 's/^.* packagekit://')"
  else
    list="$SERVICE_UNITS"; pk=static
  fi
  if [ "$pk" != masked ]; then systemctl unmask packagekit.service >/dev/null 2>&1 || true; fi
  for u in $list; do
    if unit_exists "$u"; then systemctl enable "$u" >/dev/null 2>&1 || true; fi
  done
  forget services.orig
  need_reboot
}

# --- usb
usb_rule="/etc/udev/rules.d/$TAG-usb-lan.rules"
usb_lan_path() {
  local d
  for d in /sys/bus/usb/devices/*; do
    if [ "$(cat "$d/idVendor" 2>/dev/null)" = "$USB_LAN_VENDOR" ] && \
       [ "$(cat "$d/idProduct" 2>/dev/null)" = "$USB_LAN_PRODUCT" ]; then echo "$d"; return 0; fi
  done
  return 1
}
usb_state() {
  if [ -f "$usb_rule" ]; then echo on; return; fi
  if usb_lan_path >/dev/null; then echo off; else echo na; fi
}
usb_apply() {
  local d
  cat > "$usb_rule" <<EOF
# Written by cardputer-optimize.
# Let the idle USB LAN adapter sleep. While it is awake the USB controller
# takes about 8000 interrupts a second. Other USB devices are not affected.
ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="$USB_LAN_VENDOR", ATTR{idProduct}=="$USB_LAN_PRODUCT", TEST=="power/control", ATTR{power/control}="auto"
EOF
  udevadm control --reload 2>/dev/null || true
  if d="$(usb_lan_path)"; then echo auto > "$d/power/control" 2>/dev/null || true; fi
}
usb_undo() {
  local d
  rm -f "$usb_rule"
  udevadm control --reload 2>/dev/null || true
  if d="$(usb_lan_path)"; then echo on > "$d/power/control" 2>/dev/null || true; fi
}

# --- audio
audio_file() { echo "$TARGET_HOME/.config/pipewire/pipewire.conf.d/$TAG.conf"; }
audio_state() {
  have pipewire || { echo na; return; }
  if [ -f "$(audio_file)" ]; then echo on; else echo off; fi
}
audio_apply() {
  local f
  f="$(audio_file)"
  sudo -u "$TARGET_USER" mkdir -p "$(dirname "$f")"
  cat > "$f" <<'EOF'
# Written by cardputer-optimize.
# The launcher keeps an audio stream open with a 5 ms buffer (200 wakeups a
# second). A 43 ms buffer cuts launcher + pipewire CPU to about a quarter.
context.properties = {
    default.clock.min-quantum = 2048
    default.clock.quantum     = 2048
}
EOF
  chown "$TARGET_USER:" "$f"
  need_reboot
}
audio_undo() {
  rm -f "$(audio_file)"
  need_reboot
}

# --- desktop
# Without the desktop there is no active local login session, and the stock
# polkit rules only let an active session save Wi-Fi networks: the launcher
# then shows "Wi-Fi service unavailable" for any network not already saved.
# This rule gives netdev members the same rights without that session.
desktop_polkit="/etc/polkit-1/rules.d/$TAG-wifi.rules"
desktop_state() {
  case "$(systemctl get-default 2>/dev/null)" in
    multi-user.target) if [ -f "$desktop_polkit" ]; then echo on; else echo off; fi ;;
    graphical.target)  echo off ;;
    *)                 echo na ;;
  esac
}
desktop_apply() {
  remember desktop.userconfig "$(systemctl is-enabled userconfig.service 2>/dev/null || true)"
  mkdir -p "$(dirname "$desktop_polkit")"
  cat > "$desktop_polkit" <<'EOF'
// Written by cardputer-optimize.
// Let the launcher add and join Wi-Fi networks without a desktop session.
polkit.addRule(function(action, subject) {
    var ids = [
        "org.freedesktop.NetworkManager.network-control",
        "org.freedesktop.NetworkManager.settings.modify.system",
        "org.freedesktop.NetworkManager.settings.modify.own",
        "org.freedesktop.NetworkManager.wifi.scan",
        "org.freedesktop.NetworkManager.enable-disable-wifi"
    ];
    if (ids.indexOf(action.id) >= 0 && subject.isInGroup("netdev")) {
        return polkit.Result.YES;
    }
});
EOF
  chmod 644 "$desktop_polkit"
  systemctl set-default multi-user.target >/dev/null 2>&1
  # Without a desktop, userconfig.service opens a "rename user" dialog on a
  # hidden console and waits forever: boot never finishes and typing on the
  # device keyboard could rename the user.
  if unit_exists userconfig.service; then
    systemctl disable userconfig.service >/dev/null 2>&1 || true
    systemctl kill userconfig.service >/dev/null 2>&1 || true
    systemctl stop userconfig.service >/dev/null 2>&1 || true
  fi
  if systemctl is-active -q lightdm.service 2>/dev/null; then
    systemctl stop lightdm.service
    sleep 3
    # the launcher only repaints what changes, so restart it to redraw the LCD
    if as_user systemctl --user cat APPLaunch.service >/dev/null 2>&1; then
      as_user systemctl --user restart APPLaunch.service >/dev/null 2>&1 || true
    fi
  fi
}
desktop_undo() {
  local uc
  systemctl set-default graphical.target >/dev/null 2>&1
  rm -f "$desktop_polkit"
  uc="$(recall desktop.userconfig)"
  if [ -z "$uc" ] || [ "$uc" = enabled ]; then
    if unit_exists userconfig.service; then systemctl enable userconfig.service >/dev/null 2>&1 || true; fi
  fi
  forget desktop.userconfig
  need_reboot
}

# ------------------------------------------------------- apply / undo glue ---

is_tweak() { case " $TWEAKS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

# Prints one result line. Returns 0 when the tweak ends up in the wanted state.
apply_tweak() {
  local id="$1" st
  st="$("${id}_state")"
  case "$st" in
    na) say "  -  $(tweak_label "$id"): $(t res.na)"; return 0 ;;
    on) say "  =  $(tweak_label "$id"): $(t res.already_on)"; return 0 ;;
  esac
  if "${id}_apply" && [ "$("${id}_state")" = on ]; then
    log "apply $id ok"
    say "  +  $(tweak_label "$id"): $(t res.turned_on)"
  else
    log "apply $id FAILED"
    say "  !  $(tweak_label "$id"): $(t res.failed)"
    return 1
  fi
}

undo_tweak() {
  local id="$1" st
  st="$("${id}_state")"
  case "$st" in
    na)  return 0 ;;
    off) say "  =  $(tweak_label "$id"): $(t res.already_off)"; return 0 ;;
  esac
  if "${id}_undo" && [ "$("${id}_state")" != on ]; then
    log "undo $id ok"
    say "  -  $(tweak_label "$id"): $(t res.undone)"
  else
    log "undo $id FAILED"
    say "  !  $(tweak_label "$id"): $(t res.undo_failed)"
    return 1
  fi
}

reboot_note() {
  if reboot_pending; then
    say ""
    say "$(t reboot.finish)"
  fi
}

# ----------------------------------------------------------------- status ---

mem_field() { awk -v k="$1:" '$1==k{printf "%d", $2/1024}' /proc/meminfo; }

# Read from the package file: starting Claude Code just to ask takes seconds.
claude_version() {
  if [ -x "$CLAUDE_BIN" ] && [ -f "$CLAUDE_DIR/package.json" ]; then
    sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$CLAUDE_DIR/package.json" | head -1
  fi
}
# A finished claude that its parent never collected stays listed as a zombie
# (the M5 app launcher leaves them); it is not running and must not block us.
claude_running() { ps -C claude -o stat= 2>/dev/null | grep -qv '^Z'; }
claude_starts() { sudo -u "$TARGET_USER" -H "$CLAUDE_BIN" --version 2>/dev/null | grep -q .; }
node_bin() {
  if [ -x "$NODE_DIR/bin/node" ]; then echo "$NODE_DIR/bin/node"; else command -v node 2>/dev/null || true; fi
}

# row LABEL VALUE: labels padded by display width so every language lines up
row() { local l="$1" w; w="$(width "$l")"; printf '%s%*s : %s\n' "$l" $((12 - w)) '' "$2"; }

status_text() {
  local id st mark gpu="" boot nb cv zv mem
  if have vcgencmd; then gpu="$(vcgencmd get_mem gpu 2>/dev/null | cut -d= -f2)"; fi
  boot="$(systemctl is-system-running 2>/dev/null || true)"
  case "$boot" in
    running)  boot="$(t st.boot_running)" ;;
    starting) boot="$(t st.boot_starting)" ;;
    degraded) boot="$(t st.boot_degraded)" ;;
  esac
  nb="$(node_bin)"
  cv="$(claude_version)"
  mem="$(t st.memval "$(mem_field MemTotal)" "$(mem_field MemAvailable)")"
  [ -n "$gpu" ] && mem="$mem ($(t st.graphics) $gpu)"
  row "$(t st.device)" "$(device_model)"
  row "$(t st.memory)" "$mem"
  row "Swap" "$(t st.swapval "$(( $(mem_field SwapTotal) - $(mem_field SwapFree) ))" "$(mem_field SwapTotal)")"
  row "$(t st.startup)" "$boot"
  if [ -n "$nb" ]; then row "Node.js" "$("$nb" -v 2>/dev/null)"; else row "Node.js" "$(t st.not_installed)"; fi
  row "Claude Code" "${cv:-$(t st.not_installed)}"
  zv="$(deb_version zeroterm)"
  row "ZeroTerm" "${zv:-$(t st.not_installed)}"
  zv="$(deb_version zerobrowser)"
  row "ZeroBrowser" "${zv:-$(t st.not_installed)}"
  zv="$(deb_version vnimed)"
  row "vnimed" "${zv:-$(t st.not_installed)}"
  say "$(t st.opts)"
  for id in $TWEAKS; do
    st="$("${id}_state")"
    case "$st" in
      on)  mark="[ ON  ]" ;;
      off) mark="[ off ]" ;;
      old) mark="[ old ]" ;;
      *)   mark="[ n/a ]" ;;
    esac
    say " $mark $(tweak_label "$id")"
  done
  if reboot_pending; then
    say ""
    say "$(t st.reboot_needed)"
  fi
}

# ----------------------------------------------------------------- backup ---

do_backup() {
  local dest f name
  dest="$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$dest"
  for f in "$(boot_cfg || true)" /boot/firmware/cmdline.txt /etc/rpi/swap.conf \
           "/etc/rpi/swap.conf.d/$TAG.conf" "/etc/sysctl.d/$TAG.conf" "$wifi_file" \
           "$usb_rule" "$(audio_file)" /etc/lightdm/lightdm.conf /etc/fstab "$CLAUDE_BIN" \
           "$ZSWAP_BIN" "$ZSWAP_UNIT.timer"; do
    if [ -n "$f" ] && [ -f "$f" ]; then
      name="$(printf '%s' "$f" | sed 's|^/||; s|/|__|g')"
      cp "$f" "$dest/$name"
    fi
  done
  {
    echo "# $(date -Is)  $(uname -r)  cardputer-optimize $VERSION"
    echo "default target: $(systemctl get-default)"
    echo
    ( UI_LANG=en; TR=(); status_text )
    echo
    echo "## enabled and masked units"
    systemctl list-unit-files --state=enabled,masked --no-legend 2>/dev/null | awk '{print $1, $2}'
  } > "$dest/system-state.txt"
  log "backup $dest"
  echo "$dest"
}

# ------------------------------------------------------------ Claude Code ---

install_node() {
  local arch ver file tmp sums b
  case "$(uname -m)" in
    aarch64) arch=arm64 ;;
    armv7l)  arch=armv7l ;;
    x86_64)  arch=x64 ;;
    *) say "$(t node.unsupported "$(uname -m)")"; return 1 ;;
  esac
  have curl || { say "$(t node.no_curl)"; return 1; }
  say "$(t node.lookup)"
  ver="$(curl -fsSL https://nodejs.org/dist/index.json | grep -o '"version":"v22[^"]*"' | head -1 | cut -d'"' -f4)"
  [ -n "$ver" ] || { say "$(t node.no_reach)"; return 1; }
  file="node-$ver-linux-$arch.tar.xz"
  tmp="$(mktemp -d /var/tmp/cardputer-node.XXXXXX)"
  say "$(t dl.doing "$file")"
  if ! curl -fSL --progress-bar -o "$tmp/$file" "https://nodejs.org/dist/$ver/$file"; then
    rm -rf "$tmp"; say "$(t dl.failed)"; return 1
  fi
  sums="$(curl -fsSL "https://nodejs.org/dist/$ver/SHASUMS256.txt" | grep " $file\$")"
  if [ -z "$sums" ] || ! (cd "$tmp" && printf '%s\n' "$sums" | sha256sum -c - >/dev/null 2>&1); then
    rm -rf "$tmp"; say "$(t dl.bad_sum)"; return 1
  fi
  rm -rf "$NODE_DIR.new"; mkdir -p "$NODE_DIR.new"
  if ! tar -xJf "$tmp/$file" -C "$NODE_DIR.new" --strip-components=1; then
    rm -rf "$tmp" "$NODE_DIR.new"; say "$(t node.unpack_fail)"; return 1
  fi
  rm -rf "$NODE_DIR"; mv "$NODE_DIR.new" "$NODE_DIR"; rm -rf "$tmp"
  for b in node npm npx; do ln -sf "$NODE_DIR/bin/$b" "/usr/local/bin/$b"; done
  log "install node $ver"
  say "$(t node.installed "$("$NODE_DIR/bin/node" -v)")"
}

write_claude_launcher() {
  local nb
  nb="$(node_bin)"
  rm -f "$CLAUDE_BIN"
  # Builds that bundle React's development reconciler record a performance
  # entry for every component render, and Node keeps them all: about 10 MB a
  # minute in a working session. React only does it when console.timeStamp
  # exists as the program loads, so take it away first.
  # CLAUDE_REACT_PERF_TRACKS=1 leaves it alone.
  cat > "$CLAUDE_DIR/no-react-perf.cjs" <<'EOJS'
if (process.env.CLAUDE_REACT_PERF_TRACKS !== '1') console.timeStamp = undefined;
EOJS
  chmod 644 "$CLAUDE_DIR/no-react-perf.cjs"
  cat > "$CLAUDE_BIN" <<EOF
#!/bin/sh
# Written by cardputer-optimize. Low-memory launcher for Claude Code.
# Make the C library hand freed memory back to the system.
export MALLOC_ARENA_MAX=1 MALLOC_TRIM_THRESHOLD_=131072 MALLOC_MMAP_THRESHOLD_=65536 MALLOC_TOP_PAD_=65536
# A long conversation keeps every message it draws in memory. Draw the last 15
# instead of 200 (PgUp brings older ones back a page at a time) and keep a
# smaller text cache: about 16 MB less on a long
# session. Builds without these settings ignore them; set your own to override.
export CLAUDE_CODE_MAX_RENDERED_MESSAGES="\${CLAUDE_CODE_MAX_RENDERED_MESSAGES:-15}"
export CLAUDE_CODE_CHAR_CACHE_LINES="\${CLAUDE_CODE_CHAR_CACHE_LINES:-2048}"
# Node caps its memory at about 256 MB on this device and aborts a long session
# with "JavaScript heap out of memory". Allow ${HEAP_MB} MB; the excess goes to swap.
# Interpreter only, sized for memory: the JIT tiers cost about 10 MB here and
# the work is network-bound. (Not --lite-mode/--jitless: they turn WebAssembly
# off, which Node needs for HTTP.) CLAUDE_NO_V8FLAGS=1 runs without them.
FLAGS="--no-opt --no-maglev --no-sparkplug --optimize-for-size --max-lazy"
[ -n "\$CLAUDE_NO_V8FLAGS" ] && FLAGS=
# Node keeps the compiled program on disk, but writes it only on a clean exit
# and only for one set of flags. A start without it holds about 65 MB more for
# the whole session, so build it first with a quick --version run whenever the
# flags, the build or Node changed.
P="\${XDG_CACHE_HOME:-\$HOME/.cache}/claude-code/primed"
S="\$FLAGS \$(stat -c %Y $CLAUDE_DIR/_bundle.js $nb 2>/dev/null | tr '\n' ' ')"
if [ "\$(cat "\$P" 2>/dev/null)" != "\$S" ]; then
  mkdir -p "\${P%/*}" 2>/dev/null
  $nb \$FLAGS --max-old-space-size=$HEAP_MB --require $CLAUDE_DIR/no-react-perf.cjs $CLAUDE_DIR/cli.js --version >/dev/null 2>&1 && echo "\$S" > "\$P"
fi
exec $nb \$FLAGS --max-old-space-size=$HEAP_MB --require $CLAUDE_DIR/no-react-perf.cjs $CLAUDE_DIR/cli.js "\$@"
EOF
  chmod 755 "$CLAUDE_BIN"
}

# install_claude [tarball path or URL]; with no argument, downloads the build
# published with this toolkit.
install_claude() {
  local src="${1:-}" tmp tarball root sum want
  if [ -z "$(node_bin)" ]; then
    say "$(t cl.need_node)"
    install_node || return 1
  fi
  if claude_running; then say "$(t cl.running)"; return 1; fi
  tmp="$(mktemp -d /var/tmp/cardputer-claude.XXXXXX)"
  tarball="$tmp/claude.tar.gz"
  if [ -z "$src" ]; then
    if [ "$(uname -m)" != aarch64 ]; then rm -rf "$tmp"; say "$(t cl.arm64_only)"; return 1; fi
    say "$(t cl.downloading)"
    if ! curl -fSL --progress-bar -o "$tarball" "$RELEASE_URL/$CLAUDE_ASSET"; then
      rm -rf "$tmp"; say "$(t dl.failed_net)"; return 1
    fi
    # sha256sum marks binary-mode lines with '*' before the name
    want="$(curl -fsSL "$RELEASE_URL/SHA256SUMS" | awk -v f="$CLAUDE_ASSET" '{n=$2; sub(/^\*/, "", n)} n==f{print $1}')"
    sum="$(sha256sum "$tarball" | cut -d' ' -f1)"
    if [ -z "$want" ] || [ "$want" != "$sum" ]; then
      rm -rf "$tmp"; say "$(t dl.bad_sum)"; return 1
    fi
  else
    case "$src" in
      http://*|https://*)
        say "$(t dl.doing "$src")"
        if ! curl -fSL --progress-bar -o "$tarball" "$src"; then
          rm -rf "$tmp"; say "$(t dl.failed)"; return 1
        fi ;;
      *)
        if [ ! -f "$src" ]; then rm -rf "$tmp"; say "$(t cl.not_found "$src")"; return 1; fi
        cp "$src" "$tarball" ;;
    esac
  fi
  mkdir "$tmp/x"
  if ! tar -xzf "$tarball" -C "$tmp/x" 2>/dev/null; then
    rm -rf "$tmp"; say "$(t cl.bad_archive)"; return 1
  fi
  root="$(find "$tmp/x" -maxdepth 2 -name cli.js -printf '%h\n' | head -1)"
  if [ -z "$root" ] || [ ! -f "$root/_bundle.js" ]; then
    rm -rf "$tmp"; say "$(t cl.not_build)"; return 1
  fi
  rm -rf "$CLAUDE_DIR.prev"
  if [ -d "$CLAUDE_DIR" ]; then mv "$CLAUDE_DIR" "$CLAUDE_DIR.prev"; fi
  mv "$root" "$CLAUDE_DIR"
  rm -rf "$tmp"
  chown -R root:root "$CLAUDE_DIR"
  chmod 755 "$CLAUDE_DIR/cli.js"
  # archives made on Windows lose the executable bit
  find "$CLAUDE_DIR/vendor" -type f \( -name rg -o -name apply-seccomp \) -exec chmod 755 {} + 2>/dev/null || true
  write_claude_launcher
  # bytecode cached for the previous build is useless now
  rm -rf "$TARGET_HOME/.cache/claude-code/v8-compile-cache"
  if ! claude_starts; then
    say "$(t cl.rollback)"
    rm -rf "$CLAUDE_DIR"
    if [ -d "$CLAUDE_DIR.prev" ]; then mv "$CLAUDE_DIR.prev" "$CLAUDE_DIR"; fi
    return 1
  fi
  rm -rf "$CLAUDE_DIR.prev"
  log "install claude $(claude_version)"
  say "$(t cl.installed "$(claude_version)")"
  say "$(t cl.how_start)"
}

remove_claude() {
  if claude_running; then say "$(t cl.running)"; return 1; fi
  rm -rf "$CLAUDE_DIR" "$CLAUDE_DIR.prev" "$CLAUDE_BIN" "$TARGET_HOME/.cache/claude-code"
  log "remove claude"
  say "$(t cl.removed)"
}

# Start Claude Code in a hidden terminal for a while and report its memory.
measure_claude() {
  local settle=45 pid line
  [ -x "$CLAUDE_BIN" ] || { say "$(t cl.missing)"; return 1; }
  have script || { say "$(t cl.no_script)"; return 1; }
  if claude_running; then say "$(t cl.running)"; return 1; fi
  say "$(t cl.waiting "$settle")"
  (cd "$TARGET_HOME" && sudo -u "$TARGET_USER" -H script -qfc "timeout $((settle + 10)) $CLAUDE_BIN" /dev/null >/dev/null 2>&1 </dev/null) &
  sleep "$settle"
  pid="$(ps -C claude -o pid=,stat= | awk '$2 !~ /^Z/{p=$1} END{print p}')"
  if [ -z "$pid" ]; then say "$(t cl.not_stay)"; wait; return 1; fi
  line="$(awk '/^Rss:/{r=$2}/^Swap:/{s=$2}END{printf "%d %d", r/1024, s/1024}' "/proc/$pid/smaps_rollup")"
  wait
  say "$(t cl.uses "${line% *}" "${line#* }")"
  say "$(t cl.real_session)"
}

# ------------------------------------------- ZeroTerm, ZeroBrowser, vnimed ---
# All are .deb packages published as GitHub releases. Each app has a text key
# prefix: zt (zeroterm), zb (zerobrowser) and vn (vnimed, the system-wide
# Vietnamese input daemon). Text that is the same for all lives under zt.

app_pkg()  { case "$1" in zt) echo zeroterm ;; zb) echo zerobrowser ;; vn) echo vnimed ;; esac; }
app_repo() { case "$1" in zt) echo "$ZT_REPO" ;; zb) echo "$ZB_REPO" ;; vn) echo "$VN_REPO" ;; esac; }

# deb_version PKG: "0.1.0" when installed, empty otherwise
deb_version() {
  local s
  s="$(dpkg-query -W -f='${db:Status-Status} ${Version}' "$1" 2>/dev/null || true)"
  case "$s" in installed\ *) echo "${s#installed }" ;; esac
}

# The launcher reads its app list only at start. ZeroTerm and ZeroBrowser run
# under the launcher, so restarting it closes them, and this script with them
# when it was started from ZeroTerm.
refresh_launcher() {
  local p
  as_user systemctl --user cat APPLaunch.service >/dev/null 2>&1 || return 0
  for p in zt zb; do
    if pgrep -x "$(app_pkg "$p")" >/dev/null 2>&1; then
      say "$(t "$p.launcher_later")"
      return 0
    fi
  done
  as_user systemctl --user restart APPLaunch.service >/dev/null 2>&1 || true
  say "$(t zt.launcher_restarted)"
}

# gh_latest_deb REPO PKG: prints "version url sha256" for the arm64 .deb of the
# latest release.
gh_latest_deb() {
  curl -fsSL "https://api.github.com/repos/$1/releases/latest" 2>/dev/null | python3 -I -c '
import json, sys
pkg = sys.argv[1]
r = json.load(sys.stdin)
for a in r.get("assets", []):
    if a["name"].startswith(pkg + "_") and a["name"].endswith("_arm64.deb"):
        d = (a.get("digest") or "")
        print(r["tag_name"].lstrip("v"), a["browser_download_url"], d[7:] if d.startswith("sha256:") else "-")
        break
' "$2" 2>/dev/null
}

# install_app zt|zb [deb path or URL]; with no source, the latest GitHub release.
install_app() {
  local p="$1" src="${2:-}" pkg repo tmp deb info ver url want cur
  pkg="$(app_pkg "$p")"; repo="$(app_repo "$p")"
  have apt-get || return 1
  tmp="$(mktemp -d "/var/tmp/cardputer-$p.XXXXXX")"
  chmod 755 "$tmp"   # apt reads the file as its own unprivileged user
  deb="$tmp/$pkg.deb"
  if [ -z "$src" ]; then
    if [ "$(uname -m)" != aarch64 ]; then rm -rf "$tmp"; say "$(t "$p.arm64_only")"; return 1; fi
    say "$(t "$p.checking")"
    info="$(gh_latest_deb "$repo" "$pkg")"
    if [ -z "$info" ]; then
      rm -rf "$tmp"
      if curl -fsS -o /dev/null "https://api.github.com/repos/$repo" 2>/dev/null; then say "$(t "$p.no_asset")"; else say "$(t zt.no_reach)"; fi
      return 1
    fi
    read -r ver url want <<<"$info"
    cur="$(deb_version "$pkg")"
    if [ -n "$cur" ] && dpkg --compare-versions "$cur" ge "$ver"; then rm -rf "$tmp"; say "$(t "$p.up_to_date" "$cur")"; return 0; fi
    if [ "$want" = - ]; then rm -rf "$tmp"; say "$(t zt.no_digest)"; return 1; fi
    say "$(t dl.doing "$(basename "$url")")"
    if ! curl -fSL --progress-bar -o "$deb" "$url"; then rm -rf "$tmp"; say "$(t dl.failed_net)"; return 1; fi
    if [ "$(sha256sum "$deb" | cut -d' ' -f1)" != "$want" ]; then rm -rf "$tmp"; say "$(t dl.bad_sum)"; return 1; fi
  else
    case "$src" in
      http://*|https://*)
        say "$(t dl.doing "$src")"
        if ! curl -fSL --progress-bar -o "$deb" "$src"; then rm -rf "$tmp"; say "$(t dl.failed)"; return 1; fi ;;
      *)
        if [ ! -f "$src" ]; then rm -rf "$tmp"; say "$(t cl.not_found "$src")"; return 1; fi
        cp "$src" "$deb" ;;
    esac
  fi
  chmod 644 "$deb"
  if [ "$(dpkg-deb -f "$deb" Package 2>/dev/null)" != "$pkg" ]; then
    rm -rf "$tmp"; say "$(t "$p.not_deb")"; return 1
  fi
  # apt pulls in missing dependencies (libqrencode4; Chromium's engine and
  # ffmpeg for zerobrowser). Its exit code can be spoiled by unrelated hooks,
  # so check the package state instead. Stale package lists make dependency
  # downloads fail, so refresh them once and try again.
  [ "$p" = zb ] && say "$(t zb.deps)"
  apt-get install -y --allow-downgrades "$deb"
  if [ "$(deb_version "$pkg")" != "$(dpkg-deb -f "$deb" Version)" ]; then
    apt-get update && apt-get install -y --allow-downgrades "$deb"
  fi
  rm -rf "$tmp"
  ver="$(deb_version "$pkg")"
  if [ -z "$ver" ]; then say "$(t "$p.install_fail")"; return 1; fi
  log "install $pkg $ver"
  say ""
  say "$(t "$p.installed" "$ver")"
  [ "$p" = vn ] || refresh_launcher     # vnimed is a service, not a launcher app
  say "$(t "$p.open_hint")"
}

remove_app() {
  local p="$1" pkg
  pkg="$(app_pkg "$p")"
  if [ -z "$(deb_version "$pkg")" ]; then say "$(t "$p.missing")"; return 0; fi
  apt-get remove -y "$pkg"
  if [ -n "$(deb_version "$pkg")" ]; then return 1; fi
  log "remove $pkg"
  say ""
  say "$(t "$p.removed")"
  [ "$p" = vn ] || refresh_launcher
}

# ------------------------------------------------- Alt+Tab launcher build ---
# The launcher is built from source on the device by the repository's own
# scripts/device_launcher.sh, which keeps a backup of the original files.

ls_dir() { echo "$TARGET_HOME/cardputerzero-launcher"; }
ls_tool() { echo "$(ls_dir)/scripts/device_launcher.sh"; }
ls_installed() { [ -e /usr/share/APPLaunch/bin/M5CardputerZero-APPLaunch.orig ]; }

ls_fetch() {
  local d; d="$(ls_dir)"
  have git || { say "$(t ls.no_git)"; return 1; }
  say "$(t ls.fetching)"
  if [ ! -d "$d/.git" ]; then
    as_user git clone --depth 1 --branch "$LS_BRANCH" "$LS_REPO" "$d" || { say "$(t ls.fetch_fail)"; return 1; }
  elif [ -n "$(as_user git -C "$d" status --porcelain --untracked-files=no)" ]; then
    say "$(t ls.dirty "$d")"
  elif [ "$(as_user git -C "$d" rev-parse --abbrev-ref HEAD)" = "$LS_BRANCH" ]; then
    as_user git -C "$d" pull --ff-only || say "$(t ls.fetch_fail)"
  fi
  [ -x "$(ls_tool)" ] || { say "$(t ls.fetch_fail)"; return 1; }
}

install_launcher() {
  ls_fetch || return 1
  if ! "$(ls_tool)" build; then say "$(t ls.build_fail)"; return 1; fi
  "$(ls_tool)" install || return 1
  log "install alt-tab launcher"
  say ""
  say "$(t ls.installed)"
}

remove_launcher() {
  if ! ls_installed || [ ! -x "$(ls_tool)" ]; then say "$(t ls.no_backup)"; return 0; fi
  "$(ls_tool)" rollback || return 1
  log "restore original launcher"
  say ""
  say "$(t ls.restored)"
}

# -------------------------------------------------------------------- TUI ---

COMPACT=0
FITTED=()

# dims [TEXT]: dialog size for this terminal, and list height below TEXT.
# Under 64x20 (ZeroTerm on the device's own screen is about 53x14) dialogs
# take the whole screen and lists use short labels.
dims() {
  local r c n
  read -r r c < <(stty size 2>/dev/null || echo "24 80")
  [ "${r:-0}" -gt 0 ] 2>/dev/null || r=24
  [ "${c:-0}" -gt 0 ] 2>/dev/null || c=80
  if [ "$c" -lt 64 ] || [ "$r" -lt 20 ]; then
    COMPACT=1; H=$r; W=$c
  else
    COMPACT=0
    H=$((r - 2)); [ "$H" -gt 22 ] && H=22
    W=$((c - 4)); [ "$W" -gt 76 ] && W=76
  fi
  [ "$H" -lt 8 ] && H=8
  [ "$W" -lt 30 ] && W=30
  n=1
  [ -n "${1:-}" ] && n="$(text_lines "$1" $((W - 4)))"
  # borders, blank lines and buttons take 6 rows besides the text and the list
  MH=$((H - 6 - n)); [ "$MH" -lt 2 ] && MH=2
}

# text_lines TEXT COLS: rows TEXT takes when wrapped at COLS display columns.
# (fold counts bytes, so accented and CJK text would look twice as long.)
text_lines() {
  local line w n=0 cols="$2"
  while IFS= read -r line; do
    w="$(width "$line")"
    if [ "$w" -eq 0 ]; then n=$((n + 1)); else n=$((n + (w + cols - 1) / cols)); fi
  done <<<"$1"
  echo "$n"
}

# tweak_label ID: the short title on small screens, the full one otherwise
tweak_label() {
  if [ "$COMPACT" = 1 ]; then t "short.$1"; else tweak_title "$1"; fi
}

# fit TEXT MAX: TEXT cut to MAX display columns, marked with ~ when cut
fit() {
  local s="$1" max="$2"
  if [ "$(width "$s")" -le "$max" ]; then printf '%s' "$s"; return; fi
  s="${s:0:$max}"
  while [ -n "$s" ] && [ "$(width "$s")" -gt $((max - 1)) ]; do s="${s:0:${#s}-1}"; done
  printf '%s~' "$s"
}

# fit_items STEP ITEMS...: whiptail list items with their text cut to the
# room left in the box (whiptail does not cut, it draws past the border).
# STEP is 2 for a menu (tag text), 3 for a checklist (tag text state).
fit_items() {
  local step=$1; shift
  local a=("$@") i tagw=0 room
  for ((i = 0; i < ${#a[@]}; i += step)); do
    [ "${#a[i]}" -gt "$tagw" ] && tagw=${#a[i]}
  done
  room=$((W - 9 - tagw))
  [ "$step" = 3 ] && room=$((room - 4))
  for ((i = 1; i < ${#a[@]}; i += step)); do a[i]="$(fit "${a[i]}" "$room")"; done
  FITTED=("${a[@]}")
}
# --scrolltext draws its text over the right border, so only use it when the
# text is too long to fit. Word wrapping can add a line or two that this
# count misses, so leave one row spare.
scroll_flag() {
  local n
  n="$(text_lines "$1" $((W - 5)))"
  if [ "$n" -gt $((H - 7)) ]; then echo --scrolltext; fi
}
wt() { whiptail --title "$TITLE" "$@"; }
ui_msg() { dims; wt --ok-button "$(t btn.ok)" $(scroll_flag "$1") --msgbox "$1" "$H" "$W"; }
ui_yesno() { dims; wt --yes-button "$(t btn.yes)" --no-button "$(t btn.no)" $(scroll_flag "$1") --yesno "$1" "$H" "$W"; }
ui_input() { dims; wt --ok-button "$(t btn.ok)" --cancel-button "$(t btn.cancel)" --inputbox "$1" "$H" "$W" "${2:-}" 3>&1 1>&2 2>&3; }
ui_menu() {  # TEXT ITEMS...   (MENU_CANCEL overrides the cancel button label)
  local text="$1"; shift
  dims "$text"
  fit_items 2 "$@"
  wt --ok-button "$(t btn.ok)" --cancel-button "${MENU_CANCEL:-$(t btn.back)}" \
    --menu "$text" "$H" "$W" "$MH" "${FITTED[@]}" 3>&1 1>&2 2>&3
}

# Run a command outside the dialog so downloads can show progress.
ui_run() {
  clear
  "$@"
  local rc=$?
  say ""
  read -r -p "$(t ui.press_enter)" _ || true
  return $rc
}

ui_language() {
  local c code args=()
  for code in $LANGS; do args+=("$code" "$(lang_name "$code")"); done
  c="$(ui_menu "$(t lang.pick)" "${args[@]}")" || return 0
  UI_LANG="$c"
  echo "$c" > "$STATE_DIR/lang"
  load_lang
}

ui_status() { dims; ui_msg "$(status_text)"; }

ui_quick() {
  local list="$RECOMMENDED" out
  ui_yesno "$(t quick.confirm)" || return 0
  if [ "$(desktop_state)" = off ]; then
    if ui_yesno "$(t quick.optional)

$(tweak_title desktop)

$(tweak_desc desktop)

$(t quick.desktop_q)"; then
      list="$list desktop"
    fi
  fi
  do_backup >/dev/null
  out="$(for id in $list; do apply_tweak "$id"; done; reboot_note)"
  ui_msg "$(t ui.done)

$out"
}

ui_choose() {
  local id st args=() sel changes="" out
  dims "$(t choose.help)"
  for id in $TWEAKS; do
    st="$("${id}_state")"
    [ "$st" = na ] && continue
    args+=("$id" "$(tweak_label "$id")" "$([ "$st" = on ] && echo ON || echo OFF)")
  done
  fit_items 3 "${args[@]}"
  sel="$(wt --ok-button "$(t btn.ok)" --cancel-button "$(t btn.back)" --separate-output --checklist \
    "$(t choose.help)" "$H" "$W" "$MH" "${FITTED[@]}" 3>&1 1>&2 2>&3)" || return 0
  for id in $TWEAKS; do
    st="$("${id}_state")"
    [ "$st" = na ] && continue
    if printf '%s\n' "$sel" | grep -qx "$id"; then
      [ "$st" != on ] && changes="$changes +$id"
    else
      [ "$st" = on ] && changes="$changes -$id"
    fi
  done
  if [ -z "$changes" ]; then ui_msg "$(t choose.nothing)"; return 0; fi
  out=""
  for id in $changes; do
    case "$id" in
      +*) out="$out
 $(t choose.on):  $(tweak_label "${id#+}")" ;;
      -*) out="$out
 $(t choose.undo):  $(tweak_label "${id#-}")" ;;
    esac
  done
  ui_yesno "$(t choose.will)
$out

$(t ui.continue)" || return 0
  do_backup >/dev/null
  out="$(for id in $changes; do
           case "$id" in +*) apply_tweak "${id#+}" ;; -*) undo_tweak "${id#-}" ;; esac
         done; reboot_note)"
  ui_msg "$(t ui.done)

$out"
}

ui_explain() {
  local id args=() c
  dims
  for id in $TWEAKS; do args+=("$id" "$(tweak_label "$id")"); done
  while true; do
    c="$(ui_menu "$(t explain.pick)" "${args[@]}")" || return 0
    ui_msg "$(tweak_title "$c")

$(tweak_desc "$c")"
  done
}

ui_undo_all() {
  local out id
  ui_yesno "$(t undoall.confirm)" || return 0
  do_backup >/dev/null
  out="$(for id in $TWEAKS; do undo_tweak "$id"; done; reboot_note)"
  ui_msg "$(t ui.done)

${out:-$(t undoall.nothing)}"
}

ui_claude() {
  local c src cv
  while true; do
    cv="$(claude_version)"
    c="$(ui_menu "$(t cm.title "${cv:-$(t st.not_installed)}")" \
      1 "$(t cm.1)" 2 "$(t cm.2)" 3 "$(t cm.3)" 4 "$(t cm.4)" 5 "$(t cm.5)" 6 "$(t cm.6)")" || return 0
    case "$c" in
      1) ui_run install_claude ;;
      2) src="$(ui_input "$(t cm.src_prompt)")" || continue
         [ -n "$src" ] && ui_run install_claude "$src" ;;
      3) ui_run install_node ;;
      4) ui_run measure_claude ;;
      5) ui_yesno "$(t cm.remove_q)" && ui_run remove_claude ;;
      6) ui_msg "$(t cm.signin)" ;;
    esac
  done
}

# ui_app zt|zb|vn: install, update or remove ZeroTerm, ZeroBrowser or vnimed
ui_app() {
  local p="$1" c src v
  while true; do
    v="$(deb_version "$(app_pkg "$p")")"
    c="$(ui_menu "$(t "$p.title" "${v:-$(t st.not_installed)}")" \
      1 "$(t "$p.1")" 2 "$(t zt.2)" 3 "$(t "$p.3")" 4 "$(t "$p.4")")" || return 0
    case "$c" in
      1) ui_run install_app "$p" ;;
      2) src="$(ui_input "$(t "$p.src_prompt")")" || continue
         [ -n "$src" ] && ui_run install_app "$p" "$src" ;;
      3) ui_yesno "$(t "$p.remove_q")" && ui_run remove_app "$p" ;;
      4) ui_msg "$(t "$p.about")" ;;
    esac
  done
}

ui_launcher() {
  local c st
  while true; do
    if ls_installed; then st="$(t ls.state_custom)"; else st="$(t ls.state_stock)"; fi
    c="$(ui_menu "$(t ls.title "$st")" 1 "$(t ls.1)" 2 "$(t ls.2)" 3 "$(t ls.3)")" || return 0
    case "$c" in
      1) ui_yesno "$(t ls.build_q)" && ui_run install_launcher ;;
      2) ui_yesno "$(t ls.rollback_q)" && ui_run remove_launcher ;;
      3) ui_msg "$(t ls.about)" ;;
    esac
  done
}

ui_backup() { ui_msg "$(t backup.saved "$(do_backup)")"; }

ui_reboot() {
  ui_yesno "$(t reboot.confirm)" || return 0
  log "reboot from menu"
  clear
  systemctl reboot
  exit 0
}

ui_main() {
  local c text lang_item
  have whiptail || { say "$(t ui.no_whiptail)"; exit 1; }
  if ! is_supported_device && [ ! -f "$STATE_DIR/device-ack" ]; then
    ui_yesno "$(t ui.device_warn "$(device_model)")" || exit 0
    : > "$STATE_DIR/device-ack"
  fi
  while true; do
    text="$(t main.memory "$(mem_field MemAvailable)" "$(mem_field MemTotal)")"
    reboot_pending && text="$text
$(t main.reboot_needed)"
    # keep the word "Language" visible so anyone can switch back
    lang_item="$(t menu.language)"
    [ "$UI_LANG" = en ] || lang_item="$lang_item (Language)"
    c="$(MENU_CANCEL="$(t btn.exit)" ui_menu "$text" \
      1 "$(t main.1)" 2 "$(t main.2)" 3 "$(t main.3)" 4 "$(t main.4)" 5 "$(t main.5)" \
      6 "$(t main.zt)" 7 "$(t main.zb)" 8 "$(t main.ls)" 9 "$(t main.vn)" 10 "$(t main.6)" \
      11 "$(t main.7)" 12 "$(t main.8)" 13 "$lang_item")" || break
    case "$c" in
      1)  ui_status ;;
      2)  ui_quick ;;
      3)  ui_choose ;;
      4)  ui_explain ;;
      5)  ui_claude ;;
      6)  ui_app zt ;;
      7)  ui_app zb ;;
      8)  ui_launcher ;;
      9)  ui_app vn ;;
      10) ui_undo_all ;;
      11) ui_backup ;;
      12) ui_reboot ;;
      13) ui_language ;;
    esac
  done
  clear
  reboot_pending && say "$(t ui.remember_reboot)"
  return 0
}

# -------------------------------------------------------------------- CLI ---

usage() {
  cat <<EOF
cardputer-optimize $VERSION

  sudo $0                       interactive menu
  sudo $0 status                show memory, Claude Code and what is on
  sudo $0 list                  list the optimizations and their ids
  sudo $0 apply recommended     turn on the recommended set ($RECOMMENDED)
  sudo $0 apply all             everything, including 'wifi', 'reconnect' and 'desktop'
  sudo $0 apply ID [ID...]      turn on specific ones
  sudo $0 undo all              put the original settings back
  sudo $0 undo ID [ID...]       undo specific ones
  sudo $0 backup                save a copy of the current settings
  sudo $0 install-node          install Node.js 22 into $NODE_DIR
  sudo $0 install-claude [SRC]  install Claude Code (SRC = .tar.gz path or URL;
                                default: the optimized build published with this toolkit)
  sudo $0 remove-claude
  sudo $0 measure-claude        report Claude Code memory use
  sudo $0 install-zeroterm [SRC]
                                install or update the ZeroTerm terminal (SRC = .deb path or URL;
                                default: the latest release of github.com/$ZT_REPO)
  sudo $0 remove-zeroterm
  sudo $0 install-zerobrowser [SRC]
                                install or update the ZeroBrowser web browser (SRC = .deb path or URL;
                                default: the latest release of github.com/$ZB_REPO)
  sudo $0 remove-zerobrowser
  sudo $0 install-launcher
                                build the launcher with the Alt+Tab app switcher on this device and
                                install it (source: $LS_REPO, branch $LS_BRANCH)
  sudo $0 remove-launcher       put the original launcher back
  sudo $0 install-vnimed [SRC]  install or update vnimed, Vietnamese typing for the whole device
                                (Alt+Z on/off, Alt+K Telex/VNI; SRC = .deb path or URL;
                                default: the latest release of github.com/$VN_REPO)
  sudo $0 remove-vnimed

Ids: $TWEAKS
Language: CARDPUTER_LANG=en|vi|zh|ko|ja (default en; the menu remembers its own choice)
EOF
}

expand_ids() {
  local a out=""
  for a in "$@"; do
    case "$a" in
      recommended) out="$out $RECOMMENDED" ;;
      all)         out="$out $TWEAKS" ;;
      *) if is_tweak "$a"; then out="$out $a"; else say "unknown id: $a (ids: $TWEAKS)" >&2; return 1; fi ;;
    esac
  done
  echo "$out"
}

main() {
  local cmd="${1:-menu}" ids id rc=0
  case "$cmd" in -h|--help|help) usage; exit 0 ;; --version) echo "$VERSION"; exit 0 ;; esac
  if [ "$(id -u)" != 0 ]; then
    exec sudo CARDPUTER_LANG="${CARDPUTER_LANG:-}" "$0" "$@"
  fi
  init_env
  [ $# -gt 0 ] && shift
  case "$cmd" in
    menu)   ui_main ;;
    status) status_text ;;
    list)   for id in $TWEAKS; do printf '%-9s %-4s %s\n' "$id" "$("${id}_state")" "$(tweak_title "$id")"; done ;;
    apply)
      [ $# -gt 0 ] || { usage; exit 2; }
      ids="$(expand_ids "$@")" || exit 2
      do_backup >/dev/null
      for id in $ids; do apply_tweak "$id" || rc=1; done
      reboot_note ;;
    undo)
      [ $# -gt 0 ] || { usage; exit 2; }
      ids="$(expand_ids "$@")" || exit 2
      do_backup >/dev/null
      for id in $ids; do undo_tweak "$id" || rc=1; done
      reboot_note ;;
    backup)         do_backup ;;
    install-node)   install_node || rc=1 ;;
    install-claude) install_claude "${1:-}" || rc=1 ;;
    remove-claude)  remove_claude || rc=1 ;;
    measure-claude) measure_claude || rc=1 ;;
    install-zeroterm)    install_app zt "${1:-}" || rc=1 ;;
    remove-zeroterm)     remove_app zt || rc=1 ;;
    install-zerobrowser) install_app zb "${1:-}" || rc=1 ;;
    remove-zerobrowser)  remove_app zb || rc=1 ;;
    install-launcher)    install_launcher || rc=1 ;;
    remove-launcher)     remove_launcher || rc=1 ;;
    install-vnimed)      install_app vn "${1:-}" || rc=1 ;;
    remove-vnimed)       remove_app vn || rc=1 ;;
    *) usage; exit 2 ;;
  esac
  exit $rc
}

main "$@"
