#!/usr/bin/env bash

set -uo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
WORK=$REPO/out/vmtest
ISO=""
TESTS=all
for arg in "$@"; do
    case "$arg" in
        singleboot | upgrade | portable | all) TESTS=$arg ;;
        *.iso) ISO=$arg ;;
        *)
            echo "usage: $0 [ISO] [singleboot|upgrade|portable|all]" >&2
            exit 2
            ;;
    esac
done
[[ -n "$ISO" ]] || ISO=$(ls -t "$REPO"/out/niixaos-*.iso 2>/dev/null | head -n 1)
[[ -f "$ISO" ]] || {
    echo "No ISO found - build one first (sudo ./build.sh) or name it." >&2
    exit 2
}
ISO=$(readlink -f "$ISO")

LUKS_PASS=niixtest1234
USER_PASS=niixtest1234
INSTALL_LIMIT=$((75 * 60))
BOOT_LIMIT=$((10 * 60))

say() { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
die() {
    echo "ERROR: $*" >&2
    exit 2
}

# What this needs
need=()
command -v qemu-system-x86_64 >/dev/null || need+=(qemu-base)
command -v bsdtar >/dev/null || need+=(libarchive)
command -v python3 >/dev/null || need+=(python)
OVMF_CODE=""
OVMF_VARS=""
for d in /usr/share/edk2/x64 /usr/share/edk2-ovmf/x64 /usr/share/OVMF /usr/share/edk2/ovmf; do
    for c in OVMF_CODE.4m.fd OVMF_CODE.fd; do
        if [[ -f "$d/$c" && -f "$d/${c/CODE/VARS}" ]]; then
            OVMF_CODE=$d/$c
            OVMF_VARS=$d/${c/CODE/VARS}
            break 2
        fi
    done
done
[[ -n "$OVMF_CODE" ]] || need+=(edk2-ovmf)
if ((${#need[@]})); then
    if command -v pacman >/dev/null && [[ $EUID -eq 0 ]]; then
        pacman -S --needed --noconfirm "${need[@]}" || die "Could not install ${need[*]}."
        exec "$0" "$@"
    fi
    die "Missing: ${need[*]} (install them, then run this again)."
fi
[[ -w /dev/kvm ]] || die "No KVM (/dev/kvm) - enable virtualisation (SVM / VT-x) in the firmware, or run with sudo."

mkdir -p "$WORK"
rm -f "$WORK"/*.serial.log "$WORK"/*.sock
conf=$(bsdtar -xOf "$ISO" EFI/BOOT/limine.conf 2>/dev/null) || die "No EFI/BOOT/limine.conf in $ISO."
kernel=$(sed -n 's/^[[:space:]]*\(kernel_\)\{0,1\}path:[[:space:]]*boot():\///p' <<<"$conf" | head -n 1)
initrd=$(sed -n 's/^[[:space:]]*module_path:[[:space:]]*boot():\///p' <<<"$conf" | head -n 1)
cmdline=$(sed -n 's/^[[:space:]]*cmdline:[[:space:]]*//p' <<<"$conf" | head -n 1)
[[ -n "$kernel" && -n "$initrd" && -n "$cmdline" ]] || die "Could not read the boot entry from the ISO's limine.conf."
bsdtar -xOf "$ISO" "$kernel" >"$WORK/vmlinuz" && bsdtar -xOf "$ISO" "$initrd" >"$WORK/initramfs.img" \
    || die "Could not take the kernel out of the ISO."

COMMON=(-machine "q35,accel=kvm" -cpu host -smp 4 -m 8192 -vga virtio -display none
    -nic "user,model=virtio-net-pci" -device qemu-xhci -usb -device usb-tablet)

new_vars() { cp "$OVMF_VARS" "$WORK/$1.vars.fd"; }
firmware() { echo "-drive if=pflash,format=raw,readonly=on,file=$OVMF_CODE -drive if=pflash,format=raw,file=$WORK/$1.vars.fd"; }

run_vm() {
    local name=$1 limit=$2 log=$3
    shift 3
    local sock=$WORK/$name.sock
    # shellcheck disable=SC2046
    qemu-system-x86_64 "${COMMON[@]}" $(firmware "$name") -serial "file:$log" \
        -monitor "unix:$sock,server,nowait" "$@" &
    VM_PID=$!
    VM_SOCK=$sock
    VM_DEADLINE=$(($(date +%s) + limit))
}
vm_alive() { kill -0 "$VM_PID" 2>/dev/null; }
vm_stop() {
    vm_alive && {
        kill "$VM_PID"
        sleep 2
        kill -9 "$VM_PID" 2>/dev/null
    }
    wait "$VM_PID" 2>/dev/null
}
monitor() {
    python3 - "$VM_SOCK" "$@" <<'EOF'
import socket, sys, time
s = socket.socket(socket.AF_UNIX)
try:
    s.connect(sys.argv[1])
except OSError:
    sys.exit(1)
for cmd in sys.argv[2:]:
    s.sendall(cmd.encode() + b"\n")
    time.sleep(0.08)
s.close()
EOF
}
type_text() {
    local text=$1 i keys=()
    for ((i = 0; i < ${#text}; i++)); do keys+=("sendkey ${text:i:1}"); done
    monitor "${keys[@]}" "sendkey ret"
}

live_install() {
    local name=$1 answers=$2
    shift 2
    local log=$WORK/$name-install.serial.log
    printf '%s\n' "$answers" >"$WORK/$name.answers"
    say "$name: installing from the ISO (up to $((INSTALL_LIMIT / 60)) minutes)"
    run_vm "$name" "$INSTALL_LIMIT" "$log" "$@" -cdrom "$ISO" \
        -kernel "$WORK/vmlinuz" -initrd "$WORK/initramfs.img" -append "$cmdline niix.autotest" \
        -fw_cfg "name=opt/niix/answers,file=$WORK/$name.answers"
    while vm_alive && (($(date +%s) < VM_DEADLINE)); do
        sleep 10
        grep -q '@@AUTOTEST INSTALL' "$log" 2>/dev/null && {
            sleep 20
            break
        }
    done
    vm_stop
    grep '^@@AUTOTEST' "$log" | sed 's/^/    /'
    grep -q '@@AUTOTEST INSTALL PASS' "$log"
}

installed_boot() {
    local name=$1
    shift
    local log=$WORK/$name-boot.serial.log next
    say "$name: starting the installed system (up to $((BOOT_LIMIT / 60)) minutes)"
    run_vm "$name" "$BOOT_LIMIT" "$log" "$@"

    next=$(($(date +%s) + 25))
    while vm_alive && (($(date +%s) < VM_DEADLINE)); do
        sleep 5
        grep -q '@@AUTOTEST BOOT \(PASS\|FAIL\)' "$log" 2>/dev/null && {
            sleep 15
            break
        }
        if (($(date +%s) >= next)) && ! grep -q '@@AUTOTEST BOOTINFO' "$log" 2>/dev/null; then
            type_text "$LUKS_PASS" >/dev/null 2>&1
            next=$(($(date +%s) + 20))
        fi
    done
    vm_stop
    grep '^@@AUTOTEST' "$log" | sed 's/^/    /'
    grep -q '@@AUTOTEST BOOT PASS' "$log"
}

answers() {
    printf 'MODE=%s\nKEYBOARD=auto\nTIMEZONE=Europe/Zurich\nHOSTNAME=niixtest\nUSERNAME=tester\nUSER_PASS=%s\nLUKS_PASS=%s\nMITIGATIONS=on\n' \
        "$1" "$USER_PASS" "$LUKS_PASS"
    [[ -n "${2:-}" ]] && printf '%s\n' "$2"
}

declare -A RESULT=()
DISK=(-drive "if=none,id=disk,format=qcow2,file=$WORK/internal.qcow2" -device "nvme,drive=disk,serial=NIIXTEST,bootindex=1")
STICK=(-drive "if=none,id=stick,format=qcow2,file=$WORK/stick.qcow2" -device "usb-storage,drive=stick,removable=on,bootindex=1")

test_singleboot() {
    rm -f "$WORK/internal.qcow2"
    qemu-img create -q -f qcow2 "$WORK/internal.qcow2" 64G
    new_vars internal
    if live_install internal "$(answers singleboot SINGLE_DRIVE=auto)" "${DISK[@]}" && installed_boot internal "${DISK[@]}"; then
        RESULT[singleboot]=PASS
    else
        RESULT[singleboot]=FAIL
    fi
}
test_upgrade() {
    [[ "${RESULT[singleboot]:-}" == PASS ]] || {
        RESULT[upgrade]="SKIPPED (needs a passed singleboot)"
        return
    }
    if live_install internal "$(printf 'MODE=upgrade\nUPGRADE_DEV=auto\nLUKS_PASS=%s\n' "$LUKS_PASS")" "${DISK[@]}" \
        && installed_boot internal "${DISK[@]}"; then
        RESULT[upgrade]=PASS
    else
        RESULT[upgrade]=FAIL
    fi
}
test_portable() {
    rm -f "$WORK/stick.qcow2"
    qemu-img create -q -f qcow2 "$WORK/stick.qcow2" 32G
    new_vars stick
    if live_install stick "$(answers portable SINGLE_DRIVE=auto)" "${STICK[@]}" && installed_boot stick "${STICK[@]}"; then
        RESULT[portable]=PASS
    else
        RESULT[portable]=FAIL
    fi
}

say "Testing $(basename "$ISO")"
case "$TESTS" in
    singleboot) test_singleboot ;;
    upgrade)
        test_singleboot
        test_upgrade
        ;;
    portable) test_portable ;;
    all)
        test_singleboot
        test_upgrade
        test_portable
        ;;
esac

say "Results"
fail=0
for t in singleboot upgrade portable; do
    [[ -n "${RESULT[$t]:-}" ]] || continue
    printf '  %-11s %s\n' "$t" "${RESULT[$t]}"
    [[ "${RESULT[$t]}" == PASS ]] || fail=1
done
echo "  logs: $WORK/*.serial.log"
exit $fail
