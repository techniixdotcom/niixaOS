#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="niixaos"
iso_label="NIIXAOS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="niixaOS <https://niixa.org>"
iso_application="niixaOS live system and installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="niix"
buildmodes=('iso')

# Limine boots it
bootmodes=('uefi.systemd-boot')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '19' '-b' '1M')
