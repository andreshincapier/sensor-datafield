import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! A touchscreen editor for the advertised name, within the field's on-device settings.
//! The Edge 850 simulator crashes when these settings open the native TextPicker.
class BleNameEditor extends WatchUi.View {
    const EDIT_ROW = 5;
    const ACTION_ROW = 6;
    const MAX_NAME = 64;     // same limit as the Connect IQ settings
    const KEY_BG = 0xE9E9E9;
    const KEY_PRESSED = 0xC9E1D5;
    const SAVE_BG = 0x23644D;

    hidden var mItem as WatchUi.MenuItem;
    hidden var mId as String;
    hidden var mTitle as String;
    hidden var mName as String;
    hidden var mAuto as String;
    hidden var mKeys as Array<Array<String> >;
    hidden var mSaveFailed as Boolean = false;
    hidden var mPressedRow as Number = -1;
    hidden var mPressedColumn as Number = -1;
    hidden var mWidth as Number = 0;
    hidden var mKeyboardTop as Number = 0;
    hidden var mKeyHeight as Number = 0;

    function initialize(item as WatchUi.MenuItem, id as String) {
        View.initialize();
        mItem = item;
        mId = id;
        mTitle = Str.s(id.equals("di2Name") ? Rez.Strings.sDi2Name : Rez.Strings.sPowerName);
        mName = Cfg.name(id);
        mAuto = Str.s(Rez.Strings.vAuto);
        mKeys = [
            ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
            ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"],
            ["A", "S", "D", "F", "G", "H", "J", "K", "L"],
            ["Z", "X", "C", "V", "B", "N", "M"],
            ["-", "_", ".", ":", "/", "+", "(", ")", "#", "&"],
            [Str.s(Rez.Strings.keySpace), Str.s(Rez.Strings.keyDelete)],
            [Str.s(Rez.Strings.keyCancel), Str.s(Rez.Strings.keyClear), Str.s(Rez.Strings.keySave)]
        ] as Array<Array<String> >;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        mWidth = dc.getWidth();
        var height = dc.getHeight();
        mKeyboardTop = height / 4;
        mKeyHeight = (height - mKeyboardTop - 6) / mKeys.size();

        dc.setColor(Col.BG, Col.BG);
        dc.clear();
        dc.setAntiAlias(true);
        var font = dc.getTextWidthInPixels(mTitle, Graphics.FONT_SMALL) <= mWidth - 16 ? Graphics.FONT_SMALL : Graphics.FONT_XTINY;
        dc.setColor(Col.TXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(mWidth / 2, mKeyboardTop / 5, font, mTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var previewTop = mKeyboardTop * 2 / 5;
        var previewHeight = mKeyboardTop * 2 / 5;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(8, previewTop, mWidth - 16, previewHeight, 8);
        var text = mName;
        while (text.length() > 1 && dc.getTextWidthInPixels(text, Graphics.FONT_SMALL) > mWidth - 42) {
            text = text.substring(1, text.length()) as String;
        }
        if (mName.length() > text.length()) {
            text = "…" + text;
        }
        var shown = text.length() == 0 ? mAuto : text;
        dc.setColor(text.length() == 0 ? Col.SUB : Col.TXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(text.length() == 0 ? 27 : 18, previewTop + previewHeight / 2, Graphics.FONT_SMALL, shown, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        var cursorX = 18 + dc.getTextWidthInPixels(text, Graphics.FONT_SMALL);
        dc.setColor(SAVE_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cursorX + 2, previewTop + previewHeight / 4, 2, previewHeight / 2);
        if (mSaveFailed) {
            dc.setColor(Col.CRIT, Graphics.COLOR_TRANSPARENT);
            var y = mKeyboardTop - dc.getFontHeight(Graphics.FONT_XTINY) - 4;
            dc.drawText(mWidth / 2, y, Graphics.FONT_XTINY, Str.s(Rez.Strings.vNameSaveFailed), Graphics.TEXT_JUSTIFY_CENTER);
        }

        for (var row = 0; row < mKeys.size(); row++) {
            var keys = mKeys[row];
            var width = keyWidth(row);
            var left = (mWidth - width * keys.size()) / 2;
            var top = mKeyboardTop + row * mKeyHeight;
            var keyFont = row < EDIT_ROW ? Graphics.FONT_MEDIUM : Graphics.FONT_SMALL;
            for (var col = 0; col < keys.size(); col++) {
                var x = left + col * width;
                var saveKey = row == ACTION_ROW && col == 2;
                var keyColor = (row == mPressedRow && col == mPressedColumn) ? KEY_PRESSED : KEY_BG;
                dc.setColor(saveKey ? SAVE_BG : keyColor, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(x + 2, top + 3, width - 4, mKeyHeight - 6, 6);
                dc.setColor(saveKey ? Graphics.COLOR_WHITE : Col.TXT, Graphics.COLOR_TRANSPARENT);
                dc.drawText(x + width / 2, top + mKeyHeight / 2, keyFont, keys[col], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
    }

    hidden function keyWidth(row as Number) as Number {
        return mWidth / (row < EDIT_ROW ? mKeys[0].size() : mKeys[row].size());
    }

    function tap(x as Number, y as Number) as Symbol? {
        if (mKeyHeight <= 0 || y < mKeyboardTop) {
            return null;
        }
        var row = (y - mKeyboardTop) / mKeyHeight;
        if (row >= mKeys.size()) {
            return null;
        }
        var keys = mKeys[row];
        var width = keyWidth(row);
        var offset = x - (mWidth - width * keys.size()) / 2;
        if (offset < 0 || offset >= width * keys.size()) {
            return null;
        }
        var col = offset / width;
        mPressedRow = row;
        mPressedColumn = col;
        mSaveFailed = false;
        if (row == ACTION_ROW) {
            if (col == 0 || (col == 2 && save())) {
                return :close;
            }
            if (col == 1) {
                mName = "";
            }
        } else if (row == EDIT_ROW && col == 1) {
            if (mName.length() > 0) {
                mName = mName.substring(0, mName.length() - 1) as String;
            }
        } else if (mName.length() < MAX_NAME) {
            mName += row == EDIT_ROW ? " " : keys[col];
        }
        return :redraw;
    }

    function save() as Boolean {
        Cfg.set(mId, mName);
        var saved = Cfg.name(mId);
        mSaveFailed = !saved.equals(mName);
        if (mSaveFailed) {
            return false;
        }
        mItem.setSubLabel(saved.length() > 0 ? saved : mAuto);
        (Application.getApp() as SensorPageApp).applySettings();
        return true;
    }
}

class BleNameEditorDelegate extends WatchUi.BehaviorDelegate {
    hidden var mEditor as BleNameEditor;

    function initialize(editor as BleNameEditor) {
        BehaviorDelegate.initialize();
        mEditor = editor;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var point = evt.getCoordinates();
        var action = mEditor.tap(point[0], point[1]);
        if (action == :close) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (action == :redraw) {
            // requestUpdate() works in the simulator but can leave a real data field's settings
            // view unchanged. Reopen the same editor without stacking views or losing text.
            WatchUi.switchToView(mEditor, self, WatchUi.SLIDE_IMMEDIATE);
        }
        return action != null;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }
}
