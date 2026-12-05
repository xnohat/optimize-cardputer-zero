# Optimize Cardputer Zero

A menu-driven toolkit that frees memory and background CPU on the **M5 CardputerZero** (Raspberry Pi Compute Module 0, 512 MB RAM), and installs a low-memory build of **Claude Code**, the **ZeroTerm** terminal, the **ZeroBrowser** web browser and **vnimed**, Vietnamese typing for the whole device.

Tiếng Việt: [README.vi.md](README.vi.md)

```
┌──────────────────── Cardputer Optimize ────────────────────┐
│ Memory: 282 / 446 MB free                                  │
│                                                            │
│   1  Show device status                                    │
│   2  Quick optimize (recommended)                          │
│   3  Choose optimizations one by one                       │
│   4  What does each optimization do?                       │
│   5  Claude Code                                           │
│   6  ZeroTerm terminal                                     │
│   7  ZeroBrowser web browser                               │
│   8  Launcher with Alt+Tab app switcher                    │
│   9  Vietnamese typing (vnimed)                            │
│  10  Undo all optimizations                                │
│  11  Back up current settings                              │
│  12  Restart the device                                    │
│  13  Language                                              │
└────────────────────────────────────────────────────────────┘
```

## Quick start

Connect to the device over SSH (or open its terminal) and run:

```bash
git clone https://github.com/xnohat/optimize-cardputer-zero
cd optimize-cardputer-zero
sudo ./cardputer-optimize.sh
```

Then:

1. Pick **Quick optimize (recommended)** and answer the questions.
2. Pick **Claude Code** and then **Install or update Claude Code** if you want it.
3. Pick **ZeroTerm terminal** and then **Install or update ZeroTerm** if you want it.
4. Pick **ZeroBrowser web browser** and then **Install or update ZeroBrowser** if you want it.
5. Pick **Restart the device**.

Use the arrow keys to move, Enter to choose, Space to tick boxes, Esc to go back.

The menu starts in English. Item **11 Language** switches it to Tiếng Việt, 简体中文, 한국어 or 日本語, and the choice is remembered. Chinese, Korean and Japanese need an SSH client or terminal with a CJK font; the device's own text console cannot show them.

Every change can be undone from the same menu with **Undo all optimizations**.

## Why does a 512 MB device show only about 350 MB?

The memory is all there, but it is split before Linux starts:

| Part | Size |
|---|---|
| Physical RAM | 512 MB |
| Reserved for the graphics chip (`gpu_mem=128`) | −128 MB |
| Kept by the kernel | about −32 MB |
| What `free -m` shows | 352 MB |

The screen driver on this device barely uses the graphics reservation, so most of it can be handed back.

## What the optimizations do

| Id | What it does | You gain | Trade-off | Reboot |
|---|---|---|---|---|
| `gpu` | Lowers the graphics reservation from 128 MB to 32 MB | +94 MB RAM | None seen; screen, launcher and camera kept working | yes |
| `swap` | Replaces the stock zram swap with zswap: compressed memory that moves the longest-idle data to a 1 GB swap file on the SD card | Big programs slow down instead of crashing; data in use stays in fast compressed memory | More SD card writes while memory is tight; needs 3 GB free | yes |
| `wifi` (optional) | Turns off Wi-Fi power saving | No memory or CPU saved. Over SSH, removes the occasional key press delayed by about 100 ms | More battery use | no |
| `reconnect` (optional) | Retries a dropped Wi-Fi association forever, and a 1-minute watchdog reconnects `wlan0` when the gateway stops answering | The device comes back on its own after a failed association instead of staying offline | One ping per minute; a reconnect takes a few seconds | no |
| `services` | Stops `rpcbind`, `nfs-blkmap`, `packagekit` | About 40 MB at boot | No NFS, no desktop software store (`apt` still works) | no |
| `usb` | Lets the idle USB network adapter sleep | USB interrupts drop from about 8000/s to 0 | If a network cable is not detected after plugging in, undo this | no |
| `audio` | Larger audio buffer (5 ms → 43 ms) | Launcher + sound system CPU from about 14% to 4% of one core | Sounds play about 40 ms later | yes |
| `desktop` | Turns off the Raspberry Pi desktop | +150 MB RAM | No desktop on HDMI; launcher, SSH and terminal keep working | no |

**Quick optimize** turns on everything except `wifi`, `reconnect` and `desktop`. It asks about `desktop` separately; `wifi` and `reconnect` are only available from **Choose optimizations one by one**.

Without the desktop there is no active login session, and the stock polkit rules only let an active session save new Wi-Fi networks (the launcher would show "Wi-Fi service unavailable"). So `desktop` also installs `/etc/polkit-1/rules.d/90-cardputer-optimize-wifi.rules`, which lets members of the `netdev` group scan, add and join Wi-Fi networks without one. Undo removes it.

Why zswap instead of zram: zram is compressed memory only. Once it is full, every newly swapped page goes straight to the SD card, so the device stalls on data it is still using, and the stock setup only moves idle zram data to the card on a timer. zswap keeps recent pages compressed in RAM (zstd, about 3:1 measured) and writes the longest-idle ones to the swap file, so what goes to the card is what is least likely to be needed again. On one device after 14 minutes with Claude Code open: 24 MB written to the card, 32 KB ever read back. Running zswap on top of zram is no better: each page would be compressed twice and both layers still sit in RAM.

`swap` never touches early boot. It tells `rpi-swap` to set up no swap (`Mechanism=none`), and `cardputer-zswap.timer` turns on zswap and `/var/lib/cardputer-optimize/swapfile` 10 seconds after boot, once early boot is over. If that fails the device still boots, only without swap. To skip it, create an empty file named `no-zswap` on the SD card boot partition (readable from any computer). Undo brings back the stock zram swap after a reboot.

Why `wifi` is optional: measured on one device, Wi-Fi power saving left the usual SSH delay unchanged (about 10 ms) and only caused occasional spikes up to 120 ms. Turning it off cut the worst case to 31 ms, but saves no memory or CPU and uses more battery.

Why `reconnect` exists: on one CardputerZero the Wi-Fi link did not always come back after a drop. The previous boot's log showed `wlan0: Failed to initiate AP scan`, `Association request to the driver failed`, and then `CTRL-EVENT-SSID-TEMP-DISABLED ... reason=CONN_FAILED`; NetworkManager's default retry limit then left the device offline until it was reconnected by hand. With power saving off, `connection.autoconnect-retries 0` on the saved profile and this watchdog, a link that had been losing about 75% of its pings stayed at 0% loss and recovered from a forced reassociation on its own.

Measured on one CardputerZero, with Claude Code open:

| | Before | After |
|---|---|---|
| RAM usable by Linux | 352 MB | 446 MB |
| RAM still free while Claude Code is open | about 79 MB | about 195 MB |

Your numbers will differ with what else is running.

## Claude Code

The **Claude Code** menu installs Node.js 22 and a Claude Code build tuned for small memory:

| | Stock build | This build |
|---|---|---|
| Memory at the start screen | 233 MB | about 145 MB |
| Time for `claude --version` | 5.6 s | about 1.5 s |

It also fixes the `JavaScript heap out of memory` crash in long sessions by raising Node's memory cap from about 256 MB to 640 MB (the excess goes to swap).

To sign in after installing:

1. Type `claude`. The first start takes 10 to 20 seconds.
2. Type `/login` and press Enter.
3. Open the link it shows in a browser on your phone or computer, sign in, and paste the code back.

Tips for a small device: use `/compact` or `/clear` when a conversation gets long, and avoid opening very large files.

Claude Code is a product of Anthropic. The build offered here is an unofficial community build; your use of it is subject to Anthropic's terms. Only the 64-bit ARM build is published.

## ZeroTerm

[ZeroTerm](https://github.com/xnohat/zeroterm) is a tiny terminal made for the CardputerZero screen and keyboard: about 2 MB of memory, 7 text sizes, copy and paste, and a QR code that lets your phone send text to the device.

The menu item **ZeroTerm terminal** installs the latest release from GitHub (the download is checked against the SHA256 that GitHub reports), updates it, or removes it. After installing, open **ZeroTerm** from the launcher; **Fn+H** shows its help.

The launcher only reads its app list when it starts, so the toolkit restarts it after installing or removing. If ZeroTerm is open at that moment, the toolkit leaves the launcher alone, because restarting it would close ZeroTerm. Close ZeroTerm and run `systemctl --user restart APPLaunch`, or restart the device, to see the icon change.

## ZeroBrowser

[ZeroBrowser](https://github.com/xnohat/zerobrowser) is a keyboard web browser made for the CardputerZero. Pages are drawn by the Chromium engine, so modern sites work; you move a pointer with the keys or click links by typing short letter labels, and YouTube plays full screen with sound. Its clipboard is shared with ZeroTerm.

The menu item **ZeroBrowser web browser** installs, updates or removes it the same way as ZeroTerm. The package pulls in `chromium-headless-shell` and `ffmpeg`, so the first install is a large download. After installing, open **ZeroBrowser** from the launcher; **?** shows every key and **M** opens its menu.

Memory is tight on this device: close Claude Code and other large programs before browsing. Removing ZeroBrowser keeps your bookmarks, history and logins in your home folder.

## Alt+Tab launcher

The menu item **Launcher with Alt+Tab app switcher** replaces the stock launcher with a build of [cardputerzero-launcher](https://github.com/xnohat/cardputerzero-launcher) that switches between apps without closing them. **Alt+Tab** (press, then let go) shows the running apps from anywhere, including inside ZeroTerm; Tab or the arrows choose, **Enter** switches, **Del** closes the chosen app and **Esc** hides the list. An app you switch away from is paused and continues exactly where it was.

The launcher is built on the device itself by the repository's `scripts/device_launcher.sh`; no extra packages are installed. The first build downloads about 440 MB and can take an hour or more, so keep the device charged. Installing restarts the launcher, which closes ZeroTerm and the menu. **Put the original launcher back** restores the original program and resource files from the backup made at the first install.

## Vietnamese typing (vnimed)

The menu item **Vietnamese typing (vnimed)** installs, updates or removes [vnimed](https://github.com/xnohat/vnime), which lets you type Vietnamese (Telex or VNI) everywhere on the device.

- **Alt+Z** turns Vietnamese on or off. While it is on, a red **VN** (or **VNI**) tag shows in the top-right corner of the screen; nothing shows when it is off.
- **Alt+K** switches between Telex and VNI.
- **Ctrl+Alt+Backspace** stops vnimed at once and gives the keyboard back as before.

The letters show in ZeroTerm 0.1.9+ (including Claude Code running in it), ZeroBrowser 0.1.8+ and the Alt+Tab launcher, so install or update those too. Other M5 apps do not understand them: turn Vietnamese off before using them. While it is off, vnimed does not touch the keyboard. Full guide with Telex and VNI tables: [vnime README](https://github.com/xnohat/vnime#readme).

## Command line

Everything in the menu is also available as a command, for scripts:

```bash
sudo ./cardputer-optimize.sh status
sudo ./cardputer-optimize.sh list
sudo ./cardputer-optimize.sh apply recommended     # everything except wifi and desktop
sudo ./cardputer-optimize.sh apply all
sudo ./cardputer-optimize.sh apply gpu audio
sudo ./cardputer-optimize.sh undo usb
sudo ./cardputer-optimize.sh undo all
sudo ./cardputer-optimize.sh backup
sudo ./cardputer-optimize.sh install-claude        # or: install-claude /path/or/url.tar.gz
sudo ./cardputer-optimize.sh measure-claude
sudo ./cardputer-optimize.sh install-zeroterm      # or: install-zeroterm /path/or/url.deb
sudo ./cardputer-optimize.sh remove-zeroterm
sudo ./cardputer-optimize.sh install-zerobrowser   # or: install-zerobrowser /path/or/url.deb
sudo ./cardputer-optimize.sh remove-zerobrowser
sudo ./cardputer-optimize.sh install-launcher      # build and install the Alt+Tab launcher
sudo ./cardputer-optimize.sh remove-launcher       # put the original launcher back
sudo ./cardputer-optimize.sh install-vnimed        # Vietnamese typing (or: install-vnimed /path/or/link.deb)
sudo ./cardputer-optimize.sh remove-vnimed
```

Set `CARDPUTER_LANG` to `en`, `vi`, `zh`, `ko` or `ja` to choose the language for one run, for example `sudo CARDPUTER_LANG=ja ./cardputer-optimize.sh status`.

## Translations

English text is built into `cardputer-optimize.sh`. Each other language is one file in [lang/](lang/), for example `lang/ja.sh`, holding lines like:

```bash
TR[main.1]='端末の状態を見る'
```

Any line missing from a translation falls back to English. To add a language, copy `lang/vi.sh` to `lang/<code>.sh`, translate the text between the quotes, and add the code to `LANGS` near the top of the script. Keep `%s` and `\n` as they are.

The Chinese, Korean and Japanese texts were written without a native-speaker review; corrections are welcome.

## Safety and undo

- The toolkit remembers the original value of everything it changes in `/var/lib/cardputer-optimize`, and saves a copy of the settings files before each change in `/var/lib/cardputer-optimize/backups`.
- Files it creates are named `90-cardputer-optimize*`, so they are easy to find and remove by hand.
- A log is kept in `/var/log/cardputer-optimize.log`.
- If the device does not start after a change, put the SD card in a computer and edit `config.txt` on the boot partition: change `gpu_mem=32` back to `gpu_mem=128`. That is the only setting here that is read before Linux starts.

## Tested on

- M5 CardputerZero, Raspberry Pi Compute Module 0 Rev 1.0, Debian 13 (trixie) arm64, kernel 6.18.

On any other device the toolkit warns first. Settings that do not exist on a system are shown as `n/a` and skipped.

## Troubleshooting

| Problem | What to do |
|---|---|
| The menu looks broken or has odd characters | Use a terminal with UTF-8 and a font that has the language's characters, or switch the menu back to English with item 11 |
| `whiptail: command not found` | `sudo apt install whiptail` |
| Network cable not detected after plugging in | `sudo ./cardputer-optimize.sh undo usb` |
| Sound feels late | `sudo ./cardputer-optimize.sh undo audio`, then restart |
| I want the desktop back | `sudo ./cardputer-optimize.sh undo desktop`, then restart |
| Claude Code says `Not logged in` | Start `claude`, then type `/login` |
| ZeroTerm icon missing after installing | ZeroTerm was open, so the launcher was not restarted. Close ZeroTerm, then `systemctl --user restart APPLaunch` |
| An app gets no keys after installing vnimed | Vietnamese is on (red VN tag top-right) and the app does not support it. Press **Alt+Z** to turn it off |
| ZeroBrowser icon missing after installing | ZeroTerm or ZeroBrowser was open, so the launcher was not restarted. Close it, then `systemctl --user restart APPLaunch` |
| `apt install` ends with `Unit packagekit.service is masked` | Harmless: the `services` optimization turned off PackageKit, which apt tries to notify. The install itself succeeded. To silence it: `sudo ./cardputer-optimize.sh undo services` |

## License

The toolkit (the script, translations and documentation in this repository) is released under the [MIT License](LICENSE).

The MIT License does not cover the Claude Code build attached to the releases. Claude Code is a product of Anthropic and its own license applies (see `LICENSE.md` inside the archive).
