#!/usr/bin/env python3
import gzip
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "profile", "airootfs")
SHARE = os.path.join(ROOT, "usr", "share")
CREDITS = ("LICENSE", "AUTHORS", "ATTRIBUTION.md")

BLUES = (
    "4cc2ff",
    "60cdff",
    "3daee9",
    "3daee6",
    "93cee9",
    "37a4f5",
    "1e92ff",
    "0078d4",
    "0067c0",
    "005fb8",
    "4cc8ff",
    "1ab9ff",
    "3daeef",
    "8ab4f8",
    "0c6395",
    "3476cf",
    "3281ea",
)
ACCENT = "ff0a6c"
DARK = dict.fromkeys(BLUES, ACCENT)
TEXT = {".svg", ".svgz", ".qml", ".js", ".colors", ".kvconfig", ".json", ".xml", ""}
HEX6 = re.compile(r"#([0-9a-fA-F]{6})(?![0-9a-fA-F])")
HEX_RGBA = re.compile(r"#([0-9a-fA-F]{6})(?=(?:[0-9a-fA-F]{2})?(?![0-9a-fA-F]))")


def read(path):
    if path.endswith(".svgz"):
        with gzip.open(path, "rb") as fh:
            return fh.read().decode("utf-8")
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if path.endswith(".svgz"):
        with gzip.GzipFile(path, "wb", mtime=0) as fh:
            fh.write(text.encode("utf-8"))
    else:
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)


def swap_hex(text, table, rgba):
    def one(m):
        new = table.get(m.group(1).lower())
        if not new:
            return m.group(0)
        old = m.group(1)
        return "#" + (new.upper() if old.isupper() else new)

    return (HEX_RGBA if rgba else HEX6).sub(one, text)


TAG = re.compile(r"<[A-Za-z][^<>]*?>", re.S)
ATTR = re.compile(r'(\s+)([A-Za-z_:][-\w:.]*)(\s*=\s*)("[^"]*"|\'[^\']*\')')


def drop_duplicate_attributes(text):
    def tag(m):
        seen = set()

        def attr(a):
            name = a.group(2)
            if name in seen:
                return ""
            seen.add(name)
            return a.group(0)

        return ATTR.sub(attr, m.group(0))

    return TAG.sub(tag, text)


def recolour_file(path, table, rgba=False):
    name = os.path.basename(path)
    if os.path.islink(path) or os.path.splitext(name)[1].lower() not in TEXT:
        return
    try:
        text = read(path)
    except (UnicodeDecodeError, OSError):
        return
    new = swap_hex(text, table, rgba)
    if name.endswith(".svg"):
        new = drop_duplicate_attributes(new)
    if new != text:
        write(path, new)


def fresh_copy(src, dest):
    if os.path.lexists(dest):
        shutil.rmtree(dest) if os.path.isdir(dest) and not os.path.islink(dest) else os.remove(dest)
    shutil.copytree(src, dest, symlinks=True)
    return dest


def credit(repo, dest):
    for name in CREDITS:
        shutil.copyfile(os.path.join(repo, name), os.path.join(dest, name))


def kvantum(repo):
    dest = fresh_copy(
        os.path.join(repo, "Kvantum", "Windows-modern"), os.path.join(SHARE, "Kvantum", "Windows-modern")
    )
    for name in os.listdir(dest):
        recolour_file(os.path.join(dest, name), DARK, rgba=True)
    credit(repo, dest)
    return [dest]


def main(argv):
    if len(argv) != 1:
        print("usage: build/import-windows-modern.py KDE-WINDOWS-MODERN-FOLDER", file=sys.stderr)
        return 2
    repo = os.path.abspath(argv[0])
    for part in (("Kvantum", "Windows-modern"),):
        if not os.path.isdir(os.path.join(repo, *part)):
            print("not a KDE-Windows-Modern folder (no %s): %s" % ("/".join(part), repo), file=sys.stderr)
            return 1
    for part in (kvantum,):
        for dest in part(repo):
            print(os.path.relpath(dest, ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
