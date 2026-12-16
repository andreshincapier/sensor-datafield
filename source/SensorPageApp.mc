import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class SensorPageApp extends Application.AppBase {
    hidden var mView as SensorPageView?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    //! The field is closing: let go of the radio (a Bluetooth scan or read under way).
    function onStop(state as Dictionary?) as Void {
        var v = mView;
        if (v != null) {
            v.model().source().stop();
        }
    }

    //! The view and its tap delegate.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var v = makeView();
        mView = v;
        return [v, new SensorPageDelegate(v)];
    }

    //! Settings edited in Garmin Connect / Connect IQ arrive here.
    function onSettingsChanged() as Void {
        applySettings();
    }

    //! Also called by the on-device menu, which does not trigger onSettingsChanged().
    function applySettings() as Void {
        Cfg.load();
        var v = mView;
        if (v != null) {
            v.settingsChanged();
        }
    }

    //! Forget the sensors without connection (on-device menu). Returns how many there were.
    function forget() as Number {
        var v = mView;
        return (v != null) ? v.model().forget() : 0;
    }

    //! On-device settings: works for sideloaded installs too.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        return [new SettingsMenu(), new SettingsMenuDelegate()];
    }
}
