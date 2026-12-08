import importlib.machinery
import importlib.util
import os
import sys

sys.dont_write_bytecode = True

ICONIFY = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    "..",
    "profile",
    "airootfs",
    "usr",
    "local",
    "bin",
    "niix-iconify",
)
loader = importlib.machinery.SourceFileLoader("niix_iconify", ICONIFY)
iconify = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(iconify)
DEST = os.environ["NIIX_ICON_DEST"]

INDEX_THEME = """[Icon Theme]
Name=NiiX
Comment=niixaOS icon theme (white Tabler line drawings on dark tiles with a pink edge)
Inherits=Adwaita,hicolor
Directories=scalable/apps,scalable/places,scalable/mimetypes,scalable/actions,scalable/gaps,48x48/gaps

[scalable/actions]
Context=Actions
Size=256
MinSize=8
MaxSize=512
Type=Scalable

[scalable/apps]
Context=Applications
Size=256
MinSize=8
MaxSize=512
Type=Scalable

[scalable/places]
Context=Places
Size=256
MinSize=8
MaxSize=512
Type=Scalable

[scalable/mimetypes]
Context=MimeTypes
Size=256
MinSize=8
MaxSize=512
Type=Scalable

[scalable/gaps]
Context=Actions
Size=256
MinSize=8
MaxSize=512
Type=Scalable

[48x48/gaps]
Context=Actions
Size=48
MinSize=8
MaxSize=512
Type=Scalable
"""

# Icon file
ICONS = [
    ("apps/niix-lock.svg", "lock"),
    ("apps/niix-logout.svg", "logout"),
    ("apps/niix-restart.svg", "refresh"),
    ("apps/niix-shutdown.svg", "power"),
    ("apps/niix-sleep.svg", "moon"),
    ("apps/niix-wifi.svg", "wifi"),
    ("apps/niix-bluetooth.svg", "bluetooth"),
    ("apps/niix-sound.svg", "volume"),
    ("apps/niix-display.svg", "desktop"),
    ("apps/niix-mouse.svg", "mouse"),
    ("apps/niix-keyboard.svg", "keyboard"),
    ("apps/niix-battery.svg", "battery"),
    ("apps/niix-wallpaper.svg", "photo"),
    ("apps/niix-apps.svg", "apps"),
    ("apps/niix-clock.svg", "clock"),
    ("apps/niix-games.svg", "device-gamepad-2"),
    ("apps/niix-update.svg", "download"),
    ("apps/niix-info.svg", "info"),
    ("apps/niix-user.svg", "user"),
    ("apps/niix-settings.svg", "settings"),
    ("apps/niix-world.svg", "world"),
    ("apps/io.missioncenter.MissionCenter.svg", "activity"),
    ("apps/io.github.kolunmi.Bazaar.svg", "apps"),
    ("apps/accessories-calculator.svg", "calculator"),
    ("apps/accessories-text-editor.svg", "file-text"),
    ("apps/applets-screenshooter.svg", "camera"),
    ("apps/application-default-icon.svg", "app-window"),
    ("apps/application-x-addon.svg", "app-window"),
    ("apps/application-x-executable.svg", "app-window"),
    ("apps/applications-other.svg", "app-window"),
    ("apps/baobab.svg", "disk-usage"),
    ("apps/brasero.svg", "disc"),
    ("apps/com.heroicgameslauncher.hgl.svg", "heroic"),
    ("apps/com.leinardi.gwe.svg", "gpu-fan"),
    ("apps/com.stremio.Stremio.svg", "movie"),
    ("apps/corectrl.svg", "gpu-tune"),
    ("apps/drive-harddisk.svg", "server-2"),
    ("apps/eog.svg", "photo"),
    ("apps/evince.svg", "book"),
    ("apps/exec.svg", "app-window"),
    ("apps/folder.svg", "folder"),
    ("apps/gedit.svg", "file-text"),
    ("apps/gnome-calculator.svg", "calculator"),
    ("apps/gnome-calendar.svg", "calendar"),
    ("apps/gnome-control-center.svg", "settings"),
    ("apps/gnome-disks.svg", "server-2"),
    ("apps/gnome-other.svg", "app-window"),
    ("apps/gnome-power-statistics.svg", "battery"),
    ("apps/gnome-software.svg", "apps"),
    ("apps/gnome-system-monitor.svg", "activity"),
    ("apps/gnome-terminal.svg", "terminal-2"),
    ("apps/gnome-tweaks.svg", "tweaks"),
    ("apps/gwe.svg", "gpu-fan"),
    ("apps/helium-browser.svg", "world"),
    ("apps/helium.svg", "world"),
    ("apps/heroic.svg", "heroic"),
    ("apps/image-viewer.svg", "photo"),
    ("apps/inode-directory.svg", "folder"),
    ("apps/internet-web-browser.svg", "world"),
    ("apps/lutris.svg", "lutris"),
    ("apps/multimedia-audio-player.svg", "music"),
    ("apps/multimedia-photo-viewer.svg", "photo"),
    ("apps/multimedia-video-player.svg", "movie"),
    ("apps/nautilus.svg", "folder"),
    ("apps/net.davidotek.pupgui2.svg", "proton-up"),
    ("apps/net.lutris.Lutris.svg", "lutris"),
    ("apps/nvidia-settings.svg", "nvidia"),
    ("apps/org.corectrl.CoreCtrl.svg", "gpu-tune"),
    ("apps/org.corectrl.corectrl.svg", "gpu-tune"),
    ("apps/org.gnome.Boxes.svg", "box"),
    ("apps/org.gnome.Calculator.svg", "calculator"),
    ("apps/org.gnome.Calendar.Devel.svg", "calendar"),
    ("apps/org.gnome.Calendar.svg", "calendar"),
    ("apps/org.gnome.Characters.svg", "characters"),
    ("apps/org.gnome.Clocks.svg", "clock"),
    ("apps/org.gnome.Connections.svg", "remote-desktop"),
    ("apps/org.gnome.Console.Devel.svg", "terminal-2"),
    ("apps/org.gnome.Console.svg", "terminal-2"),
    ("apps/org.gnome.Contacts.svg", "contacts"),
    ("apps/org.gnome.Decibels.svg", "music"),
    ("apps/org.gnome.DiskUsageAnalyzer.svg", "disk-usage"),
    ("apps/org.gnome.DiskUtility.svg", "server-2"),
    ("apps/org.gnome.Disks.svg", "server-2"),
    ("apps/org.gnome.Documents.svg", "book"),
    ("apps/org.gnome.Epiphany.svg", "world"),
    ("apps/org.gnome.Evince.svg", "book"),
    ("apps/org.gnome.Extensions.Devel.svg", "extensions-dev"),
    ("apps/org.gnome.Extensions.svg", "extensions-dev"),
    ("apps/org.gnome.Files.svg", "folder"),
    ("apps/org.gnome.FontViewer.svg", "fonts"),
    ("apps/org.gnome.Image-Viewer.svg", "photo"),
    ("apps/org.gnome.Logs.svg", "logs"),
    ("apps/org.gnome.Loupe.svg", "photo"),
    ("apps/org.gnome.Maps.svg", "map-2"),
    ("apps/org.gnome.MultiWriter.svg", "disc"),
    ("apps/org.gnome.Music.svg", "music"),
    ("apps/org.gnome.Nautilus.svg", "folder"),
    ("apps/org.gnome.Papers.svg", "book"),
    ("apps/org.gnome.PowerStats.svg", "battery"),
    ("apps/org.gnome.Screenshot.svg", "camera"),
    ("apps/org.gnome.Settings.svg", "settings"),
    ("apps/org.gnome.SimpleScan.svg", "scanner"),
    ("apps/org.gnome.Snapshot.svg", "camera"),
    ("apps/org.gnome.Software.svg", "apps"),
    ("apps/org.gnome.SystemMonitor.Devel.svg", "activity"),
    ("apps/org.gnome.SystemMonitor.svg", "activity"),
    ("apps/org.gnome.Terminal.svg", "terminal-2"),
    ("apps/org.gnome.TextEditor.svg", "file-text"),
    ("apps/org.gnome.Totem.svg", "movie"),
    ("apps/org.gnome.Tweaks.svg", "tweaks"),
    ("apps/org.gnome.Usage.svg", "usage"),
    ("apps/org.gnome.Videos.svg", "movie"),
    ("apps/org.gnome.Weather.svg", "cloud"),
    ("apps/org.gnome.Web.svg", "world"),
    ("apps/org.gnome.baobab.svg", "disk-usage"),
    ("apps/org.gnome.clocks.svg", "clock"),
    ("apps/org.gnome.eog.svg", "photo"),
    ("apps/org.gnome.font-viewer.svg", "fonts"),
    ("apps/org.gnome.gedit.svg", "file-text"),
    ("apps/org.gnome.seahorse.Application.svg", "key"),
    ("apps/org.gnome.tweaks.svg", "tweaks"),
    ("apps/preferences-desktop-font.svg", "fonts"),
    ("apps/preferences-desktop.svg", "settings"),
    ("apps/preferences-other.svg", "tweaks"),
    ("apps/preferences-system.svg", "settings"),
    ("apps/protonup-qt.svg", "proton-up"),
    ("apps/rhythmbox.svg", "music"),
    ("apps/seahorse.svg", "key"),
    ("apps/simple-scan.svg", "scanner"),
    ("apps/software-properties-gtk.svg", "apps"),
    ("apps/software-properties.svg", "apps"),
    ("apps/steam-native.svg", "device-gamepad-2"),
    ("apps/steam.svg", "device-gamepad-2"),
    ("apps/stremio.svg", "movie"),
    ("apps/system-file-manager.svg", "folder"),
    ("apps/system-software-install.svg", "apps"),
    ("apps/terminal.svg", "terminal-2"),
    ("apps/text-editor.svg", "file-text"),
    ("apps/text-x-generic.svg", "file-text"),
    ("apps/totem.svg", "movie"),
    ("apps/utilities-system-monitor.svg", "activity"),
    ("apps/utilities-terminal.svg", "terminal-2"),
    ("apps/web-browser.svg", "world"),
    ("mimetypes/application-octet-stream.svg", "app-window"),
    ("mimetypes/application-x-executable.svg", "app-window"),
    ("mimetypes/inode-directory.svg", "folder"),
    ("mimetypes/text-plain.svg", "file-text"),
    ("mimetypes/text-x-generic.svg", "file-text"),
    ("mimetypes/package-x-generic.svg", "file-zip"),
    ("mimetypes/application-x-archive.svg", "file-zip"),
    ("mimetypes/application-zip.svg", "file-zip"),
    ("mimetypes/application-x-zip.svg", "file-zip"),
    ("mimetypes/application-x-zip-compressed.svg", "file-zip"),
    ("mimetypes/application-x-tar.svg", "file-zip"),
    ("mimetypes/application-x-compressed-tar.svg", "file-zip"),
    ("mimetypes/application-x-bzip-compressed-tar.svg", "file-zip"),
    ("mimetypes/application-x-xz-compressed-tar.svg", "file-zip"),
    ("mimetypes/application-x-zstd-compressed-tar.svg", "file-zip"),
    ("mimetypes/application-x-lzma-compressed-tar.svg", "file-zip"),
    ("mimetypes/application-gzip.svg", "file-zip"),
    ("mimetypes/application-x-gzip.svg", "file-zip"),
    ("mimetypes/application-x-bzip.svg", "file-zip"),
    ("mimetypes/application-x-bzip2.svg", "file-zip"),
    ("mimetypes/application-x-xz.svg", "file-zip"),
    ("mimetypes/application-zstd.svg", "file-zip"),
    ("mimetypes/application-x-zstd.svg", "file-zip"),
    ("mimetypes/application-x-lzma.svg", "file-zip"),
    ("mimetypes/application-x-7z-compressed.svg", "file-zip"),
    ("mimetypes/application-x-rar.svg", "file-zip"),
    ("mimetypes/application-x-rar-compressed.svg", "file-zip"),
    ("mimetypes/application-vnd.rar.svg", "file-zip"),
    ("mimetypes/application-x-cpio.svg", "file-zip"),
    ("mimetypes/application-x-lha.svg", "file-zip"),
    ("mimetypes/application-x-arj.svg", "file-zip"),
    ("mimetypes/application-x-ace.svg", "file-zip"),
    ("mimetypes/application-x-cabinet.svg", "file-zip"),
    ("mimetypes/application-vnd.ms-cab-compressed.svg", "file-zip"),
    ("mimetypes/application-x-java-archive.svg", "file-zip"),
    ("mimetypes/application-x-deb.svg", "file-zip"),
    ("mimetypes/application-vnd.debian.binary-package.svg", "file-zip"),
    ("mimetypes/application-x-rpm.svg", "file-zip"),
    ("mimetypes/application-x-alpm-package.svg", "file-zip"),
    ("mimetypes/application-x-cd-image.svg", "disc"),
    ("mimetypes/application-x-iso9660-image.svg", "disc"),
    ("mimetypes/application-x-raw-disk-image.svg", "disc"),
    ("mimetypes/application-x-apple-diskimage.svg", "disc"),
    ("mimetypes/image-x-generic.svg", "photo"),
    ("mimetypes/image-png.svg", "photo"),
    ("mimetypes/image-jpeg.svg", "photo"),
    ("mimetypes/image-gif.svg", "photo"),
    ("mimetypes/image-webp.svg", "photo"),
    ("mimetypes/image-bmp.svg", "photo"),
    ("mimetypes/image-tiff.svg", "photo"),
    ("mimetypes/image-svg+xml.svg", "photo"),
    ("mimetypes/image-x-icon.svg", "photo"),
    ("mimetypes/image-vnd.microsoft.icon.svg", "photo"),
    ("mimetypes/image-avif.svg", "photo"),
    ("mimetypes/image-heif.svg", "photo"),
    ("mimetypes/image-jxl.svg", "photo"),
    ("mimetypes/image-x-xcf.svg", "photo"),
    ("mimetypes/image-x-psd.svg", "photo"),
    ("mimetypes/audio-x-generic.svg", "music"),
    ("mimetypes/audio-mpeg.svg", "music"),
    ("mimetypes/audio-mp3.svg", "music"),
    ("mimetypes/audio-flac.svg", "music"),
    ("mimetypes/audio-ogg.svg", "music"),
    ("mimetypes/audio-x-vorbis+ogg.svg", "music"),
    ("mimetypes/audio-x-wav.svg", "music"),
    ("mimetypes/audio-wav.svg", "music"),
    ("mimetypes/audio-aac.svg", "music"),
    ("mimetypes/audio-mp4.svg", "music"),
    ("mimetypes/audio-x-m4a.svg", "music"),
    ("mimetypes/audio-opus.svg", "music"),
    ("mimetypes/audio-x-opus+ogg.svg", "music"),
    ("mimetypes/audio-x-mpegurl.svg", "music"),
    ("mimetypes/audio-x-ms-wma.svg", "music"),
    ("mimetypes/video-x-generic.svg", "movie"),
    ("mimetypes/video-mp4.svg", "movie"),
    ("mimetypes/video-x-matroska.svg", "movie"),
    ("mimetypes/video-webm.svg", "movie"),
    ("mimetypes/video-quicktime.svg", "movie"),
    ("mimetypes/video-x-msvideo.svg", "movie"),
    ("mimetypes/video-mpeg.svg", "movie"),
    ("mimetypes/video-x-flv.svg", "movie"),
    ("mimetypes/video-ogg.svg", "movie"),
    ("mimetypes/video-x-ms-wmv.svg", "movie"),
    ("mimetypes/application-pdf.svg", "book"),
    ("mimetypes/application-epub+zip.svg", "book"),
    ("mimetypes/application-x-mobipocket-ebook.svg", "book"),
    ("mimetypes/application-vnd.comicbook+zip.svg", "book"),
    ("mimetypes/application-x-cbz.svg", "book"),
    ("mimetypes/application-x-cbr.svg", "book"),
    ("mimetypes/image-vnd.djvu.svg", "book"),
    ("mimetypes/x-office-document.svg", "file-text"),
    ("mimetypes/x-office-document-template.svg", "file-text"),
    ("mimetypes/application-msword.svg", "file-text"),
    ("mimetypes/application-rtf.svg", "file-text"),
    ("mimetypes/application-vnd.oasis.opendocument.text.svg", "file-text"),
    ("mimetypes/application-vnd.openxmlformats-officedocument.wordprocessingml.document.svg", "file-text"),
    ("mimetypes/text-markdown.svg", "file-text"),
    ("mimetypes/text-x-markdown.svg", "file-text"),
    ("mimetypes/text-x-readme.svg", "file-text"),
    ("mimetypes/text-x-log.svg", "file-text"),
    ("mimetypes/application-x-subrip.svg", "file-text"),
    ("mimetypes/text-vcard.svg", "file-text"),
    ("mimetypes/x-office-spreadsheet.svg", "table"),
    ("mimetypes/x-office-spreadsheet-template.svg", "table"),
    ("mimetypes/application-vnd.ms-excel.svg", "table"),
    ("mimetypes/application-vnd.oasis.opendocument.spreadsheet.svg", "table"),
    ("mimetypes/application-vnd.openxmlformats-officedocument.spreadsheetml.sheet.svg", "table"),
    ("mimetypes/text-csv.svg", "table"),
    ("mimetypes/x-office-presentation.svg", "presentation"),
    ("mimetypes/x-office-presentation-template.svg", "presentation"),
    ("mimetypes/application-vnd.ms-powerpoint.svg", "presentation"),
    ("mimetypes/application-vnd.oasis.opendocument.presentation.svg", "presentation"),
    (
        "mimetypes/application-vnd.openxmlformats-officedocument.presentationml.presentation.svg",
        "presentation",
    ),
    ("mimetypes/x-office-drawing.svg", "brush"),
    ("mimetypes/application-vnd.oasis.opendocument.graphics.svg", "brush"),
    ("mimetypes/x-office-calendar.svg", "calendar"),
    ("mimetypes/text-calendar.svg", "calendar"),
    ("mimetypes/x-office-address-book.svg", "contacts"),
    ("mimetypes/x-office-addressbook.svg", "contacts"),
    ("mimetypes/font-x-generic.svg", "fonts"),
    ("mimetypes/font-ttf.svg", "fonts"),
    ("mimetypes/font-otf.svg", "fonts"),
    ("mimetypes/application-x-font-ttf.svg", "fonts"),
    ("mimetypes/application-x-font-otf.svg", "fonts"),
    ("mimetypes/font-woff.svg", "fonts"),
    ("mimetypes/font-woff2.svg", "fonts"),
    ("mimetypes/text-x-script.svg", "code"),
    ("mimetypes/text-html.svg", "code"),
    ("mimetypes/application-xhtml+xml.svg", "code"),
    ("mimetypes/text-css.svg", "code"),
    ("mimetypes/text-javascript.svg", "code"),
    ("mimetypes/application-javascript.svg", "code"),
    ("mimetypes/application-json.svg", "code"),
    ("mimetypes/application-xml.svg", "code"),
    ("mimetypes/text-xml.svg", "code"),
    ("mimetypes/application-x-yaml.svg", "code"),
    ("mimetypes/text-x-python.svg", "code"),
    ("mimetypes/text-x-python3.svg", "code"),
    ("mimetypes/text-x-csrc.svg", "code"),
    ("mimetypes/text-x-chdr.svg", "code"),
    ("mimetypes/text-x-c++src.svg", "code"),
    ("mimetypes/text-x-c++hdr.svg", "code"),
    ("mimetypes/text-x-java.svg", "code"),
    ("mimetypes/text-x-rust.svg", "code"),
    ("mimetypes/text-x-go.svg", "code"),
    ("mimetypes/text-x-lua.svg", "code"),
    ("mimetypes/text-x-makefile.svg", "code"),
    ("mimetypes/text-x-cmake.svg", "code"),
    ("mimetypes/text-x-patch.svg", "code"),
    ("mimetypes/text-x-diff.svg", "code"),
    ("mimetypes/application-x-php.svg", "code"),
    ("mimetypes/text-x-sql.svg", "code"),
    ("mimetypes/application-sql.svg", "code"),
    ("mimetypes/text-x-tex.svg", "code"),
    ("mimetypes/application-x-shellscript.svg", "terminal-2"),
    ("mimetypes/text-x-shellscript.svg", "terminal-2"),
    ("mimetypes/application-x-perl.svg", "terminal-2"),
    ("mimetypes/application-x-ruby.svg", "terminal-2"),
    ("mimetypes/application-x-generic.svg", "app-window"),
    ("mimetypes/application-x-desktop.svg", "app-window"),
    ("mimetypes/application-vnd.appimage.svg", "app-window"),
    ("mimetypes/application-x-appimage.svg", "app-window"),
    ("mimetypes/application-x-ms-dos-executable.svg", "app-window"),
    ("mimetypes/application-x-msdownload.svg", "app-window"),
    ("mimetypes/application-x-msi.svg", "app-window"),
    ("mimetypes/application-x-ms-shortcut.svg", "app-window"),
    ("mimetypes/application-vnd.microsoft.portable-executable.svg", "app-window"),
    ("mimetypes/application-x-flatpak.svg", "app-window"),
    ("mimetypes/application-vnd.flatpak.ref.svg", "app-window"),
    ("mimetypes/application-vnd.flatpak.svg", "app-window"),
    ("mimetypes/application-x-sharedlib.svg", "box"),
    ("mimetypes/application-x-firmware.svg", "box"),
    ("mimetypes/application-x-object.svg", "box"),
    ("mimetypes/application-x-appliance.svg", "box"),
    ("mimetypes/application-certificate.svg", "key"),
    ("mimetypes/application-pgp-keys.svg", "key"),
    ("mimetypes/application-pgp-signature.svg", "key"),
    ("mimetypes/application-pkcs12.svg", "key"),
    ("mimetypes/application-x-x509-ca-cert.svg", "key"),
    ("mimetypes/text-uri-list.svg", "world"),
    ("mimetypes/application-x-mswinurl.svg", "world"),
    ("mimetypes/application-rss+xml.svg", "world"),
    ("mimetypes/application-x-sqlite3.svg", "database"),
    ("mimetypes/application-vnd.sqlite3.svg", "database"),
    ("places/computer.svg", "desktop"),
    ("places/user-desktop-symbolic.svg", "desktop"),
    ("places/go-home.svg", "home"),
    ("places/document-open-recent.svg", "clock"),
    ("places/folder-recent.svg", "clock"),
    ("places/user-bookmarks.svg", "folder"),
    ("places/drive-harddisk.svg", "server-2"),
    ("places/drive-harddisk-system.svg", "server-2"),
    ("places/drive-harddisk-usb.svg", "server-2"),
    ("places/drive-removable-media.svg", "server-2"),
    ("places/drive-removable-media-usb.svg", "server-2"),
    ("places/media-removable.svg", "server-2"),
    ("places/media-flash.svg", "server-2"),
    ("places/drive-optical.svg", "disc"),
    ("places/media-optical.svg", "disc"),
    ("places/user-trash-symbolic.svg", "trash-empty"),
    ("places/default-folder.svg", "folder"),
    ("places/emptytrash.svg", "trash-empty"),
    ("places/folder-desktop.svg", "desktop"),
    ("places/folder-documents.svg", "file-text"),
    ("places/folder-download.svg", "download"),
    ("places/folder-downloads.svg", "download"),
    ("places/folder-home.svg", "home"),
    ("places/folder-music.svg", "music"),
    ("places/folder-network.svg", "server-2"),
    ("places/folder-open.svg", "folder"),
    ("places/folder-pictures.svg", "photo"),
    ("places/folder-games.svg", "device-gamepad-2"),
    ("places/folder-projects.svg", "code"),
    ("places/folder-public.svg", "contacts"),
    ("places/folder-publicshare.svg", "contacts"),
    ("places/folder-remote.svg", "server-2"),
    ("places/folder-templates.svg", "templates"),
    ("places/folder-videos.svg", "movie"),
    ("places/folder.svg", "folder"),
    ("places/inode-directory.svg", "folder"),
    ("places/network-server.svg", "server-2"),
    ("places/network-workgroup.svg", "server-2"),
    ("places/trashcan_empty.svg", "trash-empty"),
    ("places/user-desktop.svg", "desktop"),
    ("places/user-home.svg", "home"),
    ("places/user-trash-full.svg", "trash-empty"),
    ("places/user-trash.svg", "trash-empty"),
]


os.makedirs(DEST, mode=0o755, exist_ok=True)
with open(os.path.join(DEST, "index.theme"), "w", encoding="utf-8") as f:
    f.write(INDEX_THEME)
for rel, glyph in ICONS:
    path = os.path.join(DEST, "scalable", rel)
    os.makedirs(os.path.dirname(path), mode=0o755, exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(iconify.tile(glyph, auto=False))

LINES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "line-icons")
tiles = {os.path.splitext(os.path.basename(rel))[0] for rel, _g in ICONS}
lines = 0
with open(os.path.join(LINES, "map.txt"), encoding="utf-8") as fh:
    for line in fh:
        parts = line.split()
        if len(parts) != 2 or line.startswith("#"):
            continue
        name, drawing = parts
        src = os.path.join(LINES, "tabler", drawing + ".svg")
        with open(src, encoding="utf-8") as f:
            svg = f.read()
        for n in (name, name + "-symbolic"):
            if n in tiles:
                continue
            path = os.path.join(DEST, "scalable", "actions", n + ".svg")
            os.makedirs(os.path.dirname(path), mode=0o755, exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                f.write(svg)
            lines += 1

for root, _dirs, files in os.walk(DEST):
    os.chmod(root, 0o755)
    for name in files:
        os.chmod(os.path.join(root, name), 0o644)

# NiiX-Light
light = os.path.join(os.path.dirname(os.path.abspath(DEST)), "NiiX-Light")
os.makedirs(light, mode=0o755, exist_ok=True)
with open(os.path.join(light, "index.theme"), "w", encoding="utf-8") as f:
    f.write(INDEX_THEME.replace("Name=NiiX\n", "Name=NiiX Light\n"))
os.chmod(os.path.join(light, "index.theme"), 0o644)
link = os.path.join(light, "scalable")
if os.path.islink(link):
    os.remove(link)
os.symlink("../NiiX/scalable", link)
print(len(ICONS) + lines)
