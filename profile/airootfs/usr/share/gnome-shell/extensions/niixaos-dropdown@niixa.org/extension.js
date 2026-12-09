import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const BUS_NAME = 'org.niixa.Dropdown';
const OBJECT_PATH = '/org/niixa/Dropdown';
const DBUS_INTERFACE = `<node>
  <interface name="org.niixa.Dropdown">
    <method name="Toggle"/>
    <method name="MoveNext">
      <arg type="s" name="terminal" direction="in"/>
    </method>
    <method name="Open">
      <arg type="s" name="directory" direction="in"/>
      <arg type="s" name="title" direction="in"/>
      <arg type="b" name="hold" direction="in"/>
      <arg type="as" name="command" direction="in"/>
    </method>
  </interface>
</node>`;

const TERMINAL = '/usr/local/bin/niix-term';
const ACTION_TRIES = 15;
const ACTION_RETRY_MS = 200;
const SLIDE_MS = 180;
const SETTLE_TRIES = 8;
const SETTLE_MS = 120;

function log(message) {
    console.log(`niixaOS Drop-down: ${message}`);
}

function warn(message) {
    console.warn(`niixaOS Drop-down: ${message}`);
}

function isDirectory(path) {
    return GLib.path_is_absolute(path) && GLib.file_test(path, GLib.FileTest.IS_DIR);
}

export default class NiixDropdownExtension extends Extension {
    enable() {
        this._alive = true;
        this._terminals = new Map();
        this._timeouts = new Set();
        this._configureSignal = GObject.signal_lookup('configure', Meta.Window.$gtype) !== 0;

        this._settings = this.getSettings();
        Main.wm.addKeybinding('niix-dropdown-toggle', this._settings,
            Meta.KeyBindingFlags.IGNORE_AUTOREPEAT,
            Shell.ActionMode.NORMAL | Shell.ActionMode.OVERVIEW,
            () => this._toggle());

        this._windowCreatedId = global.display.connect('window-created',
            (_display, win) => this._windowCreated(win));
        this._monitorsChangedId = Main.layoutManager.connect('monitors-changed',
            () => this._monitorsChanged());
        this._mapId = global.window_manager.connect('map',
            (_wm, actor) => this._windowMapped(actor));
        this._sizeChangedId = global.window_manager.connect('size-changed',
            (_wm, actor) => this._sizeChanged(actor));

        this._dbus = Gio.DBusExportedObject.wrapJSObject(DBUS_INTERFACE, this);
        this._dbus.export(Gio.DBus.session, OBJECT_PATH);
        this._busNameId = Gio.bus_own_name_on_connection(Gio.DBus.session, BUS_NAME,
            Gio.BusNameOwnerFlags.REPLACE, null, null);
    }

    disable() {
        this._alive = false;

        Main.wm.removeKeybinding('niix-dropdown-toggle');
        if (this._heightId)
            GLib.source_remove(this._heightId);
        this._heightId = 0;

        Gio.bus_unown_name(this._busNameId);
        this._dbus.unexport();
        this._dbus = null;

        global.display.disconnect(this._windowCreatedId);
        Main.layoutManager.disconnect(this._monitorsChangedId);
        global.window_manager.disconnect(this._mapId);
        global.window_manager.disconnect(this._sizeChangedId);

        for (const id of this._timeouts)
            GLib.source_remove(id);
        this._timeouts.clear();

        for (const term of [...this._terminals.values()])
            this._close(term);
        this._terminals.clear();
        this._settings = null;
    }

    Toggle() {
        this._toggle();
    }

    MoveNext(busName) {
        const count = Main.layoutManager.monitors.length;
        const term = [...this._terminals.values()].find(t => t.busName === busName);
        if (!term || !term.win || term.hidden || count < 2)
            return;
        const from = term.index;
        const to = (from + 1) % count;
        const other = this._terminals.get(to);

        this._terminals.delete(from);
        term.index = to;
        this._terminals.set(to, term);
        if (other) {
            other.index = from;
            this._terminals.set(from, other);
            if (other.win && !other.hidden)
                this._move(other);
        }
        this._show(term);
        this._move(term);
    }

    Open(directory, title, hold, command) {
        if (!this._usable())
            return;
        const dir = isDirectory(directory) ? directory : '';
        const tab = {dir, title, hold, argv: command};
        const index = this._pointerMonitor();
        const term = this._terminals.get(index);

        if (!term) {
            this._launch(index, tab);
            return;
        }
        const wantsTab = dir !== '' || command.length > 0;
        if (!term.ready) {
            if (wantsTab)
                term.queue.push(tab);
            return;
        }
        if (wantsTab) {
            term.hidden = false;
            this._action(term, 'open', this._tabParam(tab));
        } else if (term.hidden || !term.win) {
            this._reveal(term);
        } else {
            this._show(term);
        }
    }

    _usable() {
        if (!this._alive || Main.sessionMode.isLocked)
            return false;
        if (!GLib.file_test(TERMINAL, GLib.FileTest.IS_EXECUTABLE)) {
            Main.notifyError('The terminal is missing', `${TERMINAL} is not installed`);
            return false;
        }
        return true;
    }

    _pointerMonitor() {
        const index = global.display.get_current_monitor();
        return index >= 0 ? index : Main.layoutManager.primaryIndex;
    }

    _toggle() {
        if (!this._usable())
            return;
        const index = this._pointerMonitor();
        const term = this._terminals.get(index);
        if (!term) {
            this._launch(index, null);
            return;
        }
        if (term.hiding)
            return;
        if (term.hidden) {
            this._reveal(term);
            return;
        }
        if (!term.win) {
            if (term.ready)
                this._reveal(term);
            return;
        }
        if (Main.overview.visible || this._covered(term))
            this._show(term);
        else
            this._hide(term);
    }

    _covered(term) {
        const focus = global.display.focus_window;
        return Boolean(focus) && focus !== term.win && focus.is_fullscreen() &&
            focus.get_monitor() === term.win.get_monitor();
    }

    _tabParam(tab) {
        return new GLib.Variant('(ssbas)', [tab.dir, tab.title, tab.hold, tab.argv]);
    }

    _launch(index, tab) {
        const busName = `org.niixa.Terminal.S${index}_${GLib.get_monotonic_time()}`;
        const argv = [TERMINAL, '--bus-name', busName,
            '--dir', tab?.dir || GLib.get_home_dir()];
        if (tab?.argv.length) {
            if (tab.title)
                argv.push('--title', tab.title);
            if (tab.hold)
                argv.push('--hold');
            argv.push('--', ...tab.argv);
        }

        const launcher = Gio.SubprocessLauncher.new(Gio.SubprocessFlags.NONE);
        launcher.set_cwd(GLib.get_home_dir());

        const term = {
            index, busName, path: `/${busName.replaceAll('.', '/')}`,
            client: null, proc: null, pid: 0, win: null, winIds: [],
            queue: [], ready: false, placed: false, hidden: false, hiding: false, maximized: false,
            moving: false,
        };
        try {
            term.client = Meta.WaylandClient.new_subprocess(global.context, launcher, argv);
            term.proc = term.client.get_subprocess();
        } catch (e) {
            warn(`could not start the terminal: ${e.message}`);
            Main.notifyError('The terminal could not start', e.message);
            return;
        }

        const id = term.proc.get_identifier();
        term.pid = id ? parseInt(id, 10) : 0;
        this._terminals.set(index, term);
        log(`terminal for screen ${index} started (pid ${term.pid})`);

        term.proc.wait_async(null, (proc, result) => {
            try {
                proc.wait_finish(result);
            } catch (e) {
                warn(e.message);
            }
            this._forget(term);
        });
    }

    _action(term, name, param = null, tries = 0) {
        const params = param ? [param] : [];
        Gio.DBus.session.call(term.busName, term.path, 'org.gtk.Actions', 'Activate',
            new GLib.Variant('(sava{sv})', [name, params, {}]), null,
            Gio.DBusCallFlags.NONE, -1, null, (connection, result) => {
                try {
                    connection.call_finish(result);
                } catch (e) {
                    const starting = e.matches(Gio.DBusError, Gio.DBusError.SERVICE_UNKNOWN) ||
                        e.matches(Gio.DBusError, Gio.DBusError.UNKNOWN_METHOD) ||
                        e.matches(Gio.DBusError, Gio.DBusError.UNKNOWN_OBJECT);
                    if (starting && tries < ACTION_TRIES && this._terminals.get(term.index) === term)
                        this._later(ACTION_RETRY_MS, () => this._action(term, name, param, tries + 1));
                    else
                        warn(`${name}: ${e.message}`);
                }
            });
    }

    _owns(term, win) {
        return term.client.owns_window(win) || (term.pid > 0 && win.get_pid() === term.pid);
    }

    _windowCreated(win) {
        for (const term of this._terminals.values()) {
            if (term.win || !this._owns(term, win))
                continue;
            this._adopt(term, win);
            return;
        }
    }

    _adopt(term, win) {
        term.win = win;
        term.placed = false;
        const actor = win.get_compositor_private();
        if (actor)
            Main.wm.skipNextEffect(actor);
        win.hide_from_window_list();

        term.winIds.push(win.connect('unmanaged', () => this._detach(term)));
        if (this._configureSignal) {
            term.winIds.push(win.connect('configure', (_win, config) => {
                if (term.maximized)
                    return;
                const rect = this._rect(term.index);
                config.set_position(rect.x, rect.y);
                config.set_size(rect.width, rect.height);
            }));
        }
    }

    _detach(term) {
        if (term.win) {
            for (const id of term.winIds)
                term.win.disconnect(id);
        }
        term.winIds = [];
        term.win = null;
        term.placed = false;
    }

    _windowMapped(actor) {
        const win = actor?.meta_window;
        if (!win)
            return;
        for (const term of this._terminals.values()) {
            if (term.win !== win || term.placed)
                continue;
            term.placed = true;
            term.ready = true;
            term.hidden = false;
            if (term.maximized && !win.is_maximized())
                win.maximize();
            this._show(term);
            this._slideIn(actor);
            for (const tab of term.queue.splice(0))
                this._action(term, 'open', this._tabParam(tab));
            return;
        }
    }

    _sizeChanged(actor) {
        const win = actor?.meta_window;
        if (!win)
            return;
        for (const term of this._terminals.values()) {
            if (term.win !== win || !term.placed || term.hidden)
                continue;
            if (win.is_maximized())
                return;
            const rect = this._rect(term.index);
            const frame = win.get_frame_rect();
            if (term.moving || frame.x !== rect.x || frame.y !== rect.y || frame.width !== rect.width)
                win.move_resize_frame(false, rect.x, rect.y, rect.width, rect.height);
            else if (frame.height !== rect.height)
                this._rememberHeight(term.index, frame.height);
            return;
        }
    }

    _move(term) {
        term.moving = true;
        this._place(term);
        this._settle(term, SETTLE_TRIES);
    }

    _settle(term, tries) {
        this._later(SETTLE_MS, () => {
            const win = term.win;
            if (!win || term.hidden || this._terminals.get(term.index) !== term) {
                term.moving = false;
                return;
            }
            const rect = this._rect(term.index);
            const frame = win.get_frame_rect();
            const settled = win.is_maximized()
                ? win.get_monitor() === this._monitor(term.index)
                : frame.x === rect.x && frame.y === rect.y &&
                  frame.width === rect.width && frame.height === rect.height;
            if (settled || tries <= 0) {
                term.moving = false;
                return;
            }
            this._place(term);
            this._settle(term, tries - 1);
        });
    }

    _rememberHeight(index, height) {
        const area = Main.layoutManager.getWorkAreaForMonitor(this._monitor(index));
        const share = Math.min(1, Math.max(0.1, height / area.height));
        if (Math.abs(share - this._settings.get_double('height')) <= 0.002)
            return;
        if (this._heightId)
            GLib.source_remove(this._heightId);
        this._heightId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 300, () => {
            this._heightId = 0;
            this._settings.set_double('height', share);
            return GLib.SOURCE_REMOVE;
        });
    }

    _monitor(index) {
        return index < Main.layoutManager.monitors.length ? index : Main.layoutManager.primaryIndex;
    }

    _rect(index) {
        const area = Main.layoutManager.getWorkAreaForMonitor(this._monitor(index));
        const share = this._settings.get_double('height');
        return {
            x: area.x,
            y: area.y,
            width: area.width,
            height: Math.max(200, Math.round(area.height * share)),
        };
    }

    _place(term) {
        const win = term.win;
        if (win.is_maximized()) {
            const monitor = this._monitor(term.index);
            if (win.get_monitor() !== monitor)
                win.move_to_monitor(monitor);
            return;
        }
        const rect = this._rect(term.index);
        win.move_resize_frame(false, rect.x, rect.y, rect.width, rect.height);
    }

    _show(term) {
        const win = term.win;
        if (Main.overview.visible)
            Main.overview.hide();
        this._place(term);
        win.unmake_above();
        win.make_above();
        if (!win.is_on_all_workspaces())
            win.stick();
        Main.activateWindow(win);
    }

    _slideIn(actor) {
        actor.remove_all_transitions();
        actor.set({opacity: 255, scale_x: 1, scale_y: 1});
        actor.translation_y = -actor.height;
        actor.ease({
            translation_y: 0,
            duration: SLIDE_MS,
            mode: Clutter.AnimationMode.EASE_OUT_CUBIC,
        });
    }

    _hide(term) {
        term.maximized = term.win.is_maximized();
        term.hidden = true;
        const actor = term.win.get_compositor_private();
        if (!actor) {
            this._action(term, 'hide');
            return;
        }
        term.hiding = true;
        Main.wm.skipNextEffect(actor);
        actor.ease({
            translation_y: -actor.height,
            duration: SLIDE_MS,
            mode: Clutter.AnimationMode.EASE_IN_CUBIC,
            onStopped: () => {
                term.hiding = false;
                if (!this._alive)
                    return;
                if (term.hidden)
                    this._action(term, 'hide');
                else
                    actor.translation_y = 0;
            },
        });
    }

    _reveal(term) {
        term.hidden = false;
        this._action(term, 'show');
    }

    _monitorsChanged() {
        const count = Main.layoutManager.monitors.length;
        for (const term of this._terminals.values()) {
            if (!term.win || term.hidden)
                continue;
            if (term.index >= count)
                this._hide(term);
            else
                this._place(term);
        }
    }

    _later(ms, callback) {
        const id = GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
            this._timeouts.delete(id);
            if (this._alive)
                callback();
            return GLib.SOURCE_REMOVE;
        });
        this._timeouts.add(id);
    }

    _forget(term) {
        if (this._terminals.get(term.index) === term)
            this._terminals.delete(term.index);
        this._detach(term);
        term.queue = [];
    }

    _close(term) {
        const win = term.win;
        const proc = term.proc;
        this._forget(term);
        try {
            if (win)
                win.delete(global.get_current_time());
            else
                proc?.send_signal(15);
        } catch (e) {
            warn(e.message);
        }
    }
}
