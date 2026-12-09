#!/usr/bin/env python3
import colorsys
import os
import re
import sys

USAGE = """\
Usage:
  apply-look.py ROOT [PRESET]
  apply-look.py --preview PRESET
  apply-look.py --check DIR
"""

HERE = os.path.dirname(os.path.abspath(__file__))
LOOK = os.path.join(HERE, "look")
REFERENCE = "pink"

TEXT_PLACES = [
    "etc",
    "usr/local",
    "usr/share/plymouth/themes/niix",
    "usr/share/gnome-shell/theme",
    "usr/share/gnome-background-properties",
    "usr/share/Kvantum/Windows-modern",
]
PICTURES = [
    "usr/share/backgrounds/niix",
    "usr/share/plymouth/themes/niix",
    "usr/local/share/niix/limine-menu.png",
    "usr/share/pixmaps/niixarch-logo.png",
]
TEXT_SUFFIXES = {
    "",
    ".css",
    ".conf",
    ".jsonc",
    ".json",
    ".js",
    ".py",
    ".sh",
    ".script",
    ".ini",
    ".toml",
    ".desktop",
    ".rules",
    ".hook",
    ".txt",
    ".cfg",
    ".plymouth",
    ".service",
    ".xml",
    ".svg",
    ".colors",
    ".colorscheme",
    ".profile",
    ".qml",
    ".kvconfig",
    ".lua",
    ".rasi",
}
PICTURE_SUFFIXES = {".png", ".jpg", ".jpeg"}
MAX_TEXT = 4 * 1024 * 1024

NOT_ACCENT = {
    "ff7a8a",
    "ff3b6b",
    "ff5c85",
    "e01b24",
    "c01c28",
    "d61f2d",
    "e13340",
    "e02a37",
    "ff6b81",
    "a11722",
    "fa4b5a",
    "ff509b",
    "da4453",
    "ec407a",
    "e81123",
    "f1707a",
    "c42b1c",
}
CHECK_SKIP = ("/widgets/monitor.svg", "/contents/previews/")


def read_look(path=LOOK):
    preset, table = None, {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("PRESET="):
                preset = line.split("=", 1)[1].strip()
                continue
            parts = [p.strip() for p in line.split("|")]
            if len(parts) != 4:
                raise SystemExit(f"apply-look: bad preset line: {line}")
            name, accent, second, gnome = parts
            for c in (accent, second):
                if not re.fullmatch(r"#[0-9a-fA-F]{6}", c):
                    raise SystemExit(f"apply-look: {name}: {c} is not a #rrggbb colour")
            table[name] = (accent.lower(), second.lower(), gnome)
    if REFERENCE not in table:
        raise SystemExit(f"apply-look: the reference preset '{REFERENCE}' is missing from {path}")
    return preset, table


# Colour arithmetic
def rgb(hexcode):
    h = hexcode.lstrip("#")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def hexcode(c):
    return "#" + "".join(f"{max(0, min(255, round(x))):02x}" for x in c)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def luminance(c):
    def ch(x):
        x /= 255
        return x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4

    r, g, b = (ch(x) for x in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast_white(c):
    return 1.05 / (luminance(c) + 0.05)


def darker(c, amount):
    h, l, s = colorsys.rgb_to_hls(*(x / 255 for x in c))
    return tuple(x * 255 for x in colorsys.hls_to_rgb(h, max(0.0, l - amount), s))


def button_colour(accent):
    c = accent
    for _ in range(100):
        if contrast_white(c) >= 4.6:
            return c
        c = darker(c, 0.01)
    return c


WHITE = (255, 255, 255)


def derived(accent_hex, second_hex):
    a, s = rgb(accent_hex), rgb(second_hex)
    button = button_colour(a)
    return {
        "accent": a,
        "accent_text": mix(a, WHITE, 0.30),
        "accent_hover": mix(a, WHITE, 0.15),
        "button": button,
        "button_hover": darker(button, 0.035),
        "button_active": darker(button, 0.05),
        "second": s,
        "second_text": mix(s, WHITE, 0.35),
    }


REFERENCE_VALUES = {
    "accent": "#ff0a6c",
    "accent_text": "#ff0a6c",
    "accent_hover": "#ff0a6c",
    "button": "#ff0a6c",
    "button_hover": "#d40055",
    "button_active": "#cc0052",
    "second": "#0aff9e",
    "second_text": "#5cffbf",
}


def replacements(preset, table):
    accent, second, gnome = table[preset]
    new = {k: hexcode(v) for k, v in derived(accent, second).items()}
    new["accent"], new["second"] = accent, second
    pairs = [(rgb(REFERENCE_VALUES[k]), rgb(new[k])) for k in REFERENCE_VALUES]
    return pairs, table[REFERENCE][2], gnome


def compile_rules(pairs, old_gnome, new_gnome):
    rules = []
    for old, new in pairs:
        oh = "".join(f"{x:02x}" for x in old)
        nh = "".join(f"{x:02x}" for x in new)
        rules.append(
            (
                re.compile(rf"(?<![0-9A-Za-z]){oh}(?![0-9A-Za-z])", re.I),
                lambda m, nh=nh: nh.upper() if m.group(0).isupper() else nh,
            )
        )
        rules.append(
            (
                re.compile(rf"(?<=#){oh}(?=[0-9a-f]{{2}}(?![0-9A-Za-z]))", re.I),
                lambda m, nh=nh: nh.upper() if m.group(0).isupper() else nh,
            )
        )
        for sep in (",", ";"):
            pat = rf"(?<![\d.]){old[0]}(\s*){re.escape(sep)}(\s*){old[1]}(\s*){re.escape(sep)}(\s*){old[2]}(?![\d.])"
            rules.append(
                (
                    re.compile(pat),
                    lambda m, new=new, sep=sep: (
                        f"{new[0]}{m.group(1)}{sep}{m.group(2)}{new[1]}{m.group(3)}{sep}{m.group(4)}{new[2]}"
                    ),
                )
            )
    if new_gnome != old_gnome:
        rules.append(
            (re.compile(rf"accent-color\s*=\s*'{old_gnome}'"), lambda m: f"accent-color='{new_gnome}'")
        )
        rules.append((re.compile(rf"--accent-{old_gnome}\b"), lambda m: f"--accent-{new_gnome}"))
    return rules


def text_files(root):
    for place in TEXT_PLACES:
        top = os.path.join(root, place)
        if os.path.isfile(top):
            yield top
            continue
        for dirpath, _dirs, files in os.walk(top):
            for name in files:
                yield os.path.join(dirpath, name)


def is_text(path):
    if os.path.islink(path) or not os.path.isfile(path):
        return False
    if os.path.splitext(path)[1].lower() not in TEXT_SUFFIXES or os.path.getsize(path) > MAX_TEXT:
        return False
    with open(path, "rb") as f:
        return b"\0" not in f.read(8192)


def recolour_text(root, rules):
    changed = 0
    for path in text_files(root):
        if not is_text(path):
            continue
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except (UnicodeDecodeError, OSError):
            continue
        new = text
        for pattern, repl in rules:
            new = pattern.sub(repl, new)
        if new != text:
            mode = os.stat(path).st_mode
            with open(path, "w", encoding="utf-8") as f:
                f.write(new)
            os.chmod(path, mode)
            changed += 1
    return changed


def hue_of(c):
    return colorsys.rgb_to_hls(*(x / 255 for x in c))[0] * 360


def recolour_pictures(root, preset, table):
    try:
        from PIL import Image
    except ImportError:
        print("apply-look: Pillow is missing - the pictures stay in the reference colours")
        return 0
    ref_accent, ref_second, _ = table[REFERENCE]
    accent, second, _ = table[preset]
    shifts = []
    for old, new in ((ref_accent, accent), (ref_second, second)):
        ho, lo, so = colorsys.rgb_to_hls(*(x / 255 for x in rgb(old)))
        hn, ln, sn = colorsys.rgb_to_hls(*(x / 255 for x in rgb(new)))
        shifts.append((ho, 40 / 360, hn, sn / so if so else 1.0, ln / lo if lo else 1.0))

    def smooth(edge0, edge1, x):
        t = min(1.0, max(0.0, (x - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)

    def shift(px):
        r, g, b = px[:3]
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        if s < 0.06:
            return px
        for ho, width, hn, sf, lf in shifts:
            d = min(abs(h - ho), 1 - abs(h - ho))
            if d > width:
                continue
            nh = (hn + ((h - ho + 0.5) % 1 - 0.5)) % 1
            nl = min(1.0, l * lf) if lf <= 1 else l + (1 - l) * min(1.0, l * (lf - 1))
            nr, ng, nb = colorsys.hls_to_rgb(nh, nl, min(1.0, s * sf))
            w = smooth(0.06, 0.30, s) * (1.0 - smooth(0.7 * width, width, d))
            out = (
                round(r + (nr * 255 - r) * w),
                round(g + (ng * 255 - g) * w),
                round(b + (nb * 255 - b) * w),
            )
            return out + tuple(px[3:])
        return px

    count = 0
    for place in PICTURES:
        top = os.path.join(root, place)
        paths = (
            [top]
            if os.path.isfile(top)
            else [os.path.join(d, n) for d, _s, fs in os.walk(top) for n in fs]
            if os.path.isdir(top)
            else []
        )
        for path in paths:
            if os.path.splitext(path)[1].lower() not in PICTURE_SUFFIXES or os.path.islink(path):
                continue
            try:
                im = Image.open(path)
                im.load()
            except OSError:
                continue
            alpha = "A" in im.mode or "transparency" in im.info
            work = im.convert("RGBA" if alpha else "RGB")
            pixels = work.get_flattened_data() if hasattr(work, "get_flattened_data") else work.getdata()
            cache = {}
            data = []
            for p in pixels:
                q = cache.get(p)
                if q is None:
                    q = cache[p] = shift(p)
                data.append(q)
            out = Image.new(work.mode, work.size)
            out.putdata(data)
            st = os.stat(path)
            kwargs = {"quality": 95} if path.lower().endswith((".jpg", ".jpeg")) else {}
            out.save(path, **kwargs)
            os.chmod(path, st.st_mode)
            count += 1
    return count


def preview(preset, table):
    accent, second, gnome = table[preset]
    d = derived(accent, second)
    d["accent"], d["second"] = rgb(accent), rgb(second)
    print(f"{preset}  (GNOME accent: {gnome})")
    for k in REFERENCE_VALUES:
        c = d[k]
        extra = f"  white text {contrast_white(c):.2f}:1" if k.startswith("button") else ""
        print(f"  {k:14} {hexcode(c)}{extra}")


def check(top, table):
    known = {v.lstrip("#") for v in REFERENCE_VALUES.values()} | NOT_ACCENT
    ref_hue = hue_of(rgb(table[REFERENCE][0]))
    found = {}
    hexre = re.compile(r"(?<![0-9A-Za-z&])#?([0-9a-fA-F]{6})(?![0-9A-Za-z])")
    for dirpath, _dirs, files in os.walk(top):
        if "/.git" in dirpath or "/vendor" in dirpath:
            continue
        for name in files:
            path = os.path.join(dirpath, name)
            if any(skip in path for skip in CHECK_SKIP):
                continue
            if not is_text(path):
                continue
            try:
                text = open(path, encoding="utf-8").read()
            except (UnicodeDecodeError, OSError):
                continue
            for m in hexre.finditer(text):
                h = m.group(1).lower()
                if h in known or not m.group(0).startswith("#"):
                    continue
                c = rgb(h)
                hh, l, s = colorsys.rgb_to_hls(*(x / 255 for x in c))
                d = min(abs(hh * 360 - ref_hue), 360 - abs(hh * 360 - ref_hue))
                if s > 0.6 and 0.3 < l < 0.8 and d < 20:
                    found.setdefault(h, set()).add(os.path.relpath(path, top))
    for h, paths in sorted(found.items()):
        print(f"#{h}: {', '.join(sorted(paths))}")
    return 1 if found else 0


def main(argv):
    preset, table = read_look()
    if len(argv) >= 2 and argv[0] == "--preview":
        if argv[1] not in table:
            raise SystemExit(f"apply-look: unknown preset {argv[1]} (have: {', '.join(table)})")
        preview(argv[1], table)
        return 0
    if len(argv) >= 2 and argv[0] == "--check":
        return check(argv[1], table)
    if not argv:
        print(USAGE.strip())
        return 2
    root = argv[0]
    preset = argv[1] if len(argv) > 1 else (os.environ.get("NIIX_LOOK") or preset or REFERENCE)
    if preset not in table:
        raise SystemExit(f"apply-look: unknown preset '{preset}' (have: {', '.join(table)})")
    if preset == REFERENCE:
        print(f"apply-look: {preset} - the colours as they are")
        return 0
    if not os.path.isdir(os.path.join(root, "usr")):
        raise SystemExit(f"apply-look: {root} doesn't look like a system root")
    pairs, old_gnome, new_gnome = replacements(preset, table)
    texts = recolour_text(root, compile_rules(pairs, old_gnome, new_gnome))
    pictures = recolour_pictures(root, preset, table)
    print(f"apply-look: {preset} - {texts} files and {pictures} pictures recoloured")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
