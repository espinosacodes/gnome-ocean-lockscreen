import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

// How long the display stays on after locking while plugged in.
const STAY_ON_MINUTES = 10;
const INHIBIT_FLAG_IDLE = 8;

export default class LockStayOnExtension extends Extension {
    enable() {
        this._cookie = null;
        this._pending = false;
        this._timeoutId = 0;
        this._usedThisLock = false;

        this._upower = Gio.DBusProxy.new_for_bus_sync(Gio.BusType.SYSTEM,
            Gio.DBusProxyFlags.NONE, null, 'org.freedesktop.UPower',
            '/org/freedesktop/UPower', 'org.freedesktop.UPower', null);
        this._upowerId = this._upower.connect('g-properties-changed', () => {
            if (this._onBattery())
                this._release();
        });
        this._modeId = Main.sessionMode.connect('updated', () => this._sync());
        this._sync();
    }

    disable() {
        // Kept enabled in unlock-dialog mode on purpose, so it can act while locked.
        Main.sessionMode.disconnect(this._modeId);
        this._upower.disconnect(this._upowerId);
        this._upower = null;
        this._release();
    }

    _onBattery() {
        return this._upower?.get_cached_property('OnBattery')?.unpack() ?? false;
    }

    _sync() {
        if (!Main.sessionMode.isLocked) {
            this._usedThisLock = false;
            this._release();
        } else if (!this._usedThisLock && !this._onBattery()) {
            this._usedThisLock = true;
            this._hold();
        }
    }

    _hold() {
        this._pending = true;
        Gio.DBus.session.call('org.gnome.SessionManager', '/org/gnome/SessionManager',
            'org.gnome.SessionManager', 'Inhibit',
            new GLib.Variant('(susu)', [this.uuid, 0, 'Keep display on after locking', INHIBIT_FLAG_IDLE]),
            new GLib.VariantType('(u)'), Gio.DBusCallFlags.NONE, -1, null,
            (conn, res) => {
                try {
                    const [cookie] = conn.call_finish(res).deepUnpack();
                    if (this._pending)
                        this._cookie = cookie;
                    else
                        this._uninhibit(cookie);
                } catch (e) {
                    console.error(`[lock-stay-on] Inhibit failed: ${e.message}`);
                }
                this._pending = false;
            });
        this._timeoutId = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, STAY_ON_MINUTES * 60, () => {
            this._timeoutId = 0;
            this._release();
            return GLib.SOURCE_REMOVE;
        });
    }

    _release() {
        if (this._timeoutId) {
            GLib.source_remove(this._timeoutId);
            this._timeoutId = 0;
        }
        this._pending = false;
        if (this._cookie !== null) {
            this._uninhibit(this._cookie);
            this._cookie = null;
        }
    }

    _uninhibit(cookie) {
        Gio.DBus.session.call('org.gnome.SessionManager', '/org/gnome/SessionManager',
            'org.gnome.SessionManager', 'Uninhibit', new GLib.Variant('(u)', [cookie]),
            null, Gio.DBusCallFlags.NONE, -1, null, null);
    }
}
