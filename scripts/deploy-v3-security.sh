#!/bin/sh
set -e

echo "============================================================"
echo "  AERO-OS HD v3.0 — Güvenlik Sertleştirme + AERO Antivirüs"
echo "============================================================"

# 1. Install nftables firewall (default-deny inbound!)
echo "[1/7] nftables güvenlik duvarı kuruluyor..."
apk add --no-cache nftables

# 2. Copy all 7 .ar sources, 7 LLVM ELF .o objects, hardened runtime & 3D shield icon
echo "[2/7] 7 native .ar kaynak kodu, LLVM .o ve 3D Kalkan ikonu kopyalanıyor..."
mkdir -p /usr/src/aero-os /usr/share/aero-os/icons /etc/aero-os /usr/local/sbin
cp /mnt/assets/native/*.ar /usr/src/aero-os/
cp /mnt/assets/native/*.o /usr/src/aero-os/
cp /mnt/assets/native/aero_linux_rt.c /usr/src/aero-os/
cp /mnt/assets/icons/shield.png /usr/share/aero-os/icons/shield.png
chown -R root:root /usr/src/aero-os /usr/share/aero-os
chmod 644 /usr/src/aero-os/* 2>/dev/null || true

# 3. Link all 7 native x86_64 ELF executables (with -lX11 -lm for EWMH + Shannon Entropy!)
echo "[3/7] 7 native AERO ELF uygulaması bağlanıyor (aero-av dahil)..."
CFLAGS=$(pkg-config --cflags gtk+-3.0)
LIBS="$(pkg-config --libs gtk+-3.0) -lX11 -lm"

gcc -O2 -fPIC -c /usr/src/aero-os/aero_linux_rt.c $CFLAGS -o /usr/src/aero-os/aero_linux_rt.o
for app in aero-av aero-panel aero-login aero-wizard aero-bios aero-studio aero-bsod; do
    gcc -O2 /usr/src/aero-os/${app}.o /usr/src/aero-os/aero_linux_rt.o $LIBS -o /usr/bin/${app}
    chown root:root /usr/bin/${app}
    chmod 755 /usr/bin/${app}
done
ln -sf /usr/bin/aero-bsod /usr/local/bin/aero-bsod

# 4. Exclude .av-win from light GTK3 glass CSS & add Desktop shortcut for AERO Antivirüs
echo "[4/7] AERO Antivirüs masaüstü kısayolu ve tema uyumu ayarlanıyor..."
sed -i 's/:not(.studio-win)/:not(.studio-win):not(.av-win)/g' /home/aero/.config/gtk-3.0/gtk.css 2>/dev/null || true

cat > /home/aero/Desktop/AEROAntivirus.desktop << 'DEOF'
[Desktop Entry]
Type=Application
Name=AERO Antivirüs
Exec=/usr/bin/aero-av
Icon=/usr/share/aero-os/icons/shield.png
Terminal=false
DEOF
chmod +x /home/aero/Desktop/AEROAntivirus.desktop
chown aero:aero /home/aero/Desktop/AEROAntivirus.desktop

# 5. Apply Kernel Sysctl Hardening + nftables Default-Deny Inbound Firewall!
echo "[5/7] Çekirdek sertleştirme (ASLR, kptr, ptrace, syncookies) + nftables güvenlik duvarı..."
mkdir -p /etc/sysctl.d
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
sysctl -p /etc/sysctl.d/99-aero-hardening.conf 2>/dev/null || true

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
    chain forward {
        type filter hook forward priority 0; policy drop;
    }
    chain output {
        type filter hook output priority 0; policy accept;
    }
}
NFTEOF
chmod 600 /etc/nftables.nft
nft -f /etc/nftables.nft 2>/dev/null || true
rc-update add nftables boot 2>/dev/null || true

# 6. Least-Privilege `doas.conf` + Hardened root-owned `aero-sys-helper` + X11 VT-Switch Lock!
echo "[6/7] En az yetki (doas), X11 kilit koruması (DontVTSwitch/DontZap) ve bütünlük manifesti..."
cat > /usr/local/sbin/aero-sys-helper << 'HLP'
#!/bin/sh
set -e
case "$1" in
    set-timeout)
        SEC="$2"
        case "$SEC" in
            ''|*[!0-9]*) exit 1 ;;
        esac
        if [ "$SEC" -lt 1 ] || [ "$SEC" -gt 30 ]; then exit 1; fi
        VAL=$((SEC * 10))
        sed -i "s/^TIMEOUT .*/TIMEOUT ${VAL}/" /boot/extlinux.conf
        ;;
    set-aero-pw)
        IFS= read -r NEWPW
        if [ -z "$NEWPW" ]; then exit 1; fi
        printf 'aero:%s\n' "$NEWPW" | chpasswd
        ;;
    *)
        exit 1
        ;;
esac
HLP
chown root:root /usr/local/sbin/aero-sys-helper
chmod 755 /usr/local/sbin/aero-sys-helper

cat > /etc/doas.d/doas.conf << 'DOASEOF'
permit nopass aero as root cmd /sbin/reboot
permit nopass aero as root cmd /sbin/poweroff
permit nopass aero as root cmd /usr/local/sbin/aero-sys-helper
permit persist :wheel
DOASEOF
chown root:root /etc/doas.d/doas.conf
chmod 600 /etc/doas.d/doas.conf

# Block Ctrl+Alt+F2 VT switching and Ctrl+Alt+Backspace Xorg kill so attackers CANNOT bypass aero-login!
mkdir -p /etc/X11/xorg.conf.d
cat > /etc/X11/xorg.conf.d/10-security.conf << 'XSECEOF'
Section "ServerFlags"
    Option "DontVTSwitch" "true"
    Option "DontZap" "true"
EndSection
XSECEOF
chmod 644 /etc/X11/xorg.conf.d/10-security.conf

# Lock root password (disables weak root:aero login on virtual consoles!) & remove unused tty2..tty6 gettys
passwd -l root 2>/dev/null || true
sed -i '/^tty[2-6]::/d' /etc/inittab

# Harden /usr/local/bin/aero compiler permissions
chown root:root /usr/local/bin/aero 2>/dev/null || true
chmod 755 /usr/local/bin/aero 2>/dev/null || true

# 7. Generate Cryptographic SHA-256 Integrity Manifest of all OS binaries!
echo "[7/7] Sistem binary SHA-256 bütünlük manifesti oluşturuluyor (/etc/aero-os/integrity.sha256)..."
sha256sum \
    /usr/bin/aero-av \
    /usr/bin/aero-panel \
    /usr/bin/aero-login \
    /usr/bin/aero-wizard \
    /usr/bin/aero-bios \
    /usr/bin/aero-studio \
    /usr/bin/aero-bsod \
    /usr/local/sbin/aero-sys-helper \
    > /etc/aero-os/integrity.sha256
chown root:root /etc/aero-os/integrity.sha256
chmod 644 /etc/aero-os/integrity.sha256

echo "=== VERIFYING BINARY & AV ENGINE ==="
file /usr/bin/aero-av /usr/bin/aero-panel /usr/bin/aero-login
nft list ruleset | head -n 12
sync
echo "AERO_V3_SECURITY_OK"
# Cleanly restart X11 session into hardened Xorg (DontVTSwitch) + new aero-panel with AERO Antivirüs!
pkill -x aero-panel 2>/dev/null || true
