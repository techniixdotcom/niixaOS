import subprocess

from gi.repository import GObject, Nautilus

TERMINAL = "/usr/local/bin/niix-terminal"


def local_dir(item):
    try:
        if not item.is_directory():
            return None
        location = item.get_location()
        return location.get_path() if location is not None else None
    except Exception:  # noqa: BLE001 - never break Files' menu
        return None


def open_here(_menu_item, path):
    try:
        subprocess.Popen(
            [TERMINAL, "--dir", path],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except OSError:
        pass


def menu_item(name, path):
    item = Nautilus.MenuItem(name=name, label="Open Terminal Here", icon="utilities-terminal")
    item.connect("activate", open_here, path)
    return [item]


class NiixTerminalHere(GObject.GObject, Nautilus.MenuProvider):
    def get_file_items(self, *args):
        files = args[-1]
        if len(files) != 1:
            return []
        path = local_dir(files[0])
        return menu_item("NiixTerminalHere::folder", path) if path else []

    def get_background_items(self, *args):
        path = local_dir(args[-1])
        return menu_item("NiixTerminalHere::background", path) if path else []
