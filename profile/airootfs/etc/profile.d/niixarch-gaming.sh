# shellcheck shell=sh

export PROTON_USE_NTSYNC=1
export WINEFSYNC=1
export WINEESYNC=1
export WINE_FULLSCREEN_FSR=1
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-winemenubuilder.exe=d}"
export MESA_SHADER_CACHE_MAX_SIZE=10G

export mesa_glthread=true
