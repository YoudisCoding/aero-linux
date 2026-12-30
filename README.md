# AERO-OS HD (`aero-linux`)

**Frutiger Aero 2000s Native Desktop Environment, Security Suite & Linux Distribution Built in the [AERO Programming Language](https://github.com/YoudisCoding/AERO)**

AERO-OS HD combines the **Linux 6.12 LTS kernel** (for full hardware support, real **Mozilla Firefox**, HTTPS, audio, networking, and open-source software) with a **100% native `x86_64` ELF desktop environment written in AERO (`.ar`)** and compiled through the **AERO + LLVM backend** — with **zero Python in the desktop session**.

![AERO-OS HD Desktop & Glass UI](screenshots/glass-desktop-taskbar.png)

---

## Highlights & Features

- **100% Native `.ar` → LLVM → `x86_64` Linux ELF Desktop Shell:**
  - **`aero-panel.ar`** — Frutiger Aero 2000s split-glass taskbar, active open-windows strip (native X11 EWMH `_NET_CLIENT_LIST`), Linux-Mint-style searchable Start Menu triggered by the **Windows (`Super`) key**, bottom-right **`⏻ Güç ▸`** side flyout menu, 1-click HD wallpaper switcher, live LAN IP, TR/US keymap toggle, RAM monitor & clock.
  - **`aero-av.ar`** — **AERO Antivirüs & Security Center** built directly on AERO's `use antivirus` standard library (FIPS 180-4 SHA-256 IOC matching, YARA-style threat signatures, Shannon entropy packed-binary heuristic, XOR-locked non-executable Quarantine Vault, harmless EICAR test runner, and live OS security & binary integrity audit).
  - **`aero-login.ar`** — Hardened Windows 7 Frutiger Glass password login & lock screen (`Alt+F4` close-blocked, 5-attempt brute-force 15s lockout, 128-bit `/dev/urandom` salt + 50,000-round stretched SHA-256 + constant-time verification).
  - **`aero-wizard.ar`** — 5-step animated Frutiger Aero Setup Wizard (OOBE): region/TR-Q keyboard, account & password setup, open-source software profile selection (**LibreOffice**, **Geany IDE**, **Git/GCC/GDB/CMake/Make**, **GIMP**, **Mousepad**, **Galculator**, **htop**), live 10-wallpaper preview, and animated setup progress.
  - **`aero-bios.ar`** — Classic blue-and-silver full-screen **AERO BIOS / UEFI Setup Utility** (`Main` live CPU/RAM/Disk/IP telemetry, `Advanced` animations toggle, `Boot` Syslinux timeout & wizard trigger, `Security` password management, `Exit` / `F10`).
  - **`aero-studio.ar`** — Native AERO Studio IDE with live code editor, compiler output console, and 1-click inspection of the OS's own `.ar` source code (`/usr/src/aero-os/`).
  - **`aero-bsod.ar`** — Clean ACPI Restart / Shutdown glass overlay and stop-code screen.
- **Authentic 2000s Frutiger Aero Glass Theme & Animations:**
  - Custom **`FrutigerAeroGlass`** Openbox window theme (glossy aqua gradient titlebars, glowing ruby-red close button) + system-wide GTK3/GTK2 Frutiger glass theme + **Picom v11** window open/close fade animations, rounded corners (`10px`), and translucent glass frames.
  - Custom 3D transparent Frutiger Aero icon pack (`folder.png`, `terminal.png`, `music.png`, `studio.png`, `shield.png`) + 10 Full-HD Frutiger Aero wallpapers + 640×480 graphical VESA Boot Menu (`vesamenu.c32`).
- **Defense-in-Depth OS Hardening (v3.0):**
  - Default-deny inbound **`nftables`** firewall persisted on boot.
  - Kernel sysctl hardening (`randomize_va_space=2`, `kptr_restrict=2`, `dmesg_restrict=1`, `yama.ptrace_scope=1`, `tcp_syncookies=1`, `rp_filter=1`, symlink/hardlink protections).
  - Locked `root` account (`passwd -l root`), unused virtual consoles removed, X11 `DontVTSwitch` & `DontZap` blocking `Ctrl+Alt+F2` / `Ctrl+Alt+Backspace` lock-screen bypasses.
  - Least-privilege `/etc/doas.d/doas.conf` with allowlisted `/usr/local/sbin/aero-sys-helper`.
  - Cryptographic SHA-256 system binary integrity manifest (`/etc/aero-os/integrity.sha256`).

---

## Screenshots

| Frutiger Glass Start Menu & Power Button | AERO Antivirüs (`use antivirus`) |
|---|---|
| ![Start Menu](screenshots/start-menu.png) | ![AERO Antivirus](screenshots/aero-antivirus.png) |

| Password Login Screen (`aero-login.ar`) | AERO BIOS Setup Utility (`aero-bios.ar`) |
|---|---|
| ![Login Screen](screenshots/login-screen.png) | ![AERO BIOS](screenshots/aero-bios.png) |

---

## Repository Structure

```text
aero-linux/
├── src/                    # 100% Native AERO (.ar) OS apps + thin Linux/GTK3/X11/AV runtime
│   ├── aero-panel.ar       # Taskbar, EWMH open windows, Start Menu & Power Flyout
│   ├── aero-av.ar          # AERO Antivirüs & Security Center (`use antivirus`)
│   ├── aero-login.ar       # Hardened password login & lock screen
│   ├── aero-wizard.ar      # 5-step animated Frutiger Aero Setup Wizard (OOBE)
│   ├── aero-bios.ar        # AERO BIOS / UEFI Setup Utility
│   ├── aero-studio.ar      # AERO Studio IDE
│   ├── aero-bsod.ar        # ACPI Reboot/Shutdown glass overlay & stop codes
│   └── aero_linux_rt.c     # Thin GTK3, X11 EWMH, KDF auth & antivirus FFI bindings
├── *.arc                   # AERO Build System configs (`x86_64-unknown-linux-musl`)
├── prebuilt/               # LLVM-compiled x86_64 Linux ELF relocatable `.o` objects
├── scripts/
│   ├── setup-aero-os.sh    # Base Alpine Linux 3.21 unattended OS installer
│   ├── deploy-v2.sh        # Frutiger 2000s Glass Theme, Picom, LibreOffice/Dev tools, Boot Menu
│   ├── deploy-v3-security.sh # Hardening (nftables, sysctl, doas, X11 lock, integrity, AERO AV)
│   └── aero                # On-device AERO CLI wrapper
├── assets/
│   ├── icons/              # 3D Frutiger Aero transparent PNG & SVG icons
│   ├── wallpapers/         # 10 Full-HD Frutiger Aero wallpapers
│   ├── mascot.png          # Setup Wizard & Login mascot
│   └── aero-boot.png       # 640x480 graphical Syslinux VESA boot splash
└── screenshots/            # Live verified screenshots from AERO-OS HD
```

---

## Building from `.ar` Source

### 1. Cross-Compile `.ar` Apps to Linux `x86_64` ELF Objects (requires [AERO Compiler](https://github.com/YoudisCoding/AERO) v0.5+)

```powershell
aero panel.arc
aero av.arc
aero login.arc
aero wizard.arc
aero bios.arc
aero studio.arc
aero bsod.arc
```

### 2. Link & Deploy on Alpine Linux 3.21 (`x86_64`)

```sh
apk add --no-cache gcc musl-dev gtk+3.0-dev libx11-dev pkgconf nftables
CFLAGS=$(pkg-config --cflags gtk+-3.0)
LIBS="$(pkg-config --libs gtk+-3.0) -lX11 -lm"

gcc -O2 -fPIC -c src/aero_linux_rt.c $CFLAGS -o aero_linux_rt.o
for app in aero-av aero-panel aero-login aero-wizard aero-bios aero-studio aero-bsod; do
    gcc -O2 prebuilt/${app}.o aero_linux_rt.o $LIBS -o /usr/bin/${app}
done
```

For full automated setup (theme, Picom animations, Boot Menu, LibreOffice/dev tools, firewall & OS hardening), run `scripts/setup-aero-os.sh`, `scripts/deploy-v2.sh`, and `scripts/deploy-v3-security.sh` inside your Alpine Linux VM.

---

## License

MIT License — see [LICENSE](LICENSE).
