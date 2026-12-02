import * as UnlockDialog from 'resource:///org/gnome/shell/ui/unlockDialog.js';
import {Extension, InjectionManager} from 'resource:///org/gnome/shell/extensions/extension.js';

// Keep a light dim so the clock and prompt stay readable over the video.
const BRIGHTNESS = 0.85;

export default class NoLockBlurExtension extends Extension {
    enable() {
        this._injections = new InjectionManager();
        this._injections.overrideMethod(UnlockDialog.UnlockDialog.prototype, '_updateBackgroundEffects',
            () => function () {
                for (const widget of this._backgroundGroup) {
                    const effect = widget.get_effect('blur');
                    if (effect)
                        effect.set({brightness: BRIGHTNESS, radius: 0});
                }
            });
    }

    disable() {
        // Kept enabled in unlock-dialog mode on purpose, so the override survives locking.
        this._injections.clear();
        this._injections = null;
    }
}
