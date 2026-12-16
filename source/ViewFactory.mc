import Toybox.Lang;

//! The normal build creates the view on the Edge's real sensors. The demo build (demo.jungle)
//! replaces this function with one that scripts them, so no demo code is left in the release binary.
(:nodemo)
function makeView() as SensorPageView {
    return new SensorPageView(new EdgeSource());
}
