#!/bin/sh
set -e
exec > /dev/tty1 2>&1

echo "============================================================"
echo "  AERO-OS HD — Otomatik Kurulum Basliyor..."
echo "============================================================"

# 1. Bring up NAT networking via DHCP automatically (zero user config!)
ip link set lo up 2>/dev/null || true
ip link set eth0 up 2>/dev/null || true
udhcpc -i eth0 -q -t 10 || true

cat > /etc/apk/repositories << 'EOF'
https://dl-cdn.alpinelinux.org/alpine/v3.21/main
https://dl-cdn.alpinelinux.org/alpine/v3.21/community
EOF

setup-hostname -n aero-os
hostname aero-os
echo "root:aero" | chpasswd

# 2. Install base kernel permanently onto /dev/sda (unattended!)
echo "[1/5] Disk hazirlaniyor ve cekirdek kuruluyor (/dev/sda)..."
ERASE_DISKS=/dev/sda setup-disk -m sys -s 0 /dev/sda < /dev/null

# 3. Mount newly installed root & boot partitions
sleep 1
ROOT_DEV="/dev/sda2"
BOOT_DEV="/dev/sda1"
if [ ! -b "$ROOT_DEV" ]; then
    ROOT_DEV=$(blkid | grep '/dev/sda' | grep 'TYPE="ext4"' | tail -n 1 | cut -d: -f1)
fi
echo "Root=$ROOT_DEV Boot=$BOOT_DEV"

mkdir -p /mnt/target
mount "$ROOT_DEV" /mnt/target
if [ "$BOOT_DEV" != "$ROOT_DEV" ]; then
    mount "$BOOT_DEV" /mnt/target/boot
fi

mount --bind /proc /mnt/target/proc
mount --bind /sys /mnt/target/sys
mount --bind /dev /mnt/target/dev
cp /etc/resolv.conf /mnt/target/etc/resolv.conf
cp /etc/apk/repositories /mnt/target/etc/apk/repositories

# Copy AERO-OS assets, HD wallpapers, realistic custom SVG icons & apps
echo "[2/5] 10 Full-HD Frutiger Aero duvar kagidi, gercekci ikonlar ve AERO-OS uygulamalari kopyalaniyor..."
mkdir -p /mnt/target/usr/share/aero-os/wallpapers /mnt/target/usr/share/aero-os/icons
cp /mnt/assets/wallpapers/*.jpg /mnt/target/usr/share/aero-os/wallpapers/
cp /mnt/assets/icons/*.svg /mnt/target/usr/share/aero-os/icons/ 2>/dev/null || true
cp /mnt/assets/icons/*.png /mnt/target/usr/share/aero-os/icons/ 2>/dev/null || true
cp /mnt/assets/mascot.png /mnt/target/usr/share/aero-os/mascot.png
cp /mnt/assets/aero-wizard.py /mnt/target/usr/share/aero-os/aero-wizard.py
cp /mnt/assets/aero-panel.py /mnt/target/usr/share/aero-os/aero-panel.py
cp /mnt/assets/aero-studio.py /mnt/target/usr/share/aero-os/aero-studio.py
cp /mnt/assets/aero-bsod.py /mnt/target/usr/share/aero-os/aero-bsod.py
cp /mnt/assets/aero /mnt/target/usr/local/bin/aero
cat > /mnt/target/usr/local/bin/aero-bsod << 'BSODE'
#!/bin/sh
exec python3 /usr/share/aero-os/aero-bsod.py "$@"
BSODE
chmod +x /mnt/target/usr/local/bin/aero /mnt/target/usr/local/bin/aero-bsod /mnt/target/usr/share/aero-os/*.py

# 4. Install Real Mozilla Firefox, Realistic Papirus Icon Theme, Xorg, Openbox, Picom, PCManFM, Audacious, GCC & GTK3!
echo "[3/5] Gercek Mozilla Firefox, Papirus HD Ikonlar, Xorg, Ses, MP3 Calar ve GTK3 indiriliyor..."
chroot /mnt/target /bin/sh << 'CHROOT_EOF'
set -e
apk update
apk add --no-cache \
    bash doas shadow util-linux-login eudev dbus dbus-x11 \
    xorg-server xf86-video-vmware xf86-video-vesa xf86-video-fbdev \
    xf86-input-libinput xinit xrandr setxkbmap mesa-dri-gallium mesa-gl \
    openbox picom pcmanfm feh xfce4-terminal \
    firefox audacious pulseaudio pulseaudio-alsa alsa-utils \
    python3 py3-gobject3 gtk+3.0 py3-cairo librsvg \
    gcc musl-dev curl wget nano procps \
    font-noto font-dejavu font-liberation \
    papirus-icon-theme adwaita-icon-theme hicolor-icon-theme

# Refresh GTK icon caches so all realistic HD icons load immediately
gtk-update-icon-cache -f /usr/share/icons/Papirus 2>/dev/null || true
gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true

# Allow non-root user 'aero' to launch Xorg cleanly
chmod u+s /usr/libexec/Xorg 2>/dev/null || true
chmod u+s /usr/bin/Xorg 2>/dev/null || true

# Configure zero-config automatic DHCP networking on boot
cat > /etc/network/interfaces << 'NETEOF'
auto lo
iface lo inet loopback
auto eth0
iface eth0 inet dhcp
NETEOF

rc-update add devfs sysinit 2>/dev/null || true
rc-update add udev sysinit 2>/dev/null || true
rc-update add udev-trigger sysinit 2>/dev/null || true
rc-update add networking boot 2>/dev/null || true
rc-update add dbus default 2>/dev/null || true

# Create desktop user 'aero' with passwordless doas (for clean Reboot/Shutdown)
adduser -D -s /bin/bash aero
echo "aero:aero" | chpasswd
addgroup aero wheel 2>/dev/null || true
addgroup aero video 2>/dev/null || true
addgroup aero audio 2>/dev/null || true
addgroup aero input 2>/dev/null || true
mkdir -p /etc/doas.d
echo "permit nopass :wheel" > /etc/doas.d/doas.conf

# Automatic graphical login on tty1
sed -i 's|^tty1::respawn:.*|tty1::respawn:/bin/login -f aero|' /etc/inittab

# Setup user dirs & GTK3 realistic Papirus icon theme
mkdir -p /home/aero/Desktop /home/aero/Downloads \
    /home/aero/.config/openbox \
    /home/aero/.config/pcmanfm/default \
    /home/aero/.config/gtk-3.0 \
    /home/aero/.config/aero-os

cat > /home/aero/.config/gtk-3.0/settings.ini << 'GTKEOF'
[Settings]
gtk-icon-theme-name=Papirus
gtk-fallback-icon-theme=Adwaita
gtk-font-name=Noto Sans 10
gtk-application-prefer-dark-theme=0
GTKEOF

cat > /home/aero/.gtkrc-2.0 << 'GTK2EOF'
gtk-icon-theme-name="Papirus"
gtk-font-name="Noto Sans 10"
GTK2EOF

cat > /home/aero/.bash_profile << 'BPEOF'
if [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then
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
sleep 0.8
picom --backend xrender --shadow -b 2>/dev/null || true

if [ ! -f "$HOME/.config/aero-os/profile.json" ]; then
    python3 /usr/share/aero-os/aero-wizard.py
fi

pcmanfm --desktop &

if [ ! -f "$HOME/.config/aero-os/launched" ]; then
    touch "$HOME/.config/aero-os/launched"
    USAGE=$(python3 -c "import json,os; print(json.load(open(os.path.expanduser('~/.config/aero-os/profile.json'))).get('usage',1))" 2>/dev/null || echo 1)
    case "$USAGE" in
        0) python3 /usr/share/aero-os/aero-studio.py & ;;
        2) audacious & ;;
        3) xfce4-terminal & ;;
        *) firefox & ;;
    esac
fi

exec python3 /usr/share/aero-os/aero-panel.py
XEOF
chmod +x /home/aero/.xinitrc

cat > /home/aero/.config/pcmanfm/default/pcmanfm.conf << 'PMCEOF'
[config]
quick_exec=1
[ui]
big_icon_size=64
small_icon_size=24
PMCEOF

cat > /home/aero/.config/pcmanfm/default/desktop-items-0.conf << 'PCEOF'
[*]
wallpaper_mode=crop
wallpaper=/usr/share/aero-os/wallpapers/wp0.jpg
wallpaper_common=1
desktop_bg=#0a3b66
desktop_fg=#ffffff
desktop_shadow=#000000
desktop_font=Noto Sans Bold 10
show_wm_menu=0
PCEOF

cat > /home/aero/Desktop/Firefox.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=Mozilla Firefox
Exec=firefox
Icon=firefox
Terminal=false
DEOF

cat > /home/aero/Desktop/DosyaGezgini.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=Dosya Gezgini
Exec=pcmanfm
Icon=/usr/share/aero-os/icons/folder.png
Terminal=false
DEOF

cat > /home/aero/Desktop/KomutIstemi.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=Komut İstemi
Exec=xfce4-terminal
Icon=/usr/share/aero-os/icons/terminal.png
Terminal=false
DEOF

cat > /home/aero/Desktop/MP3Calar.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=MP3 Çalar
Exec=audacious
Icon=/usr/share/aero-os/icons/music.png
Terminal=false
DEOF

cat > /home/aero/Desktop/AEROStudio.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=AERO Studio
Exec=python3 /usr/share/aero-os/aero-studio.py
Icon=/usr/share/aero-os/icons/studio.png
Terminal=false
DEOF

chmod +x /home/aero/Desktop/*.desktop

# Openbox config: Windows Key (Super_L / Super_R) + Alt+F1 + Ctrl+Esc opens Mint-style AERO Search Menu!
cat > /home/aero/.config/openbox/rc.xml << 'OBEOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_config xmlns="http://openbox.org/3.4/rc">
  <theme>
    <name>Clearlooks</name>
    <titleLayout>NLIMC</titleLayout>
    <font place="ActiveWindow"><name>Noto Sans</name><size>10</size><weight>Bold</weight></font>
    <font place="InactiveWindow"><name>Noto Sans</name><size>10</size></font>
  </theme>
  <margins>
    <top>0</top><bottom>48</bottom><left>0</left><right>0</right>
  </margins>
  <keyboard>
    <keybind key="Super_L">
      <action name="Execute"><command>pkill -USR1 -f aero-panel.py</command></action>
    </keybind>
    <keybind key="Super_R">
      <action name="Execute"><command>pkill -USR1 -f aero-panel.py</command></action>
    </keybind>
    <keybind key="A-F1">
      <action name="Execute"><command>pkill -USR1 -f aero-panel.py</command></action>
    </keybind>
    <keybind key="C-Escape">
      <action name="Execute"><command>pkill -USR1 -f aero-panel.py</command></action>
    </keybind>
    <keybind key="A-F4">
      <action name="Close"/>
    </keybind>
    <keybind key="A-Tab">
      <action name="NextWindow"/>
    </keybind>
  </keyboard>
</openbox_config>
OBEOF

chown -R aero:aero /home/aero
CHROOT_EOF

echo "[5/5] AERO-OS HD kurulumu tamamlandi! Sistem yeniden baslatilmak uzere kapatiliyor..."
sync
umount /mnt/target/dev /mnt/target/sys /mnt/target/proc 2>/dev/null || true
umount /mnt/target/boot 2>/dev/null || true
umount /mnt/target 2>/dev/null || true
poweroff
