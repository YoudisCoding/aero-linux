#!/bin/sh
set -e

echo "============================================================"
echo "  AERO-OS HD v2.0 — Tam Native .ar + Cam Tema + BIOS + Ofis"
echo "============================================================"

# 1. Install X11 dev headers + Open-Source Apps (LibreOffice, Geany, Git, GDB, Make, CMake, GIMP, Mousepad, Galculator, htop)
echo "[1/6] Acik kaynak uygulamalar kuruluyor (LibreOffice, Geany, Git, GDB, Make, CMake, GIMP, Mousepad, Galculator, htop)..."
apk add --no-cache \
    libx11-dev gtk+3.0-dev pkgconf file \
    libreoffice geany git gdb make cmake gimp mousepad galculator htop

# 2. Copy all 6 authentic .ar source files + LLVM x86_64 ELF .o objects + thin runtime
echo "[2/6] 6 adet .ar kaynak kodu ve LLVM x86_64 .o dosyalari kopyalaniyor..."
mkdir -p /usr/src/aero-os /usr/share/aero-os/icons
cp /mnt/assets/native/*.ar /usr/src/aero-os/
cp /mnt/assets/native/*.o /usr/src/aero-os/
cp /mnt/assets/native/aero_linux_rt.c /usr/src/aero-os/
cp /mnt/assets/icons/*.png /usr/share/aero-os/icons/ 2>/dev/null || true
cp /mnt/assets/icons/*.svg /usr/share/aero-os/icons/ 2>/dev/null || true

# 3. Link all 6 native AERO x86_64 ELF executables (GTK3 + native X11 EWMH!)
echo "[3/6] 6 native x86_64 ELF binary baglaniyor..."
CFLAGS=$(pkg-config --cflags gtk+-3.0)
LIBS="$(pkg-config --libs gtk+-3.0) -lX11"

gcc -O2 -fPIC -c /usr/src/aero-os/aero_linux_rt.c $CFLAGS -o /usr/src/aero-os/aero_linux_rt.o
gcc -O2 /usr/src/aero-os/aero-panel.o  /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-panel
gcc -O2 /usr/src/aero-os/aero-login.o  /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-login
gcc -O2 /usr/src/aero-os/aero-wizard.o /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-wizard
gcc -O2 /usr/src/aero-os/aero-bios.o   /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-bios
gcc -O2 /usr/src/aero-os/aero-studio.o /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-studio
gcc -O2 /usr/src/aero-os/aero-bsod.o   /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-bsod
chmod +x /usr/bin/aero-panel /usr/bin/aero-login /usr/bin/aero-wizard /usr/bin/aero-bios /usr/bin/aero-studio /usr/bin/aero-bsod
ln -sf /usr/bin/aero-bsod /usr/local/bin/aero-bsod

# 4. Install Authentic 2000s Frutiger Aero / Windows Vista-7 Glass Openbox Theme + GTK3 Glass CSS + Picom Animations!
echo "[4/6] Frutiger Aero 2000'ler Cam Pencere Temasi ve Animasyonlar kuruluyor..."
mkdir -p /usr/share/themes/FrutigerAeroGlass/openbox-3
cat > /usr/share/themes/FrutigerAeroGlass/openbox-3/themerc << 'THEMEEOF'
# Frutiger Aero 2000s / Windows Vista-7 Translucent Glass Openbox Theme
border.width: 2
window.client.padding.width: 0
window.client.padding.height: 0
window.handle.width: 3
padding.width: 10
padding.height: 6
menu.border.width: 1
menu.overlap.x: -2

window.active.border.color: #166cb8
window.inactive.border.color: #6c9ec8
window.active.client.color: #e8f6ff
window.inactive.client.color: #dceef8

window.active.title.bg: raised splitvertical gradient
window.active.title.bg.color: #9ee0ff
window.active.title.bg.colorTo: #3496e4
window.active.title.bg.color.splitTo: #5cc4fc
window.active.title.bg.colorTo.splitTo: #1666b8
window.active.title.separator.color: #145ca0

window.inactive.title.bg: raised splitvertical gradient
window.inactive.title.bg.color: #cde8f8
window.inactive.title.bg.colorTo: #84b4d8
window.inactive.title.bg.color.splitTo: #a8d2ec
window.inactive.title.bg.colorTo.splitTo: #689ac2
window.inactive.title.separator.color: #689ac2

window.active.label.bg: parentrelative
window.active.label.text.color: #ffffff
window.active.label.text.font: shadow=y:shadowtint=65:shadowoffset=1

window.inactive.label.bg: parentrelative
window.inactive.label.text.color: #eef8ff
window.inactive.label.text.font: shadow=y:shadowtint=35:shadowoffset=1

window.active.button.unpressed.bg: raised splitvertical gradient
window.active.button.unpressed.bg.color: #c2eeff
window.active.button.unpressed.bg.colorTo: #3ea2ec
window.active.button.unpressed.bg.color.splitTo: #7cd4ff
window.active.button.unpressed.bg.colorTo.splitTo: #1c78c8
window.active.button.unpressed.image.color: #ffffff

window.active.button.hover.bg: raised splitvertical gradient
window.active.button.hover.bg.color: #e0f8ff
window.active.button.hover.bg.colorTo: #58c0ff
window.active.button.hover.bg.color.splitTo: #9ce6ff
window.active.button.hover.bg.colorTo.splitTo: #2c96e6
window.active.button.hover.image.color: #ffffff

window.active.button.pressed.bg: sunken vertical gradient
window.active.button.pressed.bg.color: #12589c
window.active.button.pressed.bg.colorTo: #3494dc
window.active.button.pressed.image.color: #ffffff

window.active.button.close.unpressed.bg: raised splitvertical gradient
window.active.button.close.unpressed.bg.color: #ffa296
window.active.button.close.unpressed.bg.colorTo: #d43228
window.active.button.close.unpressed.bg.color.splitTo: #ff6c5c
window.active.button.close.unpressed.bg.colorTo.splitTo: #a81c16
window.active.button.close.hover.bg: raised splitvertical gradient
window.active.button.close.hover.bg.color: #ffc6be
window.active.button.close.hover.bg.colorTo: #f44438
window.active.button.close.hover.bg.color.splitTo: #ff8c7e
window.active.button.close.hover.bg.colorTo.splitTo: #c8221a

window.inactive.button.unpressed.bg: parentrelative
window.inactive.button.unpressed.image.color: #eef8ff
window.inactive.button.hover.bg: flat solid
window.inactive.button.hover.bg.color: #5caae4
window.inactive.button.hover.image.color: #ffffff

menu.title.bg: raised vertical gradient
menu.title.bg.color: #6cc8ff
menu.title.bg.colorTo: #1c78c8
menu.title.text.color: #ffffff
menu.items.bg: flat vertical gradient
menu.items.bg.color: #f4fbff
menu.items.bg.colorTo: #dceeff
menu.items.text.color: #0b2c4e
menu.items.active.bg: raised splitvertical gradient
menu.items.active.bg.color: #9ce0ff
menu.items.active.bg.colorTo: #2692e4
menu.items.active.bg.color.splitTo: #5cc4ff
menu.items.active.bg.colorTo.splitTo: #146ec4
menu.items.active.text.color: #ffffff
menu.separator.color: #9cc6e4
THEMEEOF

# Global Frutiger Aero 2000s Glass GTK3 CSS (for PCManFM, Audacious, Geany, Mousepad, Galculator, LibreOffice!)
mkdir -p /home/aero/.config/gtk-3.0
cat > /home/aero/.config/gtk-3.0/gtk.css << 'GTKCSS'
/* AERO-OS HD — Frutiger Aero 2000s / Windows Vista-7 Glass Application Theme */
window.background:not(.panel):not(.startmenu):not(.pwrflyout):not(.login-win):not(.bios-win):not(.wizard-win):not(.studio-win) {
    background-image: linear-gradient(180deg, #eff9ff 0%, #dff2ff 100%);
    color: #0b2844;
}
menubar, .menubar {
    background-image: linear-gradient(to bottom, #eef9ff 0%, #bfe4fc 48%, #98d0f8 52%, #caeaff 100%);
    border-bottom: 1px solid #68aee0;
    color: #0a2a4a;
    padding: 2px 4px;
}
toolbar, .toolbar, headerbar, .primary-toolbar {
    background-image: linear-gradient(to bottom, #f2fbff 0%, #c6e8ff 48%, #9cd4fa 52%, #ccecff 100%);
    border-bottom: 1px solid #5ca4dc;
    color: #0a2a4a;
    box-shadow: inset 0 1px 0 rgba(255,255,255,0.92);
}
window.background:not(.panel):not(.startmenu):not(.pwrflyout):not(.login-win):not(.bios-win):not(.wizard-win):not(.studio-win) button {
    background-image: linear-gradient(to bottom, #ffffff 0%, #dff3ff 48%, #bce2fc 52%, #e4f6ff 100%);
    border: 1px solid #64a8d8;
    border-radius: 6px;
    color: #0b2c4c;
    box-shadow: inset 0 1px 0 rgba(255,255,255,0.95);
}
window.background:not(.panel):not(.startmenu):not(.pwrflyout):not(.login-win):not(.bios-win):not(.wizard-win):not(.studio-win) button:hover {
    background-image: linear-gradient(to bottom, #ffffff 0%, #ccf0ff 48%, #8ed4ff 52%, #d2f2ff 100%);
    border-color: #2894e4;
    box-shadow: 0 0 6px rgba(64,184,255,0.55), inset 0 1px 0 #ffffff;
}
placessidebar, window:not(.wizard-win) .sidebar, window:not(.wizard-win) .sidebar list {
    background-image: linear-gradient(180deg, #e4f5ff 0%, #c4e6fc 100%);
    border-right: 1px solid #78b8e4;
    color: #0a2a48;
}
treeview.view:selected, row:selected, flowboxchild:selected, iconview:selected {
    background-image: linear-gradient(to bottom, #82d4ff 0%, #349ce8 50%, #1a78cc 52%, #3ca6f4 100%);
    color: #ffffff;
    border-radius: 5px;
}
notebook > header {
    background-image: linear-gradient(to bottom, #dff4ff, #b0dcf8);
    border-bottom: 1px solid #68aee0;
}
notebook > header tab {
    background-image: linear-gradient(to bottom, #eef9ff, #c4e6fc);
    border: 1px solid #78b6e0;
    border-radius: 6px 6px 0 0;
    padding: 4px 10px;
}
notebook > header tab:checked {
    background-image: linear-gradient(to bottom, #ffffff 0%, #daf2ff 50%, #b4e0fc 100%);
    border-color: #2a90dc;
    color: #083058;
    font-weight: 700;
}
scrollbar slider {
    background-image: linear-gradient(to right, #9ad8ff, #4ca8eb);
    border: 1px solid #2c88cc;
    border-radius: 8px;
    min-width: 10px;
    min-height: 10px;
}
menu, .menu {
    background-color: rgba(240, 250, 255, 0.96);
    border: 1px solid #5aa4da;
    border-radius: 6px;
}
menuitem:hover {
    background-image: linear-gradient(to bottom, #7cd2ff, #2690e2);
    color: #ffffff;
}
statusbar, .statusbar {
    background-image: linear-gradient(to bottom, #d6effe, #b2dcf8);
    border-top: 1px solid #78b8e4;
    color: #0b3052;
}
GTKCSS

cat > /home/aero/.gtkrc-2.0 << 'GTK2EOF'
gtk-icon-theme-name="Papirus"
gtk-font-name="Noto Sans 10"
gtk-color-scheme="bg_color:#dff3ff\nfg_color:#092642\nbase_color:#f6fcff\ntext_color:#082038\nselected_bg_color:#2692e4\nselected_fg_color:#ffffff\ntooltip_bg_color:#d4f0ff\ntooltip_fg_color:#082640"
GTK2EOF

# Picom v11 config: Real smooth window open/close fade animations + glass titlebar opacity + rounded Vista/7 corners!
cat > /home/aero/.config/picom.conf << 'PICOMEOF'
backend = "xrender";
vsync = false;

# Smooth Window Open / Close / Minimize Fade Animations!
fading = true;
fade-in-step = 0.065;
fade-out-step = 0.065;
fade-delta = 7;
no-fading-openclose = false;
no-fading-destroyed-argb = false;

# Translucent Frutiger Glass Window Borders & Depth!
frame-opacity = 0.86;
inactive-opacity = 0.94;
active-opacity = 1.0;

# Soft 2000s Vista/7 Rounded Corners & Drop Shadows
corner-radius = 10;
rounded-corners-exclude = [
    "window_type = 'dock'",
    "window_type = 'desktop'",
    "name = 'AERO Panel'",
    "fullscreen"
];

shadow = true;
shadow-radius = 18;
shadow-opacity = 0.55;
shadow-offset-x = -14;
shadow-offset-y = -12;
shadow-exclude = [
    "window_type = 'desktop'",
    "name = 'AERO Panel'"
];
PICOMEOF

# Openbox config: FrutigerAeroGlass theme + Windows Key -> native aero-panel
cat > /home/aero/.config/openbox/rc.xml << 'OBEOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_config xmlns="http://openbox.org/3.4/rc">
  <theme>
    <name>FrutigerAeroGlass</name>
    <titleLayout>NLIMC</titleLayout>
    <keepBorder>yes</keepBorder>
    <animateIconify>yes</animateIconify>
    <font place="ActiveWindow"><name>Noto Sans</name><size>10</size><weight>Bold</weight></font>
    <font place="InactiveWindow"><name>Noto Sans</name><size>10</size></font>
    <font place="MenuHeader"><name>Noto Sans</name><size>10</size><weight>Bold</weight></font>
    <font place="MenuItem"><name>Noto Sans</name><size>10</size></font>
  </theme>
  <margins>
    <top>0</top><bottom>48</bottom><left>0</left><right>0</right>
  </margins>
  <keyboard>
    <keybind key="Super_L"><action name="Execute"><command>pkill -USR1 -x aero-panel</command></action></keybind>
    <keybind key="Super_R"><action name="Execute"><command>pkill -USR1 -x aero-panel</command></action></keybind>
    <keybind key="A-F1"><action name="Execute"><command>pkill -USR1 -x aero-panel</command></action></keybind>
    <keybind key="C-Escape"><action name="Execute"><command>pkill -USR1 -x aero-panel</command></action></keybind>
    <keybind key="A-F4"><action name="Close"/></keybind>
    <keybind key="A-Tab"><action name="NextWindow"/></keybind>
  </keyboard>
</openbox_config>
OBEOF

# 5. Configure Real Graphical Frutiger Aero Boot Menu + BIOS Boot Entry in /boot/extlinux.conf!
echo "[5/6] Grafik Frutiger Aero Boot Menusu ve AERO BIOS secenegi kuruluyor (/boot/extlinux.conf)..."
cp /mnt/assets/aero-boot.png /boot/aero-boot.png 2>/dev/null || true

BASE_APPEND=$(grep -m1 'APPEND ' /boot/extlinux.conf | sed 's/^[[:space:]]*APPEND[[:space:]]*//')
if [ -z "$BASE_APPEND" ]; then
    BASE_APPEND="root=/dev/sda2 modules=sd-mod,usb-storage,ext4 quiet rootfstype=ext4"
fi
# Strip any previous aero_mode flag cleanly
BASE_APPEND=$(echo "$BASE_APPEND" | sed 's/ aero_mode=[^ ]*//g')

cat > /boot/extlinux.conf << BOOTEOF
UI vesamenu.c32
DEFAULT aero_normal
PROMPT 0
TIMEOUT 50

MENU BACKGROUND aero-boot.png
MENU TITLE AERO-OS HD v2.0 — Boot & BIOS Manager
MENU WIDTH 78
MENU MARGIN 6
MENU ROWS 8
MENU VSHIFT 6
MENU TABMSGROW 18
MENU CMDLINEROW 18
MENU TIMEOUTROW 16
MENU COLOR screen       37;40      #80ffffff #00000000 std
MENU COLOR border       36;44      #c066d8ff #00000000 std
MENU COLOR title        1;37;44    #ffffffff #00000000 std
MENU COLOR sel          7;37;46    #ffffffff #d01a88e0 std
MENU COLOR unsel        37;44      #e0d8f2ff #00000000 std
MENU COLOR help         36;40      #e0a0e4ff #00000000 std
MENU COLOR timeout_msg  36;40      #ffe0fbff #00000000 std
MENU COLOR timeout      1;33;40    #ffffef70 #00000000 std

LABEL aero_normal
  MENU LABEL 1. AERO-OS HD — Normal Baslat (Frutiger Aero Native .ar)
  LINUX vmlinuz-lts
  INITRD initramfs-lts
  APPEND $BASE_APPEND

LABEL aero_bios
  MENU LABEL 2. AERO BIOS / UEFI Setup Utility (Donanim & Sistem Ayarlari)
  LINUX vmlinuz-lts
  INITRD initramfs-lts
  APPEND $BASE_APPEND aero_mode=bios

LABEL aero_wizard
  MENU LABEL 3. AERO-OS HD — 5 Adimli Kurulum Sihirbazi (OOBE)
  LINUX vmlinuz-lts
  INITRD initramfs-lts
  APPEND $BASE_APPEND aero_mode=wizard

LABEL aero_recovery
  MENU LABEL 4. AERO-OS HD — Kurtarma Konsolu (Recovery Shell)
  LINUX vmlinuz-lts
  INITRD initramfs-lts
  APPEND $BASE_APPEND aero_mode=shell
BOOTEOF

# 6. Update .bash_profile, .xinitrc (supports Boot BIOS mode, 5-step Wizard, Real Password Login Screen & Picom Animations!) & Desktop Shortcuts
echo "[6/6] Oturum, sifre giris ekrani ve acik kaynak uygulama kisayollari ayarlaniyor..."

cat > /home/aero/.bash_profile << 'BPEOF'
if grep -q 'aero_mode=shell' /proc/cmdline 2>/dev/null; then
    clear
    echo "============================================================"
    echo "  AERO-OS HD v2.0 — Kurtarma Konsolu (Recovery Shell)"
    echo "  Masaustune donmek icin: startx   |   Yeniden baslat: doas reboot"
    echo "============================================================"
elif [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then
    exec startx
fi
BPEOF

cat > /home/aero/.xinitrc << 'XEOF'
#!/bin/sh
setxkbmap tr
xrandr --output Virtual1 --mode 1280x800 2>/dev/null || xrandr --output Virtual-1 --mode 1280x800 2>/dev/null || xrandr --output Virtual1 --mode 1280x720 2>/dev/null || xrandr -s 1280x800 2>/dev/null || true
eval $(dbus-launch --sh-syntax)
pulseaudio --start 2>/dev/null || true

WP=$(ls /usr/share/aero-os/wallpapers/*.jpg | shuf -n 1)
feh --bg-fill "$WP" &

mkdir -p "$HOME/.config/pcmanfm/default"
cat > "$HOME/.config/pcmanfm/default/desktop-items-0.conf" << WPEOF
[*]
wallpaper_mode=crop
wallpaper=$WP
wallpaper_common=1
desktop_bg=#0a3b66
desktop_fg=#ffffff
desktop_shadow=#000000
desktop_font=Noto Sans Bold 10
show_wm_menu=0
WPEOF

openbox &
sleep 0.6

if [ ! -f "$HOME/.config/aero-os/no_anim" ]; then
    picom --config "$HOME/.config/picom.conf" -b 2>/dev/null || true
fi

# Boot Menu -> AERO BIOS mode!
if grep -q 'aero_mode=bios' /proc/cmdline 2>/dev/null; then
    /usr/bin/aero-bios
fi

# Boot Menu -> Wizard mode OR first boot!
if grep -q 'aero_mode=wizard' /proc/cmdline 2>/dev/null || [ ! -f "$HOME/.config/aero-os/profile.json" ]; then
    /usr/bin/aero-wizard
fi

# Password Login Screen on EVERY reboot when password is set!
if [ -f "$HOME/.config/aero-os/auth.sha" ]; then
    /usr/bin/aero-login
fi

pcmanfm --desktop &
exec /usr/bin/aero-panel
XEOF
chmod +x /home/aero/.xinitrc

# Add LibreOffice & Geany IDE shortcuts onto Desktop as well
cat > /home/aero/Desktop/LibreOffice.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=LibreOffice
Exec=libreoffice --writer
Icon=libreoffice-writer
Terminal=false
DEOF

cat > /home/aero/Desktop/Geany.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=Geany IDE
Exec=geany
Icon=geany
Terminal=false
DEOF
chmod +x /home/aero/Desktop/*.desktop
chown -R aero:aero /home/aero

file /usr/bin/aero-panel /usr/bin/aero-login /usr/bin/aero-wizard /usr/bin/aero-bios /usr/bin/aero-studio /usr/bin/aero-bsod
sync
echo "Restarting X11 session into AERO-OS HD v2.0..."
pkill -x aero-panel 2>/dev/null || true
echo "AERO_V2_DEPLOY_OK"
