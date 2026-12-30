#!/bin/sh
set -e

echo "============================================================"
echo "  AERO-OS HD — Native .ar -> LLVM -> ELF Masaustu Kurulumu"
echo "============================================================"

# 1. Install GTK3 dev headers + pkgconf + file (for native ELF linking & verification)
echo "[1/4] GTK3 linker basliklari kuruluyor..."
apk add --no-cache gtk+3.0-dev pkgconf file

# 2. Copy authentic .ar source code + AERO/LLVM compiled x86_64 ELF .o objects
echo "[2/4] .ar kaynak kodlari ve LLVM x86_64 .o dosyalari kopyalaniyor..."
mkdir -p /usr/src/aero-os /usr/share/aero-os/icons
cp /mnt/assets/native/*.ar /usr/src/aero-os/
cp /mnt/assets/native/*.o /usr/src/aero-os/
cp /mnt/assets/native/aero_linux_rt.c /usr/src/aero-os/
cp /mnt/assets/icons/*.png /usr/share/aero-os/icons/ 2>/dev/null || true
cp /mnt/assets/icons/*.svg /usr/share/aero-os/icons/ 2>/dev/null || true

# 3. Compile thin Linux runtime + link all 4 native AERO ELF x86_64 executables!
echo "[3/4] Native x86_64 ELF binary dosyalari baglaniyor..."
CFLAGS=$(pkg-config --cflags gtk+-3.0)
LIBS=$(pkg-config --libs gtk+-3.0)

gcc -O2 -fPIC -c /usr/src/aero-os/aero_linux_rt.c $CFLAGS -o /usr/src/aero-os/aero_linux_rt.o
gcc -O2 /usr/src/aero-os/aero-panel.o  /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-panel
gcc -O2 /usr/src/aero-os/aero-wizard.o /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-wizard
gcc -O2 /usr/src/aero-os/aero-bsod.o   /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-bsod
gcc -O2 /usr/src/aero-os/aero-studio.o /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/aero-studio

chmod +x /usr/bin/aero-panel /usr/bin/aero-wizard /usr/bin/aero-bsod /usr/bin/aero-studio
ln -sf /usr/bin/aero-bsod /usr/local/bin/aero-bsod

# Remove old Python desktop scripts — ZERO Python runs in the desktop shell!
rm -f /usr/share/aero-os/aero-panel.py /usr/share/aero-os/aero-wizard.py \
      /usr/share/aero-os/aero-bsod.py /usr/share/aero-os/aero-studio.py

echo "[4/4] Masaustu yapilandirmasi Native AERO ELF binary'lerine geciriliyor..."

# Update Openbox rc.xml so Windows key signals native /usr/bin/aero-panel!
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
      <action name="Execute"><command>pkill -USR1 -x aero-panel</command></action>
    </keybind>
    <keybind key="Super_R">
      <action name="Execute"><command>pkill -USR1 -x aero-panel</command></action>
    </keybind>
    <keybind key="A-F1">
      <action name="Execute"><command>pkill -USR1 -x aero-panel</command></action>
    </keybind>
    <keybind key="C-Escape">
      <action name="Execute"><command>pkill -USR1 -x aero-panel</command></action>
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

# Update Desktop shortcut for AERO Studio -> native /usr/bin/aero-studio
cat > /home/aero/Desktop/AEROStudio.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=AERO Studio
Exec=/usr/bin/aero-studio
Icon=/usr/share/aero-os/icons/studio.png
Terminal=false
DEOF
chmod +x /home/aero/Desktop/*.desktop

# Update .xinitrc -> launches native /usr/bin/aero-wizard and exec /usr/bin/aero-panel!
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
    /usr/bin/aero-wizard
fi

pcmanfm --desktop &

if [ ! -f "$HOME/.config/aero-os/launched" ]; then
    touch "$HOME/.config/aero-os/launched"
    USAGE=$(grep -o '"usage": [0-9]' "$HOME/.config/aero-os/profile.json" 2>/dev/null | awk '{print $2}')
    case "$USAGE" in
        0) /usr/bin/aero-studio & ;;
        2) audacious & ;;
        3) xfce4-terminal & ;;
        *) firefox & ;;
    esac
fi

exec /usr/bin/aero-panel
XEOF
chmod +x /home/aero/.xinitrc
chown -R aero:aero /home/aero

file /usr/bin/aero-panel /usr/bin/aero-wizard /usr/bin/aero-bsod /usr/bin/aero-studio
sync
echo "Restarting X11 session into 100% Native AERO ELF Desktop..."
pkill -f aero-panel 2>/dev/null || true
echo "NATIVE_AERO_DEPLOY_OK"
