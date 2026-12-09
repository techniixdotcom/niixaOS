#!/usr/bin/env bash

set -Eeuo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=$REPO/work
STAGE=$WORK/profile
AIROOT=$STAGE/airootfs
LOCALREPO=$WORK/localrepo
OUT=$REPO/out
SPLIT=false
[[ "${1:-}" == --split ]] && SPLIT=true

WALLPAPER_URL="https://niixa.org/niix-background.png"
LOGO_URL="https://raw.githubusercontent.com/techniixdotcom/niixarch-install/main/niixarch-logo.png"
CACHYOS_KEY="882DCFE48E2051D48E2562ABF3B607488DB35A47"
# shellcheck disable=SC2016
CACHYOS_SERVER='https://mirror.cachyos.org/repo/$arch/$repo'
PART_SIZE=1900M

say() { printf '\033[38;5;118m  ->\033[0m %s\n' "$*"; }
note() { printf '\033[38;5;215m  !\033[0m %s\n' "$*"; }
die() {
    printf '\033[38;5;203mERROR:\033[0m %s\n' "$*" >&2
    [[ -n "$STEP_NAME" ]] && printf '\033[38;5;203mERROR:\033[0m the build failed in step [%d/%d] %s\n' "$STEP_N" "$STEP_TOTAL" "$STEP_NAME" >&2
    exit 1
}
trap 'die "line $LINENO of build/in-container.sh: $BASH_COMMAND"' ERR

# Signals
trap 'trap - INT TERM; echo "stopped" >&2; exit 130' INT TERM

# Step counter
STEP_N=0
STEP_NAME=""
STEP_TOTAL=$(grep -c '^step "' "${BASH_SOURCE[0]}" || true)
step() {
    local title=$1 start=$SECONDS took
    shift
    STEP_N=$((STEP_N + 1))
    STEP_NAME=$title
    printf '\n\033[1;38;5;205m==> [%d/%d] %s\033[0m\n' "$STEP_N" "$STEP_TOTAL" "$title"
    "$@"
    took=$((SECONDS - start))
    printf '\033[38;5;118m    done in %dm %02ds\033[0m\n' $((took / 60)) $((took % 60))
}

fix_cache() {
    find /var/cache/pacman/pkg -maxdepth 1 -type d -name 'download-*' -exec rm -rf {} + 2>/dev/null || true
    return 0
}

# Five tries for network commands
retry() {
    local n wait=15
    for n in 1 2 3 4 5; do
        fix_cache
        "$@" && return 0
        ((n < 5)) || break
        note "attempt $n of 5 failed - retrying in ${wait}s: ${*:0:6}..."
        sleep "$wait"
        wait=$((wait * 2))
    done
    return 1
}

[[ -f /run/.containerenv || -f /.dockerenv || "${NIIX_IN_CONTAINER:-}" == 1 ]] \
    || die "Run this inside the build container: sudo ./build.sh (or the GitHub workflow)."
[[ $EUID -eq 0 ]] || die "Run as root (inside the container)."

drop_cdn77() {
    local ml
    for ml in "$@"; do
        [[ -f "$ml" ]] || continue
        grep -E '^[[:space:]]*Server' "$ml" | grep -vq 'cdn77\.cachyos\.org' || continue
        sed -i -E 's|^([[:space:]]*Server[[:space:]]*=[[:space:]]*https?://cdn77\.cachyos\.org.*)|#\1|' "$ml"
    done
}

export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=30

rank_mirrors() {
    local list=/etc/pacman.d/mirrorlist
    local -a opts=(--protocol https --age 12 --fastest 10 --download-timeout 5 --save "$list")
    # shellcheck disable=SC2016
    local geo='Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch'
    if [[ -n "${NIIX_COUNTRY:-}" ]] && reflector --country "$NIIX_COUNTRY" "${opts[@]}" \
        && (($(grep -c '^Server' "$list") >= 3)); then
        say "Mirrors: the fastest in $NIIX_COUNTRY"
    elif reflector --latest 25 "${opts[@]}"; then
        say "Mirrors: the fastest of the recently synced ones${NIIX_COUNTRY:+ ($NIIX_COUNTRY has too few)}"
    else
        note "reflector failed - using the default mirrors"
    fi
    grep -qxF "$geo" "$list" || printf '%s\n' "$geo" >>"$list"
}

fetch_key() {
    local server
    for server in hkps://keyserver.ubuntu.com hkps://keys.openpgp.org; do
        "$@" --keyserver "$server" --recv-keys "${KEY:?}" && return 0
    done
    return 1
}

prepare_container() {

    /lib64/ld-linux-x86-64.so.2 --help | grep 'x86-64-v3 (supported, searched)' >/dev/null \
        || die "This CPU can't run x86-64-v3 code - build on a computer with AVX2."

    sed -i -E 's/^[[:space:]]*DownloadUser[[:space:]]*=/#&/' /etc/pacman.conf
    pacman-key --init
    pacman-key --populate archlinux
    KEY=$CACHYOS_KEY retry fetch_key pacman-key || die "Could not download CachyOS's signing key."
    pacman-key --lsign-key "$CACHYOS_KEY"
    [[ -f /etc/pacman.d/cachyos-mirrorlist ]] || printf 'Server = %s\n' "$CACHYOS_SERVER" >/etc/pacman.d/cachyos-mirrorlist
    grep -q '^\[cachyos\]' /etc/pacman.conf \
        || sed -i '/^\[core\]/i [cachyos]\nInclude = /etc/pacman.d/cachyos-mirrorlist\n' /etc/pacman.conf
    grep -q '^\[multilib\]' /etc/pacman.conf || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >>/etc/pacman.conf
    sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
    retry pacman -Syu --noconfirm --needed --overwrite /etc/pacman.d/cachyos-mirrorlist \
        archiso git base-devel sudo curl python python-pillow libarchive glib2 gtk-update-icon-cache reflector pacman-contrib \
        cachyos-keyring cachyos-mirrorlist cachyos-v3-mirrorlist cachyos-v4-mirrorlist
    pacman-key --populate cachyos
    drop_cdn77 /etc/pacman.d/cachyos-mirrorlist /etc/pacman.d/cachyos-v3-mirrorlist /etc/pacman.d/cachyos-v4-mirrorlist
    rank_mirrors

    mkdir -p "$WORK"
    find "$WORK" -mindepth 1 -delete
    mkdir -p "$WORK" "$LOCALREPO" "$OUT"
}

# Entries of a package list
list() { sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$1"; }

AUR_BASES=()
AUR_PKGS=()

declare -A AUR_OPTIONAL=() AUR_NAMES=()
AUR_DEPTH=0
read_aur_list() {
    local line
    local -a names
    local base
    while IFS= read -r line; do
        if [[ "$line" == '?'* ]]; then
            line=${line:1}
            AUR_OPTIONAL[${line%%=*}]=1
        fi
        base=${line%%=*}
        AUR_BASES+=("$base")
        if [[ "$line" == *=* ]]; then
            IFS=, read -ra names <<<"${line#*=}"
        else
            names=("$line")
        fi
        AUR_PKGS+=("${names[@]}")
        AUR_NAMES[$base]="${names[*]}"
    done < <(list "$REPO/packages/aur.txt")
}

install_aur_deps() {
    local dir=$1 f name dep
    local -a wanted=() missing=() sync=() local_files=()
    local -A own=() built=()
    local srcinfo
    srcinfo=$(sudo -u builder env -C "$dir" makepkg --printsrcinfo)
    while IFS= read -r name; do own[$name]=1; done \
        < <(awk -F' = ' '$1 == "pkgname" { print $2 }' <<<"$srcinfo")
    mapfile -t wanted < <(awk -F' = ' '
        $1 == "pkgname" { exit }
        $1 ~ /^\t(make|check)?depends(_x86_64)?$/ { print $2 }' <<<"$srcinfo" | sort -u)
    ((${#wanted[@]} > 0)) || return 0

    mapfile -t missing < <(pacman -T "${wanted[@]}" || true)
    ((${#missing[@]} > 0)) || return 0
    for f in "$LOCALREPO"/*.pkg.tar.*; do
        [[ -f "$f" && "$f" != *.sig ]] || continue
        built[$(pacman -Qqp "$f")]=$f
    done
    for dep in "${missing[@]}"; do
        name=${dep%%[<>=]*}
        if [[ -n "${own[$name]:-}" ]]; then
            continue
        elif [[ -n "${built[$name]:-}" ]]; then
            local_files+=("${built[$name]}")
        else
            sync+=("$name")
        fi
    done

    local -a repo=()
    for name in "${sync[@]}"; do

        if pacman -Sp "$name" &>/dev/null; then
            repo+=("$name")
        elif ((AUR_DEPTH < 3)) && aur_exists "$name"; then
            say "  $name is in no repository - building it from the AUR first"
            AUR_DEPTH=$((AUR_DEPTH + 1))
            build_aur_base "$name" || {
                AUR_DEPTH=$((AUR_DEPTH - 1))
                return 1
            }
            AUR_DEPTH=$((AUR_DEPTH - 1))
            for f in "$LOCALREPO"/*.pkg.tar.*; do
                [[ -f "$f" && "$f" != *.sig && "$(pacman -Qqp "$f")" == "$name" ]] && local_files+=("$f")
            done
        else
            note "$name: in no repository and not in the AUR"
            return 1
        fi
    done
    ((${#repo[@]} == 0)) || retry pacman -S --noconfirm --needed --asdeps "${repo[@]}" || return 1
    ((${#local_files[@]} == 0)) || pacman -U --noconfirm --needed --asdeps "${local_files[@]}" || return 1
}

aur_exists() { [[ -n "$(git ls-remote "https://aur.archlinux.org/$1.git" HEAD 2>/dev/null)" ]]; }

AUR_MAKEPKG_CONF=/home/builder/makepkg-niix.conf
write_aur_makepkg_conf() {
    {
        cat /etc/makepkg.conf
        cat /etc/makepkg.conf.d/*.conf 2>/dev/null
        cat <<'CONFEOF'

CFLAGS="-march=x86-64-v3 -mtune=generic -O2 -pipe -fno-plt -fexceptions -Wp,-D_FORTIFY_SOURCE=3 -Wformat -Werror=format-security -fstack-clash-protection -fcf-protection -fno-omit-frame-pointer -mno-omit-leaf-frame-pointer"
CXXFLAGS="$CFLAGS -Wp,-D_GLIBCXX_ASSERTIONS"
LTOFLAGS="-flto=auto"
RUSTFLAGS="-C opt-level=2 -C target-cpu=x86-64-v3"
CONFEOF
    } >"$AUR_MAKEPKG_CONF"
    chmod 644 "$AUR_MAKEPKG_CONF"
}

build_aur_base() {
    local pkg=$1 key
    [[ -e "/home/builder/$pkg/.niix-built" ]] && return 0
    rm -rf "/home/builder/$pkg"
    retry sudo -u builder git clone --depth 1 "https://aur.archlinux.org/$pkg.git" "/home/builder/$pkg" || return 1
    [[ -f "/home/builder/$pkg/.SRCINFO" ]] || {
        note "$pkg: not in the AUR"
        return 1
    }

    for key in $(awk '$1 == "validpgpkeys" { print $3 }' "/home/builder/$pkg/.SRCINFO"); do
        [[ "$key" =~ ^[0-9A-Fa-f]{40}$ ]] || {
            note "Unexpected signing key '$key' in $pkg"
            return 1
        }
        sudo -u builder gpg --batch --list-keys "$key" &>/dev/null \
            || KEY=$key retry fetch_key sudo -u builder gpg --batch || {
            note "No signing key $key for $pkg"
            return 1
        }
    done
    retry sudo -u builder env -C "/home/builder/$pkg" makepkg --verifysource --noconfirm || return 1
    install_aur_deps "/home/builder/$pkg" || return 1
    [[ -f "$AUR_MAKEPKG_CONF" ]] || write_aur_makepkg_conf
    if ! sudo -u builder env -C "/home/builder/$pkg" PKGDEST="$LOCALREPO" makepkg --config "$AUR_MAKEPKG_CONF" -s --noconfirm --needed; then

        note "$pkg did not build - trying once more with the older C standard (gnu17)"
        {
            cat "$AUR_MAKEPKG_CONF"
            echo 'CFLAGS+=" -std=gnu17"'
        } >/home/builder/makepkg-gnu17.conf
        sudo -u builder env -C "/home/builder/$pkg" PKGDEST="$LOCALREPO" \
            makepkg --config /home/builder/makepkg-gnu17.conf -s --noconfirm --needed || return 1
    fi
    touch "/home/builder/$pkg/.niix-built"
}

aur_runtime_ok() {
    local dir=/home/builder/$1 dep name f
    local -A built=()
    for f in "$LOCALREPO"/*.pkg.tar.*; do
        [[ -f "$f" && "$f" != *.sig ]] && built[$(pacman -Qqp "$f")]=1
    done
    while IFS= read -r dep; do
        name=${dep%%[<>=]*}
        [[ -n "${built[$name]:-}" ]] && continue
        pacman -Sp "$dep" &>/dev/null && continue
        note "$1: needs $name, which is in no repository"
        return 1
    done < <(awk -F' = ' '$1 ~ /^\tdepends(_x86_64)?$/ { print $2 }' "$dir/.SRCINFO" | sort -u)
}

build_aur_packages() {
    local pkg key built=0
    id builder &>/dev/null || useradd -m builder
    echo 'builder ALL=(ALL) NOPASSWD: /usr/bin/pacman' >/etc/sudoers.d/builder
    chown builder "$LOCALREPO"
    local name keep_name
    local -a keep=()
    for pkg in "${AUR_BASES[@]}"; do
        if pacman -Si "$pkg" &>/dev/null; then
            say "$pkg: in the repositories - using that signed build"
            continue
        fi
        say "Building $pkg from the AUR..."
        if build_aur_base "$pkg" && { [[ -z "${AUR_OPTIONAL[$pkg]:-}" ]] || aur_runtime_ok "$pkg"; }; then
            built=$((built + 1))
        elif [[ -n "${AUR_OPTIONAL[$pkg]:-}" ]]; then
            note "$pkg (optional) could not be built - the ISO goes without: ${AUR_NAMES[$pkg]}"
            for name in ${AUR_NAMES[$pkg]}; do
                keep=()
                for keep_name in "${AUR_PKGS[@]}"; do [[ "$keep_name" == "$name" ]] || keep+=("$keep_name"); done
                AUR_PKGS=("${keep[@]}")
            done
            for name in ${AUR_NAMES[$pkg]}; do rm -f "$LOCALREPO/$name"-[0-9]*.pkg.tar.*; done
        else
            die "Could not build $pkg from the AUR"
        fi
    done

    compgen -G "$LOCALREPO/*.pkg.tar.*" >/dev/null && built=$((built + 1))
    ((built == 0)) || repo-add "$LOCALREPO/niix-local.db.tar.gz" "$LOCALREPO"/*.pkg.tar.*
}

write_package_list() {
    local pkg entry
    local -a groups=() skip=() required=() optional=() members=() missing=() pkgs=()
    local -A have=()
    while IFS= read -r entry; do
        case "$entry" in
            '!'*) skip+=("${entry:1}") ;;
            '@'*) groups+=("${entry:1}") ;;
            '?'*) optional+=("${entry:1}") ;;
            *) required+=("$entry") ;;
        esac
    done < <(list "$REPO/packages/repo.txt")
    mapfile -t -O "${#required[@]}" required < <(list "$REPO/packages/live-only.txt")
    while IFS= read -r pkg; do have[$pkg]=1; done < <(pacman -Slq)

    if ((${#groups[@]})); then
        mapfile -t members < <(pacman -Sgq "${groups[@]}" | grep -vxF -f <(printf '%s\n' "${skip[@]}" ""))
        ((${#members[@]} > 0)) || die "Could not read the package groups: ${groups[*]}"
    fi
    for pkg in "${required[@]}"; do
        if [[ -n "${have[$pkg]:-}" ]]; then pkgs+=("$pkg"); else missing+=("$pkg"); fi
    done
    ((${#missing[@]} == 0)) || die "Not in the repositories (renamed or removed?): ${missing[*]}"
    for pkg in "${optional[@]}"; do
        if [[ -n "${have[$pkg]:-}" ]]; then pkgs+=("$pkg"); else note "optional, not in the repos now: $pkg"; fi
    done
    printf '%s\n' "${pkgs[@]}" "${members[@]}" "${AUR_PKGS[@]}" | sort -u >"$STAGE/packages.x86_64"
    say "$(wc -l <"$STAGE/packages.x86_64") packages on the ISO"
}

PROFILE_LINKS=(
    "etc/localtime=/usr/share/zoneinfo/Europe/Zurich"
    "etc/resolv.conf=/run/systemd/resolve/stub-resolv.conf"
    "etc/systemd/system/multi-user.target.wants/pacman-init.service=/etc/systemd/system/pacman-init.service"
    "etc/systemd/system/multi-user.target.wants/niix-live-setup.service=/etc/systemd/system/niix-live-setup.service"
    "etc/systemd/system/multi-user.target.wants/niix-autotest.service=/etc/systemd/system/niix-autotest.service"
    "etc/systemd/system/systemd-firstboot.service=/dev/null"
)

restore_profile_links() {
    local entry link target
    for entry in "${PROFILE_LINKS[@]}"; do
        link=$AIROOT/${entry%%=*}
        target=${entry#*=}
        mkdir -p "$(dirname "$link")"
        rm -rf "$link"
        ln -s "$target" "$link"
    done
}

stage_profile() {
    cp -a "$REPO/profile" "$STAGE"
    find "$STAGE" -name __pycache__ -type d -prune -exec rm -rf {} +
    restore_profile_links

    sed 's/^ParallelDownloads.*/ParallelDownloads = 5/' "$AIROOT/usr/local/share/niix/pacman.conf" >"$STAGE/pacman.conf"
    if [[ -f "$LOCALREPO/niix-local.db.tar.gz" ]]; then
        printf '\n[niix-local]\nSigLevel = Optional TrustAll\nServer = file://%s\n' "$LOCALREPO" >>"$STAGE/pacman.conf"
    fi
    local version=${NIIX_VERSION:-}
    [[ -n "$version" ]] || version=$(git -C "$REPO" describe --tags --always --dirty 2>/dev/null || date +%Y.%m.%d-%H%M)
    echo "$version" >"$AIROOT/usr/local/share/niix/version"
    install -m 644 "$REPO/packages/flatpak.txt" "$AIROOT/usr/local/share/niix/flatpak-apps"
    if compgen -G "$REPO/packages/flatpak-bundles/*.flatpak" >/dev/null; then
        install -d "$AIROOT/usr/local/share/niix/flatpak-bundles"
        install -m 644 "$REPO"/packages/flatpak-bundles/*.flatpak "$AIROOT/usr/local/share/niix/flatpak-bundles/"
    fi
    say "Version $version"
}

asset() {
    local kept=$REPO/cache/assets/$1
    mkdir -p "$(dirname "$3")" "$REPO/cache/assets"
    if [[ -f "$REPO/assets/$1" ]]; then
        cp "$REPO/assets/$1" "$3"
    elif curl -fsSL --retry 2 "$2" -o "$3"; then
        cp "$3" "$kept"
    elif [[ -f $kept ]]; then
        note "$1 could not be downloaded - using the copy from an earlier build"
        cp "$kept" "$3"
    else
        die "$1 is missing: put it into the assets folder (it could not be downloaded from $2)"
    fi
    chmod 644 "$3"
}

add_branding() {
    asset niixarch-logo.png "$LOGO_URL" "$AIROOT/usr/share/pixmaps/niixarch-logo.png"
    asset niix-background.png "$WALLPAPER_URL" "$AIROOT/usr/share/backgrounds/niix/niix-background.png"
    NIIX_ICON_DEST="$AIROOT/usr/share/icons/NiiX" python3 "$REPO/build/gen-icon-theme.py" >/dev/null

    mkdir -p "$AIROOT/usr/local/share/niix/line-icons"
    cp -r "$REPO/build/line-icons/map.txt" "$REPO/build/line-icons/tabler" "$AIROOT/usr/local/share/niix/line-icons/"
    [[ -f "$AIROOT/usr/share/icons/NiiX/index.theme" ]] || die "The icon theme was not generated."
}

apply_look() {
    python3 "$REPO/build/apply-look.py" "$AIROOT" ${NIIX_LOOK:+"$NIIX_LOOK"}
}

# GE-Proton for every user
add_ge_proton() {
    local api=https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest
    local -a hdr=(-H "Accept: application/vnd.github+json")
    local json urls tar_url sum_url name dest=$AIROOT/usr/share/steam/compatibilitytools.d
    [[ -n "${GITHUB_TOKEN:-}" ]] && hdr+=(-H "Authorization: Bearer $GITHUB_TOKEN")
    json=$(retry curl -fsSL "${hdr[@]}" "$api") || die "GitHub API unreachable (set GITHUB_TOKEN if rate-limited)."
    urls=$(grep -oE '"browser_download_url": *"[^"]*"' <<<"$json" | cut -d'"' -f4)
    tar_url=$(grep -E 'x86_64\.tar\.gz$' <<<"$urls" | head -1 || true)
    [[ -n "$tar_url" ]] || tar_url=$(grep -E '\.tar\.gz$' <<<"$urls" | grep -viE 'aarch64|arm64' | head -1 || true)
    name=$(basename "$tar_url" .tar.gz)
    sum_url=$(grep -E "/$name\.sha512sum$" <<<"$urls" | head -1 || true)
    [[ -n "$tar_url" && -n "$sum_url" ]] || die "No GE-Proton x86_64 download found in the latest release."
    mkdir -p "$WORK/ge" "$dest"
    retry curl -fsSL -o "$WORK/ge/$name.tar.gz" "$tar_url"
    retry curl -fsSL -o "$WORK/ge/$name.sha512sum" "$sum_url"
    (cd "$WORK/ge" && sha512sum -c "$name.sha512sum") || die "GE-Proton checksum mismatch."
    tar -xzf "$WORK/ge/$name.tar.gz" -C "$dest"
    echo "    $name"
}

build_gamegpu() {
    retry pacman -S --noconfirm --needed gcc file lib32-glibc lib32-gcc-libs
    mkdir -p "$AIROOT/usr/lib" "$AIROOT/usr/lib32"
    gcc -O2 -fPIC -shared -Wall -Werror -o "$AIROOT/usr/lib/libniix-gamegpu.so" "$REPO/build/src/niix-gamegpu.c"
    gcc -m32 -O2 -fPIC -shared -Wall -Werror -o "$AIROOT/usr/lib32/libniix-gamegpu.so" "$REPO/build/src/niix-gamegpu.c"
    file "$AIROOT/usr/lib32/libniix-gamegpu.so" | grep 'ELF 32-bit' >/dev/null || die "libniix-gamegpu: the 32-bit build is not 32-bit"
}

build_windows_boot() {
    retry pacman -S --noconfirm --needed clang lld file
    local out=$AIROOT/usr/local/share/niix/niix-windows-boot.efi
    mkdir -p "${out%/*}"
    clang --target=x86_64-unknown-windows -std=c11 -O2 -Wall -Wextra -Werror -ffreestanding \
        -fno-stack-protector -fshort-wchar -mno-red-zone -nostdlib -fuse-ld=lld \
        -Wl,-subsystem:efi_application -Wl,-entry:efi_main \
        -o "$out" "$REPO/build/src/niix-windows-boot.c" || die "niix-windows-boot.efi did not build"

    python3 - "$out" <<'PY' || die "niix-windows-boot.efi is not a UEFI program: $(file -b "$out")"
import struct, sys
data = open(sys.argv[1], "rb").read()
pe = struct.unpack_from("<I", data, 0x3C)[0]
ok = (data[:2] == b"MZ" and data[pe:pe + 4] == b"PE\0\0"
      and struct.unpack_from("<H", data, pe + 4)[0] == 0x8664          # x86-64
      and struct.unpack_from("<H", data, pe + 24)[0] == 0x20B          # PE32+
      and struct.unpack_from("<H", data, pe + 24 + 68)[0] == 10)       # EFI application
sys.exit(0 if ok else 1)
PY
    chmod 644 "$out"
}

check_device_drivers() {
    retry "$AIROOT/usr/local/lib/niix-system/device-drivers" check-names \
        || die "A plug-in driver package was renamed or removed - update DEVICES in usr/local/lib/niix-system/device-drivers"
}

write_upgrade_data() {
    local share=$AIROOT/usr/local/share/niix live_re
    mkdir -p "$share/aur"
    if compgen -G "$LOCALREPO/*.pkg.tar.*" >/dev/null; then
        find "$LOCALREPO" -maxdepth 1 -name '*.pkg.tar.*' ! -name '*.sig' -exec cp {} "$share/aur/" \;
    fi

    live_re=$(sed -n 's|^/\(.*[^/]\)/*$|\1|p' "$AIROOT/usr/local/lib/niix/live-files" \
        | sed 's/[][\.*^$]/\\&/g' | paste -sd'|')
    (
        cd "$AIROOT" || exit 1
        find . \( -type f -o -type l \) -printf '%P\n' | LC_ALL=C sort \
            | grep -Ev "^(${live_re:-^$})(/|\$)" \
            | grep -Ev '^(usr/local/lib/niix-build|usr/local/share/niix/aur)(/|$)|^usr/local/share/niix/manifest$' \
            | while IFS= read -r path; do

                if [[ "$path" != etc/* ]]; then
                    printf '%064d  %s\n' 0 "$path"
                elif [[ -L "$path" ]]; then
                    printf '%s  %s\n' "$(printf 'link:%s' "$(readlink "$path")" | sha256sum | cut -c1-64)" "$path"
                else
                    printf '%s  %s\n' "$(sha256sum <"$path" | cut -c1-64)" "$path"
                fi
            done
    ) >"$share/manifest.tmp" || die "Could not write the list of niixaOS's files."
    mv "$share/manifest.tmp" "$share/manifest"
    grep -q '  usr/local/bin/steam$' "$share/manifest" || die "The list of niixaOS's files is incomplete."
    say "$(wc -l <"$share/manifest") files listed, $(find "$share/aur" -name '*.pkg.tar.*' | wc -l) AUR packages bundled ($(du -sh "$share/aur" | cut -f1))"
}

write_permissions() {
    local path
    {
        echo 'file_permissions=('
        echo '  ["/etc/sudoers.d"]="0:0:750"'
        echo '  ["/etc/sudoers.d/10-wheel"]="0:0:440"'
        echo '  ["/etc/sudoers.d/niix-live"]="0:0:440"'
        while IFS= read -r path; do
            printf '  ["/%s"]="0:0:755"\n' "$path"
        done < <(cd "$AIROOT" && {
            find usr/local/bin usr/local/lib/niix usr/local/lib/niix-build usr/local/lib/niix-system etc/NetworkManager/dispatcher.d -type f
            find . -path ./usr/share/steam -prune -o -type f -perm -u+x -printf '%P\n'
            echo usr/local/lib/niix-branding
        } | sed 's|^\./||' | sort -u)
        echo ')'
    } >>"$STAGE/profiledef.sh"
}

# Everything into the cache first
fix_version_skew() {
    local list=$STAGE/packages.x86_64 out need name ver repo added
    local -a pkgs
    for _ in 1 2 3; do
        mapfile -t pkgs <"$list"
        out=$(pacman --config "$STAGE/pacman.conf" --dbpath "$WORK/pkgdb" -Sp --print-format '%n' "${pkgs[@]}" 2>&1 </dev/null) && return 0
        added=0
        while IFS= read -r need; do
            name=${need%%=*}
            ver=${need#*=}
            grep -qxE "[a-z0-9_-]+/${name//+/\\+}" "$list" && continue
            repo=$(pacman --config "$STAGE/pacman.conf" --dbpath "$WORK/pkgdb" -Sl 2>/dev/null \
                | awk -v n="$name" -v v="$ver" '$2 == n && ($3 == v || index($3, v "-") == 1) {print $1; exit}')
            if [[ -n "$repo" ]]; then
                note "$name $ver: CachyOS hasn't caught up with Arch yet - taking it from $repo"
                printf '%s/%s\n' "$repo" "$name" >>"$list"
                added=1
            fi
        done < <({ grep -oE "cannot resolve \"[A-Za-z0-9@._+-]+=[^\"]+\"|unable to satisfy dependency '[A-Za-z0-9@._+-]+=[^']+'" <<<"$out" || true; } \
            | sed -E "s/^cannot resolve \"(.*)\"\$/\\1/; s/^unable to satisfy dependency '(.*)'\$/\\1/" | sort -u)
        ((added)) || return 0
    done
    return 0
}

download_packages() {
    local -a pkgs
    mkdir -p "$WORK/pkgdb"
    retry pacman --config "$STAGE/pacman.conf" --dbpath "$WORK/pkgdb" -Sy >/dev/null \
        || die "The package servers can't be reached - check the internet connection."
    fix_version_skew
    mapfile -t pkgs <"$STAGE/packages.x86_64"
    say "${#pkgs[@]} packages plus their dependencies - an interrupted download resumes on the next attempt"
    retry pacman --config "$STAGE/pacman.conf" --dbpath "$WORK/pkgdb" --cachedir /var/cache/pacman/pkg \
        -Syw --noconfirm "${pkgs[@]}" || die "Could not download all packages after 5 attempts - check the internet connection, then run the build again (finished downloads are kept in cache/)."

    paccache -q -r -k1 -c /var/cache/pacman/pkg 2>/dev/null || true
}

fetch_gnome_extensions() {
    local ver
    ver=$(pacman --config "$STAGE/pacman.conf" --dbpath "$WORK/pkgdb" -Si gnome-shell 2>/dev/null \
        | sed -nE 's/^Version +: +([0-9]+:)?([0-9]+(\.[0-9A-Za-z]+)?).*/\2/p' | head -n 1)
    [[ -n "$ver" ]] || die "gnome-shell is not in the package list"
    echo "    GNOME Shell $ver"
    local attempt dest=$AIROOT/usr/local/share/gnome-shell/extensions
    for attempt in 1 2 3; do
        python3 -I "$AIROOT/usr/local/lib/niix-system/gnome-extensions" update \
            --root "$dest" --shell-version "$ver" && return 0
        ((attempt < 3)) && sleep 10
    done
    note "Not every GNOME Shell extension could be fetched - the installed system fetches the rest by itself once it is online"
}

build_iso() {
    say "This is the long part - mkarchiso installs ~1500 packages, then compresses the image."

    local mkarchiso=$WORK/mkarchiso-niix
    sed "/^_read_profile\$/i source '$REPO/build/limine-iso.sh'" /usr/bin/mkarchiso >"$mkarchiso"
    grep -q "limine-iso.sh" "$mkarchiso" || die "Could not add Limine to mkarchiso (its layout changed)"
    chmod +x "$mkarchiso"

    python3 - "$REPO/profile/limine/limine.conf" "$REPO"/profile/efiboot/loader/entries/*.conf <<'PY' || die "profile/efiboot/loader/entries and profile/limine/limine.conf start niixaOS differently - make each entry's options a Limine entry's cmdline"
import re, sys
lines = set(re.findall(r"^    cmdline: (.*)$", open(sys.argv[1]).read(), re.M))
bad = [f for f in sys.argv[2:] if (re.findall(r"^options +(.*)$", open(f).read(), re.M) or [""])[0] not in lines]
for f in bad:
    print("  differs from every Limine entry: " + f)
sys.exit(1 if bad else 0)
PY
    retry env SNAP_PAC_SKIP=y "$mkarchiso" -v -w "$WORK/archiso" -o "$OUT" "$STAGE"
    [[ -f "$WORK/archiso/iso/EFI/BOOT/limine.conf" ]] || die "The ISO has no Limine boot menu (build/limine-iso.sh)"
    local isoboot=$WORK/archiso/iso/niix/boot/x86_64

    if [[ -f "$isoboot/initramfs-linux-cachyos.img" ]] && ! python3 - "$isoboot/initramfs-linux-cachyos.img" <<'PY'; then
import lzma, sys
data = open(sys.argv[1], "rb").read()
start = data.find(b"\xfd7zXZ\x00")
body = lzma.LZMADecompressor().decompress(data[start:]) if start >= 0 else data
sys.exit(0 if b"niix_findiso_mount_handler" in body else 1)
PY
        note "The live initramfs has no niix_findiso hook - the ISO will not start from Ventoy's normal mode (GRUB2 mode and Rufus/Etcher still work)"
    fi
    [[ -f "$WORK/archiso/x86_64/airootfs/var/lib/niix/image-customized" ]] \
        || die "The image was not finished (customize-image failed) - see 'Finishing the niixaOS image' above."
    local entry
    for entry in "${PROFILE_LINKS[@]}"; do
        [[ "$(readlink "$WORK/archiso/x86_64/airootfs/${entry%%=*}")" == "${entry#*=}" ]] \
            || die "The image lost /${entry%%=*} - the live ISO would not work."
    done

    local iso
    iso=$(find "$OUT" -maxdepth 1 -name 'niixaos-*.iso' -printf '%T@ %p\n' | sort -nr | head -1 | cut -d' ' -f2- || true)
    [[ -f "$iso" ]] || die "mkarchiso finished but no ISO is in out/"
    (cd "$OUT" && sha256sum "$(basename "$iso")" >"$(basename "$iso").sha256")
    say "ISO: $iso ($(du -h "$iso" | cut -f1))"
    if $SPLIT; then
        rm -rf "$OUT/release"
        mkdir -p "$OUT/release"
        cp "$iso.sha256" "$OUT/release/"
        if (($(stat -c %s "$iso") > 2000000000)); then
            split -b "$PART_SIZE" -d -a 2 "$iso" "$OUT/release/$(basename "$iso").part-"
            say "Split into $(find "$OUT/release" -name '*.part-*' | wc -l) parts in out/release/"
        else
            ln "$iso" "$OUT/release/" 2>/dev/null || cp "$iso" "$OUT/release/"
        fi
    fi
    rm -rf "$WORK"
}

read_aur_list
step "Preparing the build container" prepare_container
step "Building AUR packages" build_aur_packages
step "Staging the ISO profile" stage_profile
step "Resolving the package list" write_package_list
step "Logo, wallpaper and icon theme" add_branding
step "Colours" apply_look
step "GE-Proton" add_ge_proton
step "Game GPU helper" build_gamegpu
step "Windows boot helper" build_windows_boot
step "Plug-in driver packages" check_device_drivers
step "Upgrade data" write_upgrade_data
step "File permissions" write_permissions
step "Downloading the ISO's packages" download_packages
step "GNOME Shell extensions" fetch_gnome_extensions
step "Building the ISO image" build_iso
