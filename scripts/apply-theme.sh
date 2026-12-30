#!/bin/sh
set -e

echo "=== AERO-OS HD Canli Tema & Ikon Guncellemesi ==="

# 1. Copy new photorealistic 3D Frutiger Aero PNG icons & updated panel
mkdir -p /usr/share/aero-os/icons /usr/share/aero-os/wallpapers
cp /mnt/assets/icons/*.png /usr/share/aero-os/icons/
cp /mnt/assets/icons/*.svg /usr/share/aero-os/icons/ 2>/dev/null || true
cp /mnt/assets/aero-panel.py /usr/share/aero-os/aero-panel.py
chmod +x /usr/share/aero-os/aero-panel.py

# 2. Clean stale /assets entry from fstab and add aero-os to /etc/hosts
sed -i '/\/assets/d' /etc/fstab 2>/dev/null || true
grep -q 'aero-os' /etc/hosts 2>/dev/null || echo '127.0.0.1 aero-os' >> /etc/hosts

# 3. Update Desktop .desktop icons to glossy 3D PNGs (keep real Firefox icon!)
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

# 4. Update PCManFM icon size (64px crisp) & write Full-HD Frutiger Aero wallpaper directly into desktop-items-0.conf!
WP="/usr/share/aero-os/wallpapers/wp0.jpg"
if [ ! -f "$WP" ]; then
    WP=$(ls /usr/share/aero-os/wallpapers/*.jpg | head -n 1)
fi

mkdir -p /home/aero/.config/pcmanfm/default
cat > /home/aero/.config/pcmanfm/default/pcmanfm.conf << 'PMCEOF'
[config]
quick_exec=1
[ui]
big_icon_size=64
small_icon_size=24
PMCEOF

cat > /home/aero/.config/pcmanfm/default/desktop-items-0.conf << WPEOF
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

# 5. Update .xinitrc so every future boot ALSO picks a random Full-HD Frutiger wallpaper & writes it into PCManFM config!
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
chown -R aero:aero /home/aero

# 6. Live refresh X11 desktop (NO reboot needed! Notice we DO NOT kill aero-panel before detaching so xinit stays alive!)
# Wait: xinit runs `exec python3 /usr/share/aero-os/aero-panel.py` as PID of session!
# Killing aero-panel.py would end Xorg and auto-respawn login -> startx!
# That actually cleanly restarts the entire X11 desktop with the new .xinitrc, PCManFM wallpaper, 64px 3D icons, AND new aero-panel.py in 2 seconds!
sync
echo "Restarting X11 session cleanly..."
pkill -f aero-panel.py 2>/dev/null || true
echo "PATCH_OK"
