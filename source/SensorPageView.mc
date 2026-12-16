import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

//! Sizes and positions for a number of blocks in a field of a given size. Worked out again only
//! when one of the three changes.
//! The blocks go in cells of the same size: one row of them or, when four side by side would be
//! too narrow (a half-width field of the Edge, 209 x 118 px), two rows of two. Everything
//! vertical here is counted from the top of the cell.
class Lay {
    var n as Number = -1;
    var w as Number = 0;
    var h as Number = 0;
    var cols as Number = 1;             // cells across
    var rows as Number = 1;             // and down
    var ch as Number = 0;               // height of a cell
    var compact as Boolean = false;     // a low cell: the arc on the left, the reading beside it
    var d as Number = 0;                // outer diameter of the arc
    var t as Number = 0;                // its thickness
    var r as Float = 0.0f;              // radius of its centre line
    var cy as Number = 0;               // its centre
    var img as Number = -1;             // which picture fits inside (index into Pics.SIZES), -1 none
    var fi as Number = 1;               // size of the figures (index into Fnt.FIG)
    var yBase as Number = 0;            // baseline of the readings: one line for every block
    var oy as Number = 0;               // top of the cell being drawn (set while drawing)
    var mw as Number = 0;               // and the room across for its reading (set while drawing)
}

//! The page: one gauge per sensor type that is connected or has been, all in one field.
//! Each one is an arc open at the bottom (the battery) with the sensor's picture inside and,
//! right under it, its reading: all the readings of a row on one line.
//!
//! Made for the Edge 850. A row of four takes 420 x 107 px, so it fits in one full-width row of
//! the Edge's layouts (118 px); in a higher field it sits at the top, 12 px down. In a half-width
//! field (209 x 118) four go in two rows of two, each arc with its reading beside it. Everything
//! is worked out from the size the field gets.
//!
//! The Connect IQ stack is small and running out of it closes the field, so the drawing is kept
//! flat on purpose: onUpdate() draws each block itself and the functions it calls draw straight
//! on the dc, without little helpers in between (testStackRoom keeps watch over that margin).
class SensorPageView extends WatchUi.DataField {
    const DMAX = 120;       // the arc does not grow beyond this
    const TOP = 12;         // above the arcs, when the field is higher than the row needs
    const PAD = 3;          // least margin above and below
    const GAP = 4;          // from the visible ends of the arc down to the figures
    const TAP = 16;         // the touch areas reach this far below the figures
    const GAPX = 2;         // between the parts of a reading: icon, figure, what follows
    const COMPACT_LEFT = 2; // left inset of the arc in cells with the reading beside it
    const COMPACT_GAP = 2;  // between that arc and the space for the reading
    const COLMIN = 80;      // four blocks narrower than this side by side go in two rows of two...
    const ROWMIN = 44;      // ...if each row gets this much height
    const NAMES = ["PWR", "RAD", "DI2", "HR"] as Array<String>;

    hidden var mModel as Model;
    hidden var mBlocks as Array<Block>;     // the blocks of the last draw, in the order of the types
    hidden var mN as Number = 0;            // how many of them are in use
    hidden var mLay as Lay;
    hidden var mFig as Array<Graphics.FontType>;    // the figures, in the sizes of Fnt.FIG
    hidden var mCap as Graphics.FontType;           // the small texts
    hidden var mIcon as Array<WatchUi.BitmapResource or Graphics.BitmapReference> = [];  // in the sizes of Pics.ICONS
    hidden var mBmp as Dictionary<Number, WatchUi.BitmapResource or Graphics.BitmapReference> = {};  // sensor pictures in use
    hidden var mDark as Boolean = false;
    hidden var mBackground as Number = Col.BG;
    hidden var mText as Number = Col.TXT;
    hidden var mSecondary as Number = Col.SUB;
    hidden var mTrack as Number = Col.TRACK;
    hidden var mOfflineTrack as Number = Col.OFF_TRACK;
    hidden var mT0 as Number;
    hidden var mId as String;               // this view, in the log: two fields of the page are two of them
    hidden var mEdges as Boolean = false;   // log the field's edges at the next draw
    hidden var mSigs as Dictionary<Number, Number>;     // what the last draw of each size showed, in short (logged when it changes)
    hidden var mSizes as Dictionary<Number, Boolean>;   // the sizes laid out so far (each logged once)

    function initialize(src as Source) {
        DataField.initialize();
        Cfg.load();
        mModel = new Model(src);
        mBlocks = [new Block(), new Block(), new Block(), new Block()] as Array<Block>;
        mLay = new Lay();
        // The fonts and the texts are loaded once, here.
        mFig = [] as Array<Graphics.FontType>;
        for (var k = 0; k < Fnt.FIG.size(); k++) {
            mFig.add(WatchUi.loadResource(Fnt.fig(k)) as Graphics.FontType);
        }
        mCap = WatchUi.loadResource(Fnt.cap()) as Graphics.FontType;
        Str.load();
        loadTheme(false);
        mT0 = System.getTimer();
        mSigs = {} as Dictionary<Number, Number>;
        mSizes = {} as Dictionary<Number, Boolean>;
        Log.views++;
        mId = "v" + Log.views.toString() + "@" + (mT0 % 100000).toString();
    }

    //! Keep only the images for the current theme. Their antialiased edges match its background.
    hidden function loadTheme(dark as Boolean) as Void {
        mDark = dark;
        mBackground = dark ? Col.DARK_BG : Col.BG;
        mText = dark ? Col.DARK_TXT : Col.TXT;
        mSecondary = dark ? Col.DARK_SUB : Col.SUB;
        mTrack = dark ? Col.DARK_TRACK : Col.TRACK;
        mOfflineTrack = dark ? Col.DARK_OFF_TRACK : Col.OFF_TRACK;
        mBmp = {} as Dictionary<Number, WatchUi.BitmapResource or Graphics.BitmapReference>;
        mIcon = [] as Array<WatchUi.BitmapResource or Graphics.BitmapReference>;
        for (var j = 0; j < Pics.ICON_COUNT * Pics.ICONS.size(); j++) {
            mIcon.add(WatchUi.loadResource(Pics.icon(j / Pics.ICONS.size(), j % Pics.ICONS.size(), dark)) as WatchUi.BitmapResource or Graphics.BitmapReference);
        }
    }

    function model() as Model {
        return mModel;
    }

    //! The settings changed (on-device menu or Connect IQ app).
    function settingsChanged() as Void {
        mModel.source().settingsChanged();
        WatchUi.requestUpdate();
    }

    //! The field got its place on the page. Its real size goes to the log, once per size: a
    //! half-width field (209 x 118 on the Edge 850) is not a full-width one (420 x 118), and the
    //! panel showing twice side by side is the field given two half-width places, not one place
    //! drawn twice. (The simulator lays a view out again before each field of another size.)
    function onLayout(dc as Graphics.Dc) as Void {
        mLay.n = -1;
        var key = dc.getWidth() * 1000 + dc.getHeight();
        if (!mSizes.hasKey(key)) {
            mSizes[key] = true;
            mEdges = true;
            Log.p(mId + " layout " + dc.getWidth().toString() + "x" + dc.getHeight().toString());
        }
    }

    //! Once a second, on screen or not: the sensor states and the power averages keep up.
    //! The source is asked from here, step by step, rather than through the model: every call
    //! less on the way down leaves more of the small Connect IQ stack for what it has to do.
    function compute(info as Activity.Info) as Void {
        var now = System.getTimer() - mT0;
        var src = mModel.source();
        src.poll(info, now, mModel.live());
        mModel.update(now);
        src.tick(now);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Garmin reports white/black as a mode indicator; the native night background is dark grey.
        if ((getBackgroundColor() == Graphics.COLOR_BLACK) != mDark) {
            loadTheme(!mDark);
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.clearClip();             // whatever was left from another draw: the whole field is ours
        dc.setColor(mBackground, mBackground);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        // (As few locals as will do: this frame is under every drawing call.)
        mN = 0;
        var i = 0;
        for (; i < Sn.N; i++) {
            if (Cfg.display[i] != DisplayMode.HIDDEN && mModel.shown(i)) {
                Blk.fill(mBlocks[mN], mModel, i);
                mN++;
            }
        }
        if (mN == 0) {
            none(dc, w, h);
        } else {
            var l = mLay;
            if (l.n != mN || l.w != w || l.h != h) {
                layout(l, mN, w, h);
                mBmp = {} as Dictionary<Number, WatchUi.BitmapResource or Graphics.BitmapReference>;    // other sizes from here on
            }
            // The blocks fill the cells row by row, in the order of the types.
            for (i = 0; i < mN; i++) {
                var b = mBlocks[i];
                b.x0 = (i % l.cols) * w / l.cols;
                b.x1 = (i % l.cols + 1) * w / l.cols;
                b.y0 = (i / l.cols) * h / l.rows;
                b.y1 = (i / l.cols + 1) * h / l.rows;
                l.oy = b.y0;
                dc.setClip(b.x0, b.y0, b.x1 - b.x0, b.y1 - b.y0);
                // Each cell is its block's touch area; a single row in a higher field takes taps
                // down to a little below its readings only.
                if (l.rows == 1 && !l.compact && l.yBase + TAP < h) {
                    b.y1 = l.yBase + TAP;
                }
                // The arc in the middle of the cell with the reading under it; in a low cell the
                // arc on the left and the reading beside it.
                var cx = l.compact ? b.x0 + COMPACT_LEFT + l.d / 2 : (b.x0 + b.x1) / 2;
                if (b.arc != Blk.NO_ARC) {
                    arc(dc, b, cx, l);
                }
                if (l.img >= 0) {
                    // the sensor's picture inside the arc; the dimmed one when it is not connected
                    dc.drawBitmap(cx - Pics.SIZES[l.img] / 2, b.y0 + l.cy - Pics.SIZES[l.img] / 2, bitmap((b.type * 2 + (b.on ? 0 : 1)) * 8 + l.img));
                }
                b.drewNote = false;
                if (!b.on) {
                    continue;
                }
                // under the arc, or beside it in a low cell
                l.mw = b.x1 - b.x0 - 6;
                if (l.compact) {
                    l.mw = b.x1 - b.x0 - l.d - COMPACT_LEFT - COMPACT_GAP - 1;
                    cx = b.x1 - 1 - (l.mw + 1) / 2;
                }
                if (b.note.length() > 0) {
                    note(dc, b, cx, l);
                } else if (b.big.length() > 0) {
                    reading(dc, b, cx, l);
                }
            }
            dc.clearClip();
        }
        told(w, h);
    }

    //! For the log, after a draw: the edges of the screen the field touches (once after each
    //! layout) and, when it changed, what the draw shows block by block. Kept out of onUpdate() so
    //! the drawing keeps its stack margin.
    hidden function told(w as Number, h as Number) as Void {
        if (mEdges) {
            // OBSCURE_*: 1 left, 2 top, 4 right, 8 bottom
            mEdges = false;
            try {
                Log.p(mId + " " + w.toString() + "x" + h.toString() + " edges=" + getObscurityFlags().toString());
            } catch (e) {
                Log.p(mId + " edges unknown");
            }
        }
        // one record per size: a view drawn in fields of two sizes logs each once
        var l = mLay;
        var sig = (w * 1000 + h) * 2 + (mDark ? 1 : 0);
        for (var i = 0; i < mN; i++) {
            var b = mBlocks[i];
            sig = sig * 31 + b.type + (b.on ? 4 : 0) + b.arc * 8 + (b.drewNote ? 32 : 0) + b.pct * 64;
        }
        var was = mSigs[w * 1000 + h];
        if (was != null && was == sig) {
            return;
        }
        mSigs[w * 1000 + h] = sig;
        var s = mId + " draw " + w.toString() + "x" + h.toString();
        if (mN == 0) {
            s += " none";
        } else {
            s += " " + l.rows.toString() + "x" + l.cols.toString() + " arc=" + l.d.toString();
        }
        for (var i = 0; i < mN; i++) {
            var b = mBlocks[i];
            s += " | " + NAMES[b.type] + (b.on ? " live" : " dimmed");
            if (b.arc == Blk.NO_ARC) {
                s += " no-arc";
            } else if (b.arc == Blk.TRACK) {
                s += " track";
            } else {
                s += (b.arc == Blk.STATE ? " approx" : " fill") + b.pct.toString();
            }
            if (b.drewNote) {
                s += " note";
            }
        }
        Log.p(s + (mDark ? " theme=dark" : " theme=light"));
    }

    //! A tap at (x, y) in the field's own coordinates, against the cells of the last draw.
    //! True only when it changed the mode of the power or the heart rate block while that sensor
    //! is connected; anything else is left to the Edge (radar, shifting, dimmed blocks, outside
    //! the blocks, the empty part of a high field under the row).
    function tap(x as Number, y as Number) as Boolean {
        for (var i = 0; i < mN; i++) {
            var b = mBlocks[i];
            if (x >= b.x0 && x < b.x1 && y >= b.y0 && y < b.y1) {
                if (!b.on || (Cfg.mode(b.type) & DisplayMode.READING) == 0) {
                    return false;
                }
                if (b.type == Sn.PWR) {
                    mModel.nextPower();
                } else if (b.type == Sn.HR) {
                    mModel.toggleHr();
                } else {
                    return false;
                }
                WatchUi.requestUpdate();
                return true;
            }
        }
        return false;
    }

    //! Blocks of the last draw (for the tests and the demo).
    function blockCount() as Number {
        return mN;
    }

    function blockAt(i as Number) as Block {
        return mBlocks[i];
    }

    function lay() as Lay {
        return mLay;
    }

    // --- layout ------------------------------------------------------------------------------

    //! The size of figures that goes with an arc: about a fifth of its diameter.
    hidden function sizeFor(d as Number) as Number {
        return (d >= 100) ? 0 : ((d >= 66) ? 1 : 2);
    }

    function layout(l as Lay, n as Number, w as Number, h as Number) as Void {
        l.n = n;
        l.w = w;
        l.h = h;
        // Four side by side in a half-width field would be narrow arcs over an empty lower half:
        // two rows of two instead.
        var grid = n == 4 && w / 4 < COLMIN && h / 2 >= ROWMIN;
        l.cols = grid ? 2 : n;
        l.rows = grid ? 2 : 1;
        var bw = w / l.cols;
        h = h / l.rows;             // from here on, the cell
        l.ch = h;
        l.compact = h < 96;
        if (l.compact) {
            var dc = (h - 8 < bw * 45 / 100) ? h - 8 : bw * 45 / 100;
            l.d = (dc < 20) ? 20 : dc;
            thick(l);
            l.cy = h / 2;
            l.fi = (l.d >= 40) ? 1 : 2;
            l.yBase = l.cy + Fnt.FIG[l.fi] / 2;
            return;
        }
        // The arc takes 80 % of its column, so there is air between the gauges; in a field too
        // low for it, what is left over the figures.
        var dn = bw * 80 / 100;
        if (dn > DMAX) {
            dn = DMAX;
        }
        var room = h - 2 * PAD - GAP;
        var fi = sizeFor(dn);
        var d = dn;
        for (; fi < Fnt.FIG.size(); fi++) {
            d = dn;
            if (d > room - Fnt.FIG[fi]) {
                d = room - Fnt.FIG[fi];
            }
            if (fi == Fnt.FIG.size() - 1 || sizeFor(d) <= fi) {
                break;
            }
        }
        l.d = (d < 20) ? 20 : d;
        l.fi = fi;
        thick(l);
        // At the top, with a small margin, when the field is higher than the row; else centred.
        var top = (h - (l.d + GAP + Fnt.FIG[fi])) / 2;
        if (top > TOP) {
            top = TOP;
        }
        if (top < 1) {
            top = 1;
        }
        l.cy = top + l.d / 2;
        // The rounded ends are at 45 degrees below the centre. The open part of the circle
        // leaves room to bring the reading up to their visible edge.
        var ends = Math.ceil(l.r * Math.sin(Math.PI / 4.0f) + l.t / 2.0f - 0.5f).toNumber();
        l.yBase = l.cy + ends + GAP + Fnt.FIG[fi];
    }

    //! Thickness of the arc and the picture that fits inside, from its diameter.
    hidden function thick(l as Lay) as Void {
        var t = (l.d * 0.095 + 0.5).toNumber();
        l.t = (t < 4) ? 4 : t;
        l.r = (l.d - l.t) / 2.0f;
        // The largest picture that leaves a clear margin inside the arc.
        var room = (l.d - 2 * l.t) * 0.74;
        l.img = -1;
        for (var k = 0; k < Pics.SIZES.size(); k++) {
            if (Pics.SIZES[k] <= room + 0.5) {
                l.img = k;
            }
        }
    }

    // --- drawing -----------------------------------------------------------------------------

    //! The battery arc: the same for every sensor. 270 degrees, open at the bottom, rounded ends;
    //! a neutral track with the measured level or the ANT+ state fill on top.
    hidden function arc(dc as Graphics.Dc, b as Block, cx as Number, l as Lay) as Void {
        var r = l.r;
        dc.setPenWidth(l.t);
        dc.setColor(b.on ? mTrack : mOfflineTrack, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, l.oy + l.cy, r, Graphics.ARC_CLOCKWISE, 225, -45);
        cap(dc, cx, l, 225);
        cap(dc, cx, l, -45);
        if (b.arc != Blk.TRACK) {
            dc.setColor(b.color, Graphics.COLOR_TRANSPARENT);
            var span = 270.0 * b.pct / 100;
            if (span >= 2) {
                dc.drawArc(cx, l.oy + l.cy, r, Graphics.ARC_CLOCKWISE, 225, 225 - span);
                cap(dc, cx, l, 225 - span);
            }
            cap(dc, cx, l, 225);        // even an empty battery leaves its dot
        }
        dc.setPenWidth(1);
    }

    hidden function cap(dc as Graphics.Dc, cx as Number, l as Lay, deg as Numeric) as Void {
        var a = Math.toRadians(deg);
        dc.fillCircle(cx + l.r * Math.cos(a), l.oy + l.cy - l.r * Math.sin(a), l.t / 2.0 - 0.5);
    }

    //! A sensor picture, loaded the first time it is needed: key (type * 2 + dimmed) * 8 + size.
    hidden function bitmap(key as Number) as WatchUi.BitmapResource or Graphics.BitmapReference {
        var bm = mBmp[key];
        if (bm == null) {
            bm = WatchUi.loadResource(Pics.sensor(key / 16, (key / 8) % 2 == 1, key % 8, mDark)) as WatchUi.BitmapResource or Graphics.BitmapReference;
            mBmp[key] = bm;
        }
        return bm;
    }

    //! The connected sensor's name instead of a reading, when there is room for it.
    hidden function note(dc as Graphics.Dc, b as Block, cx as Number, l as Lay) as Void {
        if (dc.getTextWidthInPixels(b.note, mCap) <= l.mw) {
            dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, l.oy + l.yBase - Fnt.CAP - Fnt.CAP_TOP, mCap, b.note, Graphics.TEXT_JUSTIFY_CENTER);
            b.drewNote = true;
        }
    }

    //! The reading of a block, centred as a whole on cx, everything on the row's baseline:
    //! a figure with its small icon and, after it, what it is when that is not plain:
    //!       (bolt) 250 3 s      (car) 2      50 × 17
    //! Keep the icons at a common scale across the field. Shrink the figures as needed and put
    //! the power-average label below in a low cell. If a long reading is still too wide, try the
    //! smallest icon before leaving it out.
    //! (No more locals here than it needs: this is the deepest point of the drawing.)
    hidden function reading(dc as Graphics.Dc, b as Block, cx as Number, l as Lay) as Void {
        if (b.big.length() == 0 || l.mw < 12) {
            return;
        }
        var i = l.fi;
        var iconSize = l.compact ? 2 : l.fi; // 16 px icon box in low cells, independent of the figure
        var wb = 0;         // width of the figure (of the first one, in a gear)
        var wt = 0;         // of the figures as a whole
        var wm = (b.tag.length() > 0) ? GAPX + dc.getTextWidthInPixels(b.tag, mCap) : 0;    // of what follows them
        var wi = 0;         // measured width of the reading icon, including the gap
        for (;;) {
            wb = dc.getTextWidthInPixels(b.big, mFig[i]);
            wt = wb;
            if (b.big2.length() > 0) {
                wt = wb + GAPX + dc.getTextWidthInPixels(b.sep, mCap) + GAPX + dc.getTextWidthInPixels(b.big2, mFig[i]);
            }
            wi = b.icon >= 0 ? Pics.ICON_WIDTHS[b.icon * Pics.ICONS.size() + iconSize] + GAPX : 0;
            if (wt + wi + wm <= l.mw) {
                break;
            }
            if (l.compact && wm > 0 && wt + wi <= l.mw && wm - GAPX <= l.mw) {
                break;
            }
            if (i < Fnt.FIG.size() - 1) {
                i++;
            } else if (wi > 0 && iconSize < i) {
                iconSize = i;
            } else {
                wi = 0;
                break;
            }
        }
        var yb = l.oy + (l.compact ? l.cy + Fnt.FIG[i] / 2 : l.yBase);
        if (wt + wi + wm > l.mw) {
            if (l.compact && wm > 0 && wt + wi <= l.mw && wm - GAPX <= l.mw) {
                yb -= (Fnt.CAP + GAPX) / 2;
                dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yb + GAPX - Fnt.CAP_TOP, mCap, b.tag, Graphics.TEXT_JUSTIFY_CENTER);
            }
            wm = 0;
        }
        if (wt > l.mw) {
            // nor that (a gear in a very narrow block): the gear in small, or nothing
            if (dc.getTextWidthInPixels(b.big + b.sep + b.big2, mCap) <= l.mw) {
                dc.setColor(mText, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yb - Fnt.CAP - Fnt.CAP_TOP, mCap, b.big + b.sep + b.big2, Graphics.TEXT_JUSTIFY_CENTER);
            }
            return;
        }
        var x = cx - (wi + wt + wm) / 2;
        if (wi > 0) {
            var iconTop = yb - (l.compact ? Fnt.FIG[i] / 2 + Pics.ICONS[iconSize] / 2 : Pics.ICONS[iconSize]);
            dc.drawBitmap(x, iconTop, mIcon[b.icon * Pics.ICONS.size() + iconSize]);
            x += wi;
        }
        dc.setColor(mText, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, yb - Fnt.FIG[i] - Fnt.FIG_TOP[i], mFig[i], b.big, Graphics.TEXT_JUSTIFY_LEFT);
        if (b.big2.length() > 0) {
            dc.drawText(x + wt - dc.getTextWidthInPixels(b.big2, mFig[i]), yb - Fnt.FIG[i] - Fnt.FIG_TOP[i], mFig[i], b.big2, Graphics.TEXT_JUSTIFY_LEFT);
            // the sign between them, small and at mid height
            dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + wb + GAPX, yb - (Fnt.FIG[i] - Fnt.CAP) / 2 - Fnt.CAP - Fnt.CAP_TOP, mCap, b.sep, Graphics.TEXT_JUSTIFY_LEFT);
        }
        if (wm > 0) {
            dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + wt + GAPX, yb - Fnt.CAP - Fnt.CAP_TOP, mCap, b.tag, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    //! No block to show: there is no sensor history or the matching sensors are hidden.
    hidden function none(dc as Graphics.Dc, w as Number, h as Number) as Void {
        dc.setColor(mSecondary, Graphics.COLOR_TRANSPARENT);
        var k = sizeFor(0);   // the 16 px face includes letters as well as digits
        var text = Cfg.display.indexOf(DisplayMode.HIDDEN) >= 0 ? Str.noVisible : Str.noSens;
        if (dc.getTextWidthInPixels(text, mFig[k]) <= w - 12) {
            dc.drawText(w / 2, h / 2 - Fnt.FIG[k] / 2 - Fnt.FIG_TOP[k], mFig[k], text, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.drawText(w / 2, h / 2 - Fnt.CAP / 2 - Fnt.CAP_TOP, mCap, text, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}
