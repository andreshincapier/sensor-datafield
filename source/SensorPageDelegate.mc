import Toybox.Lang;
import Toybox.WatchUi;

//! Taps on the field. A data field only gets taps, in its own coordinates (the same ones onUpdate
//! draws with, also when the field sits lower down a page of several fields). Returning false
//! leaves the tap to the Edge, which then shows its own page controls.
class SensorPageDelegate extends WatchUi.InputDelegate {
    hidden var mView as SensorPageView;

    function initialize(view as SensorPageView) {
        InputDelegate.initialize();
        mView = view;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var c = evt.getCoordinates();
        return mView.tap(c[0], c[1]);
    }
}
