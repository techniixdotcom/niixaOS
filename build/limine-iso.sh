# shellcheck shell=bash disable=SC2154

eval "$(declare -f _make_common_bootmode_uefi.systemd-boot_copy_files \
    | sed '1s/.*/_niix_archiso_copy_files ()/')"

_make_common_bootmode_uefi.systemd-boot_copy_files() {
    local target_arch=$1 limine look
    _niix_archiso_copy_files "$target_arch"

    limine="${pacstrap_dir}/usr/share/limine/BOOT${target_arch^^}.EFI"
    if [[ ! -f "$limine" ]]; then
        limine=$(find "${pacstrap_dir}/usr/share/limine" -maxdepth 1 -iname "BOOT${target_arch}.EFI" -print -quit 2>/dev/null)
    fi
    if [[ ! -f "$limine" ]]; then
        _msg_error "Limine's BOOT${target_arch^^}.EFI is not in the image (package limine): $(ls "${pacstrap_dir}/usr/share/limine" 2>&1 | tr '\n' ' ')" 1
    fi
    install -m 0644 -- "$limine" "${isofs_dir}/EFI/BOOT/BOOT${target_arch}.EFI"
    [[ -e "${isofs_dir}/EFI/BOOT/limine.conf" ]] && return 0

    look=$(sed -n '/^LIMINE_COLOURS="/,/"$/p' "${pacstrap_dir}/usr/local/lib/niix/niix-install" \
        | sed '1s/^LIMINE_COLOURS="//; $s/"$//; s|^wallpaper: .*|wallpaper: boot():/EFI/BOOT/niixaos-menu.png|')
    if [[ "$look" != *term_palette* ]]; then
        _msg_error "The boot menu's look (LIMINE_COLOURS in niix-install) was not found" 1
    fi
    install -m 0644 -- "${pacstrap_dir}/usr/local/share/niix/limine-menu.png" "${isofs_dir}/EFI/BOOT/niixaos-menu.png"
    {
        printf '%s\n\n' "$look"
        sed "s|%ARCHISO_UUID%|${iso_uuid}|g; s|%INSTALL_DIR%|${install_dir}|g; s|%ARCH%|${arch}|g" \
            "${profile}/limine/limine.conf"
    } >"${isofs_dir}/EFI/BOOT/limine.conf"
    _msg_info "Limine set up as the boot menu of the live USB stick."
}
