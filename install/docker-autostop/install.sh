#!/usr/bin/env bash
# Serpantinum — Docker & libvirt on-demand + idle auto-stop
#
# What it does:
#   * docker.service no longer starts at boot; docker.socket is enabled
#     instead, so dockerd starts automatically on the first docker command.
#   * A systemd timer checks every minute: if dockerd is up but no
#     container has been running for the whole idle window, it stops
#     docker.service AND containerd.service. The next docker command
#     (or the Servers tab "Start daemon" button) brings both back —
#     dockerd starts containerd first via an ExecStartPre drop-in,
#     since dockerd uses the system containerd.
#   * Same for libvirt: libvirtd.service is disabled at boot, its
#     sockets are enabled, so opening Virt-Manager (QEMU/KVM) starts
#     libvirtd automatically. Once Virt-Manager is closed and no VM
#     is running, the timer stops libvirtd again after the idle
#     window (default 1 minute).
#
# Install (once):   sudo bash install.sh
# Idle windows:     sudo SERPANTINUM_DOCKER_IDLE_MINUTES=5 \
#                        SERPANTINUM_LIBVIRT_IDLE_MINUTES=3 bash install.sh
# Uninstall:        sudo bash install.sh --uninstall
set -euo pipefail

IDLE_MINUTES="${SERPANTINUM_DOCKER_IDLE_MINUTES:-10}"
LIBVIRT_IDLE_MINUTES="${SERPANTINUM_LIBVIRT_IDLE_MINUTES:-1}"
LIB_DIR=/usr/local/lib/serpantinum
DROPIN=/etc/systemd/system/docker.service.d/zz-serpantinum-containerd.conf
ENV_FILE=/etc/default/serpantinum-docker-idle
SVC=/etc/systemd/system/serpantinum-docker-idle-stop.service
TIMER=/etc/systemd/system/serpantinum-docker-idle-stop.timer
SCRIPT="$LIB_DIR/docker-idle-stop.sh"
LIBVIRT_ENV_FILE=/etc/default/serpantinum-libvirt-idle
LIBVIRT_SVC=/etc/systemd/system/serpantinum-libvirt-idle-stop.service
LIBVIRT_TIMER=/etc/systemd/system/serpantinum-libvirt-idle-stop.timer
LIBVIRT_SCRIPT="$LIB_DIR/libvirt-idle-stop.sh"
LIBVIRT_SOCKETS="libvirtd.socket libvirtd-ro.socket libvirtd-admin.socket virtlockd.socket virtlockd-admin.socket virtlogd.socket virtlogd-admin.socket"

uninstall() {
    systemctl disable --now serpantinum-docker-idle-stop.timer docker.socket 2>/dev/null || true
    systemctl stop serpantinum-docker-idle-stop.service 2>/dev/null || true
    systemctl disable --now serpantinum-libvirt-idle-stop.timer $LIBVIRT_SOCKETS 2>/dev/null || true
    systemctl stop serpantinum-libvirt-idle-stop.service 2>/dev/null || true
    rm -f "$SCRIPT" "$DROPIN" "$ENV_FILE" "$SVC" "$TIMER" /run/serpantinum-docker-idle.state \
          "$LIBVIRT_SCRIPT" "$LIBVIRT_ENV_FILE" "$LIBVIRT_SVC" "$LIBVIRT_TIMER" /run/serpantinum-libvirt-idle.state
    systemctl daemon-reload
    systemctl enable docker.service
    systemctl start docker.service containerd.service
    systemctl enable libvirtd.service
    systemctl start libvirtd.service
    echo "Uninstalled. docker.service and libvirtd.service are enabled at boot again."
}

if [ "${1:-}" = "--uninstall" ]; then
    uninstall
    exit 0
fi

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo:  sudo bash $0"; exit 1; }

mkdir -p "$LIB_DIR" /etc/systemd/system/docker.service.d

cat > "$SCRIPT" <<'EOS'
#!/usr/bin/env bash
# Stop dockerd + containerd once they have been up with no running
# containers for the whole idle window. Socket activation (or the
# Servers tab "Start daemon" button) brings them back on demand.
STATE=/run/serpantinum-docker-idle.state
THRESHOLD=$(( ${SERPANTINUM_DOCKER_IDLE_MINUTES:-10} * 60 ))

# Not running -> nothing to do (and never touch the docker CLI here,
# it would wake the daemon via the socket).
systemctl is-active --quiet docker.service || { rm -f "$STATE"; exit 0; }

running=$(docker ps -q 2>/dev/null | wc -l)
[ "$running" -gt 0 ] && { rm -f "$STATE"; exit 0; }

now=$(date +%s)
if [ ! -f "$STATE" ]; then
    echo "$now" > "$STATE"
    exit 0
fi
since=$(cat "$STATE" 2>/dev/null || echo "$now")
case "$since" in (*[!0-9-]*) since="$now" ;; esac

if [ $((now - since)) -ge "$THRESHOLD" ]; then
    systemctl stop docker.service
    systemctl stop containerd.service
    rm -f "$STATE"
fi
EOS
chmod +x "$SCRIPT"

# Preserve an existing idle window (e.g. tuned later via sed in
# /etc/default/...) unless one was given explicitly this run.
if [ -z "${SERPANTINUM_DOCKER_IDLE_MINUTES:-}" ] && [ -f "$ENV_FILE" ]; then
    existing=$(sed -n 's/^SERPANTINUM_DOCKER_IDLE_MINUTES=//p' "$ENV_FILE" | tail -1)
    [ -n "$existing" ] && IDLE_MINUTES="$existing"
else
    printf 'SERPANTINUM_DOCKER_IDLE_MINUTES=%s\n' "$IDLE_MINUTES" > "$ENV_FILE"
fi

# dockerd on this distro uses the system containerd — make sure it is
# up before dockerd starts (also covers socket-activated starts), and
# stop it again when dockerd stops so it never lingers on its own.
# --no-block: queued stop jobs must not stall ExecStopPost past the
# unit's stop timeout (that marked docker.service "failed").
cat > "$DROPIN" <<'EOF'
[Service]
ExecStartPre=-/usr/bin/systemctl start containerd.service
ExecStopPost=-/usr/bin/systemctl stop --no-block containerd.service
EOF

cat > "$SVC" <<'EOF'
[Unit]
Description=Serpantinum: stop idle Docker daemon and containerd
After=docker.service containerd.service

[Service]
Type=oneshot
EnvironmentFile=-/etc/default/serpantinum-docker-idle
ExecStart=/usr/local/lib/serpantinum/docker-idle-stop.sh
EOF

cat > "$TIMER" <<'EOF'
[Unit]
Description=Check Docker daemon idleness every minute

[Timer]
OnBootSec=2min
OnUnitActiveSec=1min
AccuracySec=15s
Unit=serpantinum-docker-idle-stop.service

[Install]
WantedBy=timers.target
EOF

cat > "$LIBVIRT_SCRIPT" <<'EOS'
#!/usr/bin/env bash
# Stop libvirtd once Virt-Manager is closed and no VM is running for
# the whole idle window. Its sockets stay enabled, so reopening
# Virt-Manager (or any virsh/libvirt client) wakes it again.
STATE=/run/serpantinum-libvirt-idle.state
THRESHOLD=$(( ${SERPANTINUM_LIBVIRT_IDLE_MINUTES:-1} * 60 ))

# Not running -> nothing to do (and never touch virsh here first,
# it would wake the daemon via the socket).
systemctl is-active --quiet libvirtd.service || { rm -f "$STATE"; exit 0; }

# Virt-Manager still open -> keep the daemon up for it.
pgrep -x virt-manager >/dev/null && { rm -f "$STATE"; exit 0; }

running=$(virsh -c qemu:///system list --state-running --name 2>/dev/null | wc -l)
[ "$running" -gt 0 ] && { rm -f "$STATE"; exit 0; }

now=$(date +%s)
if [ ! -f "$STATE" ]; then
    echo "$now" > "$STATE"
    exit 0
fi
since=$(cat "$STATE" 2>/dev/null || echo "$now")
case "$since" in (*[!0-9-]*) since="$now" ;; esac

if [ $((now - since)) -ge "$THRESHOLD" ]; then
    systemctl stop libvirtd.service
    systemctl stop virtlockd.service virtlogd.service 2>/dev/null || true
    rm -f "$STATE"
fi
EOS
chmod +x "$LIBVIRT_SCRIPT"

# Same preservation rule as the docker idle window above.
if [ -z "${SERPANTINUM_LIBVIRT_IDLE_MINUTES:-}" ] && [ -f "$LIBVIRT_ENV_FILE" ]; then
    existing=$(sed -n 's/^SERPANTINUM_LIBVIRT_IDLE_MINUTES=//p' "$LIBVIRT_ENV_FILE" | tail -1)
    [ -n "$existing" ] && LIBVIRT_IDLE_MINUTES="$existing"
else
    printf 'SERPANTINUM_LIBVIRT_IDLE_MINUTES=%s\n' "$LIBVIRT_IDLE_MINUTES" > "$LIBVIRT_ENV_FILE"
fi

cat > "$LIBVIRT_SVC" <<'EOF'
[Unit]
Description=Serpantinum: stop idle libvirtd (no Virt-Manager, no running VMs)
After=libvirtd.service

[Service]
Type=oneshot
EnvironmentFile=-/etc/default/serpantinum-libvirt-idle
ExecStart=/usr/local/lib/serpantinum/libvirt-idle-stop.sh
EOF

cat > "$LIBVIRT_TIMER" <<'EOF'
[Unit]
Description=Check libvirtd idleness every minute

[Timer]
OnBootSec=2min
OnUnitActiveSec=1min
AccuracySec=15s
Unit=serpantinum-libvirt-idle-stop.service

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl disable docker.service
systemctl enable docker.socket
systemctl enable --now serpantinum-docker-idle-stop.timer
# libvirt: service off at boot, sockets on — Virt-Manager wakes it.
systemctl disable libvirtd.service
systemctl enable --now $LIBVIRT_SOCKETS
systemctl enable --now serpantinum-libvirt-idle-stop.timer

# Go idle immediately if the daemon is up with no running containers.
# (Check is-active first — a bare `docker ps` would wake a stopped
# daemon via the socket only to stop it again.)
if systemctl is-active --quiet docker.service && [ -z "$(docker ps -q 2>/dev/null)" ]; then
    systemctl stop docker.service || true
    systemctl stop containerd.service || true
fi

echo "Done."
echo "  dockerd+containerd now start on first use (docker.socket)"
echo "  and stop after ${IDLE_MINUTES} min with no running containers."
echo "  Check:  systemctl is-active docker.service containerd.service"
echo "  Wake:   docker ps   (or Servers tab -> Start daemon)"
echo "  libvirtd now starts when Virt-Manager connects (libvirtd.socket)"
echo "  and stops ${LIBVIRT_IDLE_MINUTES} min after Virt-Manager is closed"
echo "  with no VM running."
echo "  Check:  systemctl is-active libvirtd.service"
