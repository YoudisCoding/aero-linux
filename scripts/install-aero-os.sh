#!/bin/sh
# ============================================================================
# AERO-OS HD v3.0 — Tek Adimda Guvenli Kurulum Sihirbazi (Live ISO Installer)
# Kullanim: Live ISO acildiginda 'root' ile giris yapin ve calistirin:
#     sh /media/cdrom/aero/install-aero-os.sh
# ============================================================================
set -e

ASSET_DIR="$(cd "$(dirname "$0")" && pwd)"

clear
echo "=================================================================="
echo "  AERO-OS HD v3.0 — Frutiger Aero Native (.ar + LLVM) Kurulumu"
echo "=================================================================="
echo ""
echo "Mevcut diskler:"
for d in /sys/block/sd* /sys/block/nvme* /sys/block/vd*; do
    [ -e "$d" ] || continue
    name=$(basename "$d")
    sz_sec=$(cat "$d/size" 2>/dev/null || echo 0)
    sz_gb=$((sz_sec / 2097152))
    echo "  -> /dev/$name  (${sz_gb} GB)"
done
echo ""
printf "Kurulum yapilacak diski yazin [varsayilan: /dev/sda]: "
read TARGET_DISK
[ -z "$TARGET_DISK" ] && TARGET_DISK="/dev/sda"

if [ ! -b "$TARGET_DISK" ]; then
    echo "HATA: '$TARGET_DISK' gecerli bir disk degil!"
    exit 1
fi

echo ""
echo "DIKKAT: '$TARGET_DISK' diskindeki TUM VERILER SILINECEKTIR!"
printf "Devam etmek icin buyuk harfle EVET yazin: "
read CONFIRM
if [ "$CONFIRM" != "EVET" ]; then
    echo "Kurulum iptal edildi. Hicbir disk degistirilmedi."
    exit 0
fi

# 1. Networking (auto-DHCP on eth0/enp*)
echo "[1/6] Ag baglantisi hazirlaniyor..."
ip link set lo up 2>/dev/null || true
NIC=$(ip -o link show | awk -F': ' '{print $2}' | grep -E '^(eth|en)' | head -n 1)
if [ -n "$NIC" ]; then
    ip link set "$NIC" up 2>/dev/null || true
    udhcpc -i "$NIC" -q -t 10 || true
fi

cat > /etc/apk/repositories << 'EOF'
https://dl-cdn.alpinelinux.org/alpine/v3.21/main
https://dl-cdn.alpinelinux.org/alpine/v3.21/community
EOF

setup-hostname -n aero-os
hostname aero-os

# 2. Install base Alpine Linux 6.12 LTS onto target disk
echo "[2/6] Disk bolumleniyor ve Linux 6.12 LTS cekirdegi kuruluyor ($TARGET_DISK)..."
ERASE_DISKS="$TARGET_DISK" setup-disk -m sys -s 0 "$TARGET_DISK" < /dev/null
sleep 2

case "$TARGET_DISK" in
    *nvme*|*mmcblk*)
        BOOT_DEV="${TARGET_DISK}p1"
        ROOT_DEV="${TARGET_DISK}p2"
        ;;
    *)
        BOOT_DEV="${TARGET_DISK}1"
        ROOT_DEV="${TARGET_DISK}2"
        ;;
esac
if [ ! -b "$ROOT_DEV" ]; then
    ROOT_DEV=$(blkid | grep "$TARGET_DISK" | grep 'TYPE="ext4"' | tail -n 1 | cut -d: -f1)
fi

mkdir -p /mnt/target
mount "$ROOT_DEV" /mnt/target
if [ -b "$BOOT_DEV" ] && [ "$BOOT_DEV" != "$ROOT_DEV" ]; then
    mount "$BOOT_DEV" /mnt/target/boot
fi
mount --bind /proc /mnt/target/proc
mount --bind /sys /mnt/target/sys
mount --bind /dev /mnt/target/dev
cp /etc/resolv.conf /mnt/target/etc/resolv.conf
cp /etc/apk/repositories /mnt/target/etc/apk/repositories

# 3. Copy AERO-OS HD v3.0 assets (.ar sources, LLVM .o objects, 3D icons, 10 HD wallpapers, boot splash)
echo "[3/6] AERO-OS HD v3.0 dosyalari, 3D ikonlar ve 10 HD duvar kagidi kopyalaniyor..."
mkdir -p /mnt/target/usr/src/aero-os /mnt/target/usr/share/aero-os/icons /mnt/target/usr/share/aero-os/wallpapers /mnt/target/etc/aero-os /mnt/target/usr/local/sbin
cp "$ASSET_DIR"/native/*.ar /mnt/target/usr/src/aero-os/
cp "$ASSET_DIR"/native/*.o /mnt/target/usr/src/aero-os/
cp "$ASSET_DIR"/native/aero_linux_rt.c /mnt/target/usr/src/aero-os/
cp "$ASSET_DIR"/icons/* /mnt/target/usr/share/aero-os/icons/
cp "$ASSET_DIR"/wallpapers/*.jpg /mnt/target/usr/share/aero-os/wallpapers/
cp "$ASSET_DIR"/mascot.png /mnt/target/usr/share/aero-os/mascot.png
cp "$ASSET_DIR"/aero-boot.png /mnt/target/boot/aero-boot.png 2>/dev/null || true
cp "$ASSET_DIR"/aero /mnt/target/usr/local/bin/aero
chmod 755 /mnt/target/usr/local/bin/aero

# 4. Chroot: Install packages, link 7 native .ar ELF apps, apply Frutiger 2000s Glass Theme & Hardening!
echo "[4/6] Firefox, LibreOffice, Geany, GIMP, Xorg, GTK3, Picom ve nftables kuruluyor..."
chroot /mnt/target /bin/sh << 'CHROOT_EOF'
set -e
apk update
apk add --no-cache \
    bash doas shadow util-linux-login eudev dbus dbus-x11 nftables \
    xorg-server xf86-video-vmware xf86-video-vesa xf86-video-fbdev xf86-video-intel xf86-video-amdgpu \
    xf86-input-libinput xinit xrandr setxkbmap mesa-dri-gallium mesa-gl \
    openbox picom pcmanfm feh xfce4-terminal \
    firefox audacious pulseaudio pulseaudio-alsa alsa-utils \
    libreoffice geany git gdb make cmake gimp mousepad galculator htop \
    gcc musl-dev gtk+3.0 gtk+3.0-dev libx11-dev pkgconf librsvg file curl wget nano procps \
    font-noto font-dejavu font-liberation \
    papirus-icon-theme adwaita-icon-theme hicolor-icon-theme

gtk-update-icon-cache -f /usr/share/icons/Papirus 2>/dev/null || true
chmod u+s /usr/libexec/Xorg 2>/dev/null || true
chmod u+s /usr/bin/Xorg 2>/dev/null || true

# Link all 7 native .ar -> LLVM x86_64 ELF executables!
CFLAGS=$(pkg-config --cflags gtk+-3.0)
LIBS="$(pkg-config --libs gtk+-3.0) -lX11 -lm"
gcc -O2 -fPIC -c /usr/src/aero-os/aero_linux_rt.c $CFLAGS -o /usr/src/aero-os/aero_linux_rt.o
for app in aero-av aero-panel aero-login aero-wizard aero-bios aero-studio aero-bsod; do
    gcc -O2 /usr/src/aero-os/${app}.o /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/${app}
    chown root:root /usr/bin/${app}
    chmod 755 /usr/bin/${app}
done
ln -sf /usr/bin/aero-bsod /usr/local/bin/aero-bsod

# Networking & services
cat > /etc/network/interfaces << 'NETEOF'
auto lo
iface lo inet loopback
auto eth0
iface eth0 inet dhcp
NETEOF
grep -q 'aero-os' /etc/hosts 2>/dev/null || echo '127.0.0.1 aero-os' >> /etc/hosts

rc-update add devfs sysinit 2>/dev/null || true
rc-update add udev sysinit 2>/dev/null || true
rc-update add udev-trigger sysinit 2>/dev/null || true
rc-update add networking boot 2>/dev/null || true
rc-update add nftables boot 2>/dev/null || true
rc-update add dbus default 2>/dev/null || true

# Create desktop user 'aero' (default password 'aero', changed in Setup Wizard!)
adduser -D -s /bin/bash aero
echo "aero:aero" | chpasswd
for grp in wheel video audio input; do addgroup aero "$grp" 2>/dev/null || true; done
sed -i 's|^tty1::respawn:.*|tty1::respawn:/bin/login -f aero|' /etc/inittab
sed -i '/^tty[2-6]::/d' /etc/inittab
passwd -l root 2>/dev/null || true

# Least-privilege doas + allowlisted sys helper
cat > /usr/local/sbin/aero-sys-helper << 'HLP'
#!/bin/sh
set -e
case "$1" in
    set-timeout)
        SEC="$2"
        case "$SEC" in ''|*[!0-9]*) exit 1 ;; esac
        if [ "$SEC" -lt 1 ] || [ "$SEC" -gt 30 ]; then exit 1; fi
        sed -i "s/^TIMEOUT .*/TIMEOUT $((SEC * 10))/" /boot/extlinux.conf
        ;;
    set-aero-pw)
        IFS= read -r NEWPW
        [ -n "$NEWPW" ] || exit 1
        printf 'aero:%s\n' "$NEWPW" | chpasswd
        ;;
    *) exit 1 ;;
esac
HLP
chown root:root /usr/local/sbin/aero-sys-helper && chmod 755 /usr/local/sbin/aero-sys-helper

mkdir -p /etc/doas.d /etc/X11/xorg.conf.d /etc/sysctl.d
cat > /etc/doas.d/doas.conf << 'DOASEOF'
permit nopass aero as root cmd /sbin/reboot
permit nopass aero as root cmd /sbin/poweroff
permit nopass aero as root cmd /usr/local/sbin/aero-sys-helper
permit persist :wheel
DOASEOF
chmod 600 /etc/doas.d/doas.conf

cat > /etc/X11/xorg.conf.d/10-security.conf << 'XSECEOF'
Section "ServerFlags"
    Option "DontVTSwitch" "true"
    Option "DontZap" "true"
EndSection
XSECEOF

cat > /etc/sysctl.d/99-aero-hardening.conf << 'SYSEOF'
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.randomize_va_space = 2
kernel.yama.ptrace_scope = 1
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.icmp_echo_ignore_broadcasts = 1
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
fs.suid_dumpable = 0
SYSEOF

cat > /etc/nftables.nft << 'NFTEOF'
#!/usr/sbin/nft -f
flush ruleset
table inet aero_fw {
    chain input {
        type filter hook input priority 0; policy drop;
        iif "lo" accept
        ct state established,related accept
        ct state invalid drop
    }
    chain forward { type filter hook forward priority 0; policy drop; }
    chain output  { type filter hook output  priority 0; policy accept; }
}
NFTEOF
chmod 600 /etc/nftables.nft

# Frutiger Aero 2000s Glass Openbox Theme + GTK3/GTK2 Glass CSS + Picom Animations
mkdir -p /usr/share/themes/FrutigerAeroGlass/openbox-3 \
    /home/aero/Desktop /home/aero/Downloads \
    /home/aero/.config/openbox /home/aero/.config/pcmanfm/default \
    /home/aero/.config/gtk-3.0 /home/aero/.config/aero-os

cat > /usr/share/themes/FrutigerAeroGlass/openbox-3/themerc << 'THEMEEOF'
border.width: 2
window.handle.width: 3
padding.width: 10
padding.height: 6
window.active.border.color: #166cb8
window.inactive.border.color: #6c9ec8
window.active.title.bg: raised splitvertical gradient
window.active.title.bg.color: #9ee0ff
window.active.title.bg.colorTo: #3496e4
window.active.title.bg.color.splitTo: #5cc4fc
window.active.title.bg.colorTo.splitTo: #1666b8
window.inactive.title.bg: raised splitvertical gradient
window.inactive.title.bg.color: #cde8f8
window.inactive.title.bg.colorTo: #84b4d8
window.inactive.title.bg.color.splitTo: #a8d2ec
window.inactive.title.bg.colorTo.splitTo: #689ac2
window.active.label.bg: parentrelative
window.active.label.text.color: #ffffff
window.active.label.text.font: shadow=y:shadowtint=65:shadowoffset=1
window.inactive.label.bg: parentrelative
window.inactive.label.text.color: #eef8ff
window.active.button.unpressed.bg: raised splitvertical gradient
window.active.button.unpressed.bg.color: #c2eeff
window.active.button.unpressed.bg.colorTo: #3ea2ec
window.active.button.unpressed.bg.color.splitTo: #7cd4ff
window.active.button.unpressed.bg.colorTo.splitTo: #1c78c8
window.active.button.unpressed.image.color: #ffffff
window.active.button.close.unpressed.bg: raised splitvertical gradient
window.active.button.close.unpressed.bg.color: #ffa296
window.active.button.close.unpressed.bg.colorTo: #d43228
window.active.button.close.unpressed.bg.color.splitTo: #ff6c5c
window.active.button.close.unpressed.bg.colorTo.splitTo: #a81c16
THEMEEOF

cat > /home/aero/.config/gtk-3.0/settings.ini << 'GTKEOF'
[Settings]
gtk-icon-theme-name=Papirus
gtk-fallback-icon-theme=Adwaita
gtk-font-name=Noto Sans 10
gtk-application-prefer-dark-theme=0
GTKEOF

cat > /home/aero/.config/gtk-3.0/gtk.css << 'GTKCSS'
window.background:not(.panel):not(.startmenu):not(.pwrflyout):not(.login-win):not(.bios-win):not(.wizard-win):not(.studio-win):not(.av-win) {
    background-image: linear-gradient(180deg, #eff9ff 0%, #dff2ff 100%);
    color: #0b2844;
}
menubar, toolbar, headerbar {
    background-image: linear-gradient(to bottom, #f2fbff 0%, #c6e8ff 48%, #9cd4fa 52%, #ccecff 100%);
    border-bottom: 1px solid #5ca4dc; color: #0a2a4a;
}
window.background:not(.panel):not(.startmenu):not(.pwrflyout):not(.login-win):not(.bios-win):not(.wizard-win):not(.studio-win):not(.av-win) button {
    background-image: linear-gradient(to bottom, #ffffff 0%, #dff3ff 48%, #bce2fc 52%, #e4f6ff 100%);
    border: 1px solid #64a8d8; border-radius: 6px; color: #0b2c4c;
}
placessidebar, window:not(.wizard-win) .sidebar {
    background-image: linear-gradient(180deg, #e4f5ff 0%, #c4e6fc 100%);
    border-right: 1px solid #78b8e4; color: #0a2a48;
}
treeview.view:selected, row:selected {
    background-image: linear-gradient(to bottom, #82d4ff 0%, #349ce8 50%, #1a78cc 52%, #3ca6f4 100%);
    color: #ffffff; border-radius: 5px;
}
GTKCSS

cat > /home/aero/.config/picom.conf << 'PICOMEOF'
backend = "xrender";
fading = true; fade-in-step = 0.065; fade-out-step = 0.065; fade-delta = 7;
no-fading-openclose = false;
frame-opacity = 0.86; inactive-opacity = 0.94;
corner-radius = 10;
rounded-corners-exclude = [ "window_type = 'dock'", "window_type = 'desktop'", "name = 'AERO Panel'", "fullscreen" ];
shadow = true; shadow-radius = 18; shadow-opacity = 0.55; shadow-offset-x = -14; shadow-offset-y = -12;
shadow-exclude = [ "window_type = 'desktop'", "name = 'AERO Panel'" ];
PICOMEOF

cat > /home/aero/.config/openbox/rc.xml << 'OBEOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_config xmlns="http://openbox.org/3.4/rc">
  <theme><name>FrutigerAeroGlass</name><titleLayout>NLIMC</titleLayout><animateIconify>yes</animateIconify></theme>
  <margins><top>0</top><bottom>48</bottom><left>0</left><right>0</right></margins>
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

cat > /home/aero/.config/pcmanfm/default/pcmanfm.conf << 'PMCEOF'
[config]
quick_exec=1
[ui]
big_icon_size=64
small_icon_size=24
PMCEOF

cat > /home/aero/.bash_profile << 'BPEOF'
if grep -q 'aero_mode=shell' /proc/cmdline 2>/dev/null; then
    clear; echo "AERO-OS HD Kurtarma Konsolu — startx veya doas reboot"
elif [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then
    exec startx
fi
BPEOF

cat > /home/aero/.xinitrc << 'XEOF'
#!/bin/sh
setxkbmap tr
xrandr --output Virtual1 --mode 1280x800 2>/dev/null || xrandr -s 1280x800 2>/dev/null || true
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
[ ! -f "$HOME/.config/aero-os/no_anim" ] && picom --config "$HOME/.config/picom.conf" -b 2>/dev/null || true
grep -q 'aero_mode=bios' /proc/cmdline 2>/dev/null && /usr/bin/aero-bios
if grep -q 'aero_mode=wizard' /proc/cmdline 2>/dev/null || [ ! -f "$HOME/.config/aero-os/profile.json" ]; then
    /usr/bin/aero-wizard
fi
[ -f "$HOME/.config/aero-os/auth.sha" ] && /usr/bin/aero-login
pcmanfm --desktop &
exec /usr/bin/aero-panel
XEOF
chmod +x /home/aero/.xinitrc

# Desktop shortcuts
cat > /home/aero/Desktop/Firefox.desktop << 'E'
[Desktop Entry]
Type=Application
Name=Mozilla Firefox
Exec=firefox
Icon=firefox
Terminal=false
E
cat > /home/aero/Desktop/DosyaGezgini.desktop << 'E'
[Desktop Entry]
Type=Application
Name=Dosya Gezgini
Exec=pcmanfm
Icon=/usr/share/aero-os/icons/folder.png
Terminal=false
E
cat > /home/aero/Desktop/KomutIstemi.desktop << 'E'
[Desktop Entry]
Type=Application
Name=Komut İstemi
Exec=xfce4-terminal
Icon=/usr/share/aero-os/icons/terminal.png
Terminal=false
E
cat > /home/aero/Desktop/MP3Calar.desktop << 'E'
[Desktop Entry]
Type=Application
Name=MP3 Çalar
Exec=audacious
Icon=/usr/share/aero-os/icons/music.png
Terminal=false
E
cat > /home/aero/Desktop/AEROStudio.desktop << 'E'
[Desktop Entry]
Type=Application
Name=AERO Studio
Exec=/usr/bin/aero-studio
Icon=/usr/share/aero-os/icons/studio.png
Terminal=false
E
cat > /home/aero/Desktop/AEROAntivirus.desktop << 'E'
[Desktop Entry]
Type=Application
Name=AERO Antivirüs
Exec=/usr/bin/aero-av
Icon=/usr/share/aero-os/icons/shield.png
Terminal=false
E
cat > /home/aero/Desktop/LibreOffice.desktop << 'E'
[Desktop Entry]
Type=Application
Name=LibreOffice
Exec=libreoffice --writer
Icon=libreoffice-writer
Terminal=false
E
cat > /home/aero/Desktop/Geany.desktop << 'E'
[Desktop Entry]
Type=Application
Name=Geany IDE
Exec=geany
Icon=geany
Terminal=false
E
chmod +x /home/aero/Desktop/*.desktop
chown -R aero:aero /home/aero

# SHA-256 Integrity Manifest
sha256sum /usr/bin/aero-av /usr/bin/aero-panel /usr/bin/aero-login /usr/bin/aero-wizard /usr/bin/aero-bios /usr/bin/aero-studio /usr/bin/aero-bsod /usr/local/sbin/aero-sys-helper > /etc/aero-os/integrity.sha256
chmod 644 /etc/aero-os/integrity.sha256

# Graphical Frutiger Aero Boot Menu in /boot/extlinux.conf
if [ -f /boot/extlinux.conf ]; then
    BASE_APPEND=$(grep -m1 'APPEND ' /boot/extlinux.conf | sed 's/^[[:space:]]*APPEND[[:space:]]*//' | sed 's/ aero_mode=[^ ]*//g')
    cat > /boot/extlinux.conf << BOOTEOF
UI vesamenu.c32
DEFAULT aero_normal
PROMPT 0
TIMEOUT 50
MENU BACKGROUND aero-boot.png
MENU TITLE AERO-OS HD v3.0 — Boot & BIOS Manager
MENU COLOR sel   7;37;46 #ffffffff #d01a88e0 std
MENU COLOR unsel 37;44   #e0d8f2ff #00000000 std
LABEL aero_normal
  MENU LABEL 1. AERO-OS HD — Normal Baslat (Frutiger Aero Native .ar)
  LINUX vmlinuz-lts
  INITRD initramfs-lts
  APPEND $BASE_APPEND
LABEL aero_bios
  MENU LABEL 2. AERO BIOS / UEFI Setup Utility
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
fi
CHROOT_EOF

echo "[5/6] Diskler senkronize ediliyor..."
sync
umount /mnt/target/dev /mnt/target/sys /mnt/target/proc 2>/dev/null || true
umount /mnt/target/boot 2>/dev/null || true
umount /mnt/target 2>/dev/null || true

echo "=================================================================="
echo "  [6/6] AERO-OS HD v3.0 KURULUMU BASARIYLA TAMAMLANDI!"
echo "  Simdi USB/ISO'yu cikarin ve yeniden baslatmak icin ENTER'a basin."
echo "=================================================================="
read _DUMMY
reboot
