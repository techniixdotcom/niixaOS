#!/usr/bin/env bash

set -Eeuo pipefail

IMAGE=docker.io/archlinux/archlinux:latest
LOCAL_IMAGE=niix-builder:latest
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MIN_FREE_GB=${NIIX_MIN_FREE_GB:-30}

[[ "$(uname -m)" == x86_64 ]] || {
    echo "ERROR: build on an x86_64 machine." >&2
    exit 1
}
[[ $EUID -eq 0 ]] || exec sudo -E bash "$0" "$@"

# Menu
newest_iso() { find "$HERE/out" -maxdepth 1 -name 'niixaos-*.iso' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2-; }
size_of() { du -sh "$1" 2>/dev/null | cut -f1; }
pause() {
    echo
    read -rp "Press Enter to go back to the menu " _ || exit 0
}
confirm() {
    local a
    read -rp "$1 [y/N] " a || return 1
    [[ "${a,,}" == y || "${a,,}" == yes ]]
}

AFTER_BUILD=""
menu() {
    local choice iso pink=$'\033[1;38;5;205m' dim=$'\033[2m' off=$'\033[0m'
    while true; do
        iso=$(newest_iso)
        clear 2>/dev/null || true
        printf '%s  niixaOS build%s\n\n' "$pink" "$off"
        if [[ -n "$iso" ]]; then
            printf '%s  Newest ISO: %s (%s, %s)%s\n\n' "$dim" "$(basename "$iso")" "$(size_of "$iso")" \
                "$(date -r "$iso" '+%d.%m.%Y %H:%M')" "$off"
        else
            printf '%s  No ISO built yet.%s\n\n' "$dim" "$off"
        fi
        cat <<EOF
  1) Build the ISO
  2) Build the ISO, then test it in virtual machines
  3) Build the ISO for a GitHub release (also split into parts under 2 GiB)

  4) Test the newest ISO in virtual machines: all (install, upgrade, portable)
  5) Test: install on a whole drive only
  6) Test: install, then upgrade
  7) Test: portable USB install only

  8) Check the newest ISO against its checksum
  9) Show the errors of the last build

 10) Delete old ISOs, logs and test drives (keeps the newest ISO)
 11) Delete the package cache ($(size_of "$HERE/cache"); the next build downloads everything again)

  0) Quit
EOF
        echo
        read -rp "Choose a number: " choice || exit 0
        case "$choice" in
            1)
                MENU_ARGS=()
                return
                ;;
            2)
                MENU_ARGS=()
                AFTER_BUILD=all
                return
                ;;
            3)
                MENU_ARGS=(--split)
                return
                ;;
            4 | 5 | 6 | 7)
                [[ -n "$iso" ]] || {
                    echo "No ISO yet - build one first (1)."
                    pause
                    continue
                }
                case "$choice" in 4) t=all ;; 5) t=singleboot ;; 6) t=upgrade ;; 7) t=portable ;; esac
                bash "$HERE/build/test-iso.sh" "$iso" "$t" || true
                pause
                ;;
            8)
                if [[ -z "$iso" ]]; then
                    echo "No ISO yet."
                elif [[ -f "$iso.sha256" ]]; then
                    echo "Checking $(basename "$iso") (takes a minute)..."
                    (cd "$(dirname "$iso")" && sha256sum -c "$(basename "$iso").sha256") || echo "The ISO does NOT match its checksum - build it again."
                else
                    echo "No $(basename "$iso").sha256 next to it."
                fi
                pause
                ;;
            9)
                local errlog
                errlog=$(find "$HERE/out" -maxdepth 1 -name 'build-*.errors.log' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n 1 | cut -d' ' -f2-)
                if [[ -z "$errlog" ]]; then
                    echo "No build log yet."
                elif [[ ! -s "$errlog" ]]; then
                    echo "The last build ($(basename "$errlog" .errors.log)) had no lines that look like errors."
                else
                    echo "The last 40 lines that look like errors ($(wc -l <"$errlog") in all, $(basename "$errlog")):"
                    echo
                    tail -n 40 "$errlog"
                fi
                pause
                ;;
            10)
                if confirm "Delete every ISO except the newest, all build logs but the last, and out/vmtest?"; then
                    find "$HERE/out" -maxdepth 1 -name 'niixaos-*.iso*' ! -name "$(basename "${iso:-none}")" ! -name "$(basename "${iso:-none}").sha256" -delete
                    find "$HERE/out" -maxdepth 1 -name 'build-*.log' ! -name 'build-latest.log' -printf '%T@ %p\n' | sort -rn \
                        | tail -n +3 | cut -d' ' -f2- | xargs -r rm -f
                    rm -rf "$HERE/out/vmtest" "$HERE/out/release"
                    echo "Done."
                fi
                pause
                ;;
            11)
                if confirm "Delete the package cache ($(size_of "$HERE/cache"))?"; then
                    find "$HERE/cache" -mindepth 1 -delete && echo "Done."
                fi
                pause
                ;;
            0 | q | Q) exit 0 ;;
            *)
                echo "Pick a number from the list."
                sleep 1
                ;;
        esac
    done
}

mkdir -p "$HERE/out" "$HERE/cache"
MENU_ARGS=("$@")
if (($# == 0)) && [[ -t 0 && -t 1 ]]; then
    menu
fi
[[ "${MENU_ARGS[0]:-}" == --build ]] && MENU_ARGS=("${MENU_ARGS[@]:1}")
set -- "${MENU_ARGS[@]}"

mkdir -p "$HERE/out" "$HERE/cache"

# New build starts clean
find "$HERE/out" -maxdepth 1 \( -name 'niixaos-*.iso' -o -name 'niixaos-*.iso.sha256' \
    -o -name 'build-*.log' \) -delete
rm -rf "$HERE/out/release"
STAMP=$(date +%Y%m%d-%H%M%S)
LOG=$HERE/out/build-$STAMP.log
ERRLOG=$HERE/out/build-$STAMP.errors.log
STEPFILE=$(mktemp)
: >"$LOG"
: >"$ERRLOG"
ln -sfn "$(basename "$LOG")" "$HERE/out/build-latest.log"
trap 'rm -f "$STEPFILE"' EXIT

if [[ -t 1 ]]; then
    C_ERR=$'\033[1;38;5;203m'
    C_WARN=$'\033[38;5;215m'
    C_STEP=$'\033[1;38;5;205m'
    C_OK=$'\033[38;5;118m'
    C_DIM=$'\033[2m'
    C_OFF=$'\033[0m'
else
    C_ERR=""
    C_WARN=""
    C_STEP=""
    C_OK=""
    C_DIM=""
    C_OFF=""
fi

ERR_RE='(^|[^a-z_-])(error|fatal|failed|failure|cannot|could not|unable to|no such host|timed out|timeout|permission denied|not found|corrupted|invalid)([^a-z_]|$)'
ANSI_RE=$'\033''\[[0-9;?]*[A-Za-z]'
NOISE_RE='(-werror|error\.(h|c|o)|errors=|0 errors|error_|_error|warning: )'

# Known noise
HARMLESS_RE='^wrap [^ ]+\.wrap +type [a-z]+ not found: |^libfakeroot internal error: payload not recognized|^(-- |  could not find a configuration file|  +the following configuration files were considered)|\.install: line [0-9]+: grep: command not found|failed to resolve specifier: uninitialized /etc/|snapper snapshots skipped'

logfilter() {
    local line plain lower step
    exec 3>>"$LOG" 4>>"$ERRLOG"
    while IFS= read -r line || [[ -n "$line" ]]; do
        line=${line//$'\r'/}
        plain=$line
        while [[ "$plain" =~ $ANSI_RE ]]; do plain=${plain/"${BASH_REMATCH[0]}"/}; done
        printf '[%(%H:%M:%S)T] %s\n' -1 "$plain" >&3
        lower=${plain,,}
        if [[ "$plain" =~ ^==\>\ \[[0-9]+/[0-9]+\] ]]; then
            printf '%s\n' "$plain" >"$STEPFILE"
            printf '%s%s%s\n' "$C_STEP" "$plain" "$C_OFF"
        elif [[ "$lower" =~ $HARMLESS_RE ]]; then
            printf '%s%s%s\n' "$C_DIM" "$plain" "$C_OFF"
        elif [[ "$lower" =~ $ERR_RE && ! "$lower" =~ $NOISE_RE ]]; then
            step=$(cat "$STEPFILE" 2>/dev/null)
            printf '[%(%H:%M:%S)T] %s | %s\n' -1 "${step:-==> setup}" "$plain" >&4
            printf '%s%s%s\n' "$C_ERR" "$plain" "$C_OFF"
        elif [[ "$lower" == warning:* || "$lower" == *" ! "* || "$lower" == "  !"* ]]; then
            printf '%s%s%s\n' "$C_WARN" "$plain" "$C_OFF"
        else
            printf '%s\n' "$line"
        fi
    done
}

run() {
    "$@" 2>&1 | logfilter
    return "${PIPESTATUS[0]}"
}

say() { printf '==> %s\n' "$*" | logfilter; }
hstep() {
    printf '==> [host] %s\n' "$*" >"$STEPFILE"
    printf '\n%s==> %s%s\n' "$C_STEP" "$*" "$C_OFF"
    printf '[%(%H:%M:%S)T] ==> [host] %s\n' -1 "$*" >>"$LOG"
}

# Build runs as root
give_back_out() {
    [[ -n "${SUDO_UID:-}" ]] && chown -R "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$HERE/out"
    return 0
}

failed() {
    local step n
    step=$(cat "$STEPFILE" 2>/dev/null)
    n=$(wc -l <"$ERRLOG")
    {
        printf '\n%s==================== BUILD FAILED ====================%s\n' "$C_ERR" "$C_OFF"
        printf '%sWhat:%s %s\n' "$C_ERR" "$C_OFF" "$1"
        [[ -n "$step" ]] && printf '%sStep:%s %s\n' "$C_ERR" "$C_OFF" "${step#==> }"
        if ((n)); then
            printf '\nThe last of %d lines that look like errors:\n' "$n"
            tail -n 15 "$ERRLOG" | sed "s/^/  /"
        fi
        printf '\n%sFull log:%s    %s\n' "$C_DIM" "$C_OFF" "$LOG"
        printf '%sErrors only:%s %s\n' "$C_DIM" "$C_OFF" "$ERRLOG"
        printf 'Search the full log with:  grep -n -i -B5 "error" %s\n' "${LOG#"$PWD"/}"
    } | tee -a "$LOG" >&2
    stop_container
    give_back_out
    exit 1
}

CNAME="niixaos-build-$$"
stop_container() {
    [[ -n "${engine:-}" ]] || return 0
    "$engine" container exists "$CNAME" &>/dev/null || [[ "$engine" == docker ]] || return 0
    "$engine" kill "$CNAME" &>/dev/null || true
    "$engine" rm -f "$CNAME" &>/dev/null || true
    return 0
}
trap 'failed "build.sh stopped at line $LINENO: $BASH_COMMAND"' ERR
trap 'trap - INT; echo; stop_container; failed "interrupted (Ctrl+C)"' INT TERM

hstep "Checking this machine"
{
    echo "build.sh started $(date)"
    echo "host: $(
        . /etc/os-release 2>/dev/null
        echo "${PRETTY_NAME:-unknown}"
    ), kernel $(uname -r)"
    echo "cpu: $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs)"
    echo "free space: $(df -h --output=avail "$HERE" | tail -1 | xargs), args: ${*:-none}"
} | logfilter

own_subvolume() {
    local dir=$1 new
    [[ "$(stat -f -c %T "$HERE" 2>/dev/null)" == btrfs ]] && command -v btrfs >/dev/null || {
        mkdir -p "$dir"
        return 0
    }
    [[ -d "$dir" && "$(stat -c %i "$dir")" == 256 ]] && return 0
    new=$dir.niix-subvolume
    rm -rf "$new"
    btrfs subvolume create "$new" >/dev/null 2>&1 || {
        mkdir -p "$dir"
        return 0
    }
    if [[ -d "$dir" ]]; then
        if [[ "${dir##*/}" != work ]]; then
            cp -a --reflink=always "$dir/." "$new/" 2>/dev/null || cp -a "$dir/." "$new/" \
                || {
                    btrfs subvolume delete "$new" >/dev/null 2>&1
                    return 0
                }
        fi
        rm -rf "$dir"
    fi
    mv "$new" "$dir"
    [[ -n "${SUDO_UID:-}" ]] && chown "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$dir"
    return 0
}
for d in out cache work; do own_subvolume "$HERE/$d"; done

# Assets
for asset in pixmaps/niixarch-logo.png backgrounds/niix/niix-background.png; do
    if [[ ! -f $HERE/assets/${asset##*/} && -f /usr/share/$asset ]]; then
        install -Dm644 "/usr/share/$asset" "$HERE/assets/${asset##*/}"
    fi
done

free_gb=$(($(df -Pk "$HERE" | awk 'NR == 2 {print $4}') / 1048576))
((free_gb >= MIN_FREE_GB)) || failed "only ${free_gb} GB free here - the build needs about ${MIN_FREE_GB} GB"
getent hosts geo.mirror.pkgbuild.com >/dev/null || failed "no internet (or no DNS) - cannot look up the Arch mirrors"

if command -v podman >/dev/null; then
    engine=podman
elif command -v docker >/dev/null; then
    engine=docker
else
    say "Installing podman..."
    if command -v pacman >/dev/null; then
        run pacman -Sy --noconfirm --needed podman
    elif command -v apt-get >/dev/null; then
        run apt-get update && run apt-get install -y podman
    elif command -v dnf >/dev/null; then
        run dnf install -y podman
    elif command -v zypper >/dev/null; then
        run zypper --non-interactive install podman
    else failed "no podman or docker, and no known package manager to install podman"; fi
    engine=podman
fi
say "Container engine: $engine ($("$engine" --version 2>/dev/null | head -1))"

# shellcheck disable=SC2069
podman_btrfs() { STORAGE_DRIVER=btrfs podman info 2>&1 >/dev/null; }
OWN_STORE=$HERE/cache/podman-storage.conf
# shellcheck disable=SC2069
podman_own_store() {
    local conf=$OWN_STORE
    mkdir -p "$HERE/cache"
    printf '[storage]\ndriver = "btrfs"\ngraphroot = "/var/lib/containers/storage-niix-btrfs"\nrunroot = "/run/containers/storage-niix-btrfs"\n' >"$conf"
    CONTAINERS_STORAGE_CONF=$conf podman info 2>&1 >/dev/null
}
if [[ "$engine" == podman ]] && ! podman info >/dev/null 2>&1; then
    store=/var/lib/containers/storage
    if why=$(podman_btrfs); then
        export STORAGE_DRIVER=btrfs
        say "Podman's default storage does not work on this drive - using its Btrfs storage"
    elif [[ -d "$store" ]] && ! find "$store" -path '*-images/images.json' -size +2c 2>/dev/null | grep . >/dev/null \
        && mv "$store" "$store.niix-old-$(date +%Y%m%d-%H%M%S)" && why=$(podman_btrfs); then
        export STORAGE_DRIVER=btrfs
        say "Moved podman's unused storage aside - using its Btrfs storage"
    elif why=$(podman_own_store); then
        export CONTAINERS_STORAGE_CONF=$OWN_STORE
        say "Podman's own storage does not work right now - using a separate Btrfs storage for this build"
    elif [[ ! -d /usr/lib/modules/$(uname -r) ]]; then
        failed "the kernel was updated since this PC was started ($(uname -r) is running, its modules are gone), so containers cannot start - restart the PC and build again"
    else
        failed "podman does not work on this machine, neither with its default nor its Btrfs storage: $(grep -i error <<<"$why" | grep -vm1 'overwritten by graph driver' || echo "${why:0:300}")"
    fi
fi

tz=$(timedatectl show -p Timezone --value 2>/dev/null || readlink /etc/localtime | sed 's|.*/zoneinfo/||')
NIIX_COUNTRY=$(awk -F'\t' -v tz="$tz" '$3 == tz { print $1; exit }' /usr/share/zoneinfo/zone.tab 2>/dev/null || true)
export NIIX_COUNTRY
say "Mirrors from: ${NIIX_COUNTRY:-anywhere (time zone not found)}"

# Build image
image_present() { "$engine" image inspect "$1" >/dev/null 2>&1; }

pull_image() {
    local n
    for n in 1 2 3; do
        run "$engine" pull "$IMAGE" && return 0
        ((n < 3)) && {
            say "  ! pull attempt $n failed - retrying in 10s"
            sleep 10
        }
    done
    return 1
}

make_local_image() {
    local root tmp list name
    tmp=$(mktemp -d -p "$HERE/cache" bootstrap.XXXXXX)
    root=$tmp/root
    if command -v pacstrap >/dev/null; then
        say "Making the build image with pacstrap (this machine's mirrors and keys)..."
        mkdir -p "$root" "$tmp/hooks"

        sed "/^\[options\]/a HookDir = $tmp/hooks/" /etc/pacman.conf >"$tmp/pacman.conf"
        run pacstrap -C "$tmp/pacman.conf" -c -K "$root" base || {
            rm -rf "$tmp"
            return 1
        }
    else
        say "Making the build image from Arch's bootstrap tarball..."
        list=$(curl -fsSL --retry 3 https://geo.mirror.pkgbuild.com/iso/latest/sha256sums.txt) || {
            rm -rf "$tmp"
            return 1
        }
        name=archlinux-bootstrap-x86_64.tar.zst
        run curl -fL --retry 3 -o "$tmp/$name" "https://geo.mirror.pkgbuild.com/iso/latest/$name" || {
            rm -rf "$tmp"
            return 1
        }
        (cd "$tmp" && grep " $name\$" <<<"$list" | sha256sum -c -) 2>&1 | logfilter
        ((PIPESTATUS[0] == 0)) || {
            rm -rf "$tmp"
            say "  ! bootstrap checksum mismatch"
            return 1
        }
        run tar --zstd -xpf "$tmp/$name" -C "$tmp" || {
            rm -rf "$tmp"
            return 1
        }
        mv "$tmp/root.x86_64" "$root"
    fi
    printf 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch\n' >"$root/etc/pacman.d/mirrorlist"
    tar -C "$root" -c . | "$engine" import - "$LOCAL_IMAGE" 2>&1 | logfilter
    local rc=${PIPESTATUS[1]}
    rm -rf "$tmp"
    return "$rc"
}

hstep "Getting the Arch Linux build image"
if pull_image; then
    BUILD_IMAGE=$IMAGE
elif image_present "$IMAGE"; then
    say "  ! Docker Hub unreachable - using the Arch image already on this machine (the build updates it)"
    BUILD_IMAGE=$IMAGE
elif image_present "$LOCAL_IMAGE"; then
    say "  ! Docker Hub unreachable - using the build image made here earlier (the build updates it)"
    BUILD_IMAGE=$LOCAL_IMAGE
else
    say "  ! Docker Hub unreachable - making the build image locally instead"
    make_local_image || failed "could not get an Arch Linux build image: Docker Hub is unreachable and making one locally failed"
    BUILD_IMAGE=$LOCAL_IMAGE
fi
say "Build image: $BUILD_IMAGE"

hstep "Building in the container - follow it from another terminal: tail -f out/build-latest.log"

# Build
start=$SECONDS

if ! run "$engine" run --rm --name "$CNAME" --sig-proxy=false --init \
    --privileged --network host --pids-limit -1 --ulimit nofile=1024:524288 \
    -e NIIX_IN_CONTAINER=1 -e NIIX_VERSION -e GITHUB_TOKEN -e NIIX_COUNTRY -e NIIX_LOOK \
    -v "$HERE:/build:Z" -v "$HERE/cache:/var/cache/pacman/pkg:Z" -w /build \
    "$BUILD_IMAGE" bash /build/build/in-container.sh "$@"; then
    failed "the build inside the container stopped"
fi
took=$((SECONDS - start))

give_back_out

find "$HERE/work" -mindepth 1 -delete 2>/dev/null || true
printf '\n%s==> Done in %dm %02ds%s\n' "$C_OK" $((took / 60)) $((took % 60)) "$C_OFF"
for iso in "$HERE"/out/*.iso; do [[ -f "$iso" ]] && printf '    %s\n' "$iso"; done
n=$(wc -l <"$ERRLOG")
((n == 0)) || printf '%s    %d lines looked like errors but did not stop the build - see %s%s\n' "$C_DIM" "$n" "$ERRLOG" "$C_OFF"

# After the build
if [[ -n "$AFTER_BUILD" ]]; then
    trap - ERR
    iso=$(newest_iso)
    rc=1
    [[ -n "$iso" ]] && {
        bash "$HERE/build/test-iso.sh" "$iso" "$AFTER_BUILD"
        rc=$?
    }
    give_back_out
    exit "$rc"
fi
