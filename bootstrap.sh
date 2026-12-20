#!/bin/bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive
trap 'echo "Bootstrap failed at line $LINENO" >&2' ERR

DATA_DIR=/opt/minecraft
JAR_SHA1=64bb6d763bed0a9f1d632ec347938594144943ed
JAR_URL="https://piston-data.mojang.com/v1/objects/$JAR_SHA1/server.jar"

MEM_KB=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
(( MEM_KB >= 2621440 )) || { echo 'Not enough RAM. Use t3.medium or larger.' >&2; exit 1; }
HEAP_MB=$(( MEM_KB / 1024 * 3 / 4 ))

ROOT_SOURCE=$(readlink -f "$(findmnt -n -o SOURCE /)")
ROOT_DISK=$(lsblk -snrpo PATH,TYPE "$ROOT_SOURCE" | awk '$2 == "disk" {print $1}')
[[ -b "$ROOT_DISK" ]] || { echo 'Cannot identify the root disk.' >&2; exit 1; }

DISK=''
for ((i=0; i<120; i++)); do
    mapfile -t CANDIDATES < <(
        while read -r dev type; do
            [[ "$type" == disk && "$dev" != "$ROOT_DISK" ]] || continue
            model=$(cat "/sys/class/block/$(basename "$dev")/device/model" 2>/dev/null | xargs || true)
            [[ "$model" == 'Amazon Elastic Block Store' ]] && printf '%s\n' "$dev"
        done < <(lsblk -dnro PATH,TYPE)
    )
    if (( ${#CANDIDATES[@]} > 1 )); then
        echo 'More than one additional EBS disk found; refusing to choose.' >&2
        exit 1
    fi
    if (( ${#CANDIDATES[@]} == 1 )); then
        DISK=${CANDIDATES[0]}
        break
    fi
    sleep 5
done

[[ -b "$DISK" && "$DISK" != "$ROOT_DISK" ]] || { echo 'Additional EBS disk not found.' >&2; exit 1; }
echo "Minecraft data disk: $DISK"

[[ $(lsblk -nr -o TYPE "$DISK" | wc -l) -eq 1 ]] || { echo 'Unexpected partitions or child devices.' >&2; exit 1; }

if findmnt -rn -S "$DISK" >/dev/null && ! mountpoint -q "$DATA_DIR"; then
    echo 'EBS disk is mounted elsewhere.' >&2
    exit 1
fi

FSTYPE=$(blkid -p -s TYPE -o value "$DISK" || true)

if [[ -z "$FSTYPE" ]]; then
    SIGNATURES=$(wipefs --no-act --noheadings "$DISK")
    [[ -z "$SIGNATURES" ]] || { echo 'Existing disk signature found; refusing to format.' >&2; exit 1; }
    mkfs.ext4 "$DISK"
elif [[ "$FSTYPE" != ext4 ]]; then
    echo 'Unsupported filesystem; refusing to format.' >&2
    exit 1
fi

UUID=$(blkid -s UUID -o value "$DISK")
mkdir -p "$DATA_DIR"

if ! mountpoint -q "$DATA_DIR"; then
    [[ -z $(ls -A "$DATA_DIR") ]] || { echo 'Minecraft directory already contains files; refusing to hide them.' >&2; exit 1; }
fi

FSTAB_SOURCE=$(awk -v dir="$DATA_DIR" '$2 == dir {print $1}' /etc/fstab)

if [[ -z "$FSTAB_SOURCE" ]]; then
    printf 'UUID=%s %s ext4 defaults,nofail 0 2\n' "$UUID" "$DATA_DIR" >> /etc/fstab
elif [[ "$FSTAB_SOURCE" != "UUID=$UUID" ]]; then
    echo 'A different disk is configured at the mount point.' >&2
    exit 1
fi

mountpoint -q "$DATA_DIR" || mount "$DATA_DIR"
[[ $(findmnt -rn -o UUID --mountpoint "$DATA_DIR") == "$UUID" ]] || { echo 'Wrong disk mounted.' >&2; exit 1; }

apt-get -o Acquire::Retries=8 update
apt-get -o Acquire::Retries=8 install -y openjdk-21-jre-headless curl ca-certificates

id minecraft >/dev/null 2>&1 || useradd --system --user-group --home-dir "$DATA_DIR" --shell /usr/sbin/nologin minecraft

if [[ ! -f "$DATA_DIR/server.jar" ]]; then
    TMP=$(mktemp)
    trap 'rm -f -- "$TMP"' EXIT
    curl -fL --retry 5 --connect-timeout 15 "$JAR_URL" -o "$TMP"
    printf '%s  %s\n' "$JAR_SHA1" "$TMP" | sha1sum -c -
    install -m 0644 "$TMP" "$DATA_DIR/server.jar"
else
    printf '%s  %s\n' "$JAR_SHA1" "$DATA_DIR/server.jar" | sha1sum -c -
fi

[[ -f "$DATA_DIR/eula.txt" ]] || printf 'eula=true\n' > "$DATA_DIR/eula.txt"

chown -R minecraft:minecraft "$DATA_DIR"

cat > /etc/systemd/system/minecraft.service <<SERVICE
[Unit]
Description=Minecraft Server
Wants=network-online.target
After=network-online.target
RequiresMountsFor=$DATA_DIR
ConditionPathIsMountPoint=$DATA_DIR

[Service]
User=minecraft
Group=minecraft
WorkingDirectory=$DATA_DIR
ExecStart=/usr/bin/java -Xms1G -Xmx${HEAP_MB}M -jar server.jar nogui
Restart=on-failure
RestartSec=10
TimeoutStopSec=120

[Install]
WantedBy=multi-user.target
SERVICE

systemctl daemon-reload
systemctl enable --now minecraft.service