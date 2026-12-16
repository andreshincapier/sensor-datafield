import Toybox.Lang;

// Written by tools/icons.sh: do not edit. The pictures of the field and their sizes.
module Pics {
    //! Sizes (px) of the sensor pictures that go inside the arcs.
    const SIZES = [24, 32, 40, 48, 56, 66, 74, 16] as Array<Number>;
    //! Height of the box used by all reading icons.
    const ICON_HEIGHT = 19;
    const ICON_COUNT = 4;
    const POWER_ICON = 0;
    const RADAR_ICON = 1;
    const DI2_ICON = 2;
    const HR_ICON = 3;

    //! Picture in size SIZES[k], with the current theme and connection state.
    function sensor(type as Number, grey as Boolean, k as Number, dark as Boolean) as ResourceId {
        var ids = dark ? [
            Rez.Drawables.di0a0, Rez.Drawables.di0a1, Rez.Drawables.di0a2, Rez.Drawables.di0a3, Rez.Drawables.di0a4, Rez.Drawables.di0a5, Rez.Drawables.di0a6, Rez.Drawables.di0a7,
            Rez.Drawables.di0g0, Rez.Drawables.di0g1, Rez.Drawables.di0g2, Rez.Drawables.di0g3, Rez.Drawables.di0g4, Rez.Drawables.di0g5, Rez.Drawables.di0g6, Rez.Drawables.di0g7,
            Rez.Drawables.di1a0, Rez.Drawables.di1a1, Rez.Drawables.di1a2, Rez.Drawables.di1a3, Rez.Drawables.di1a4, Rez.Drawables.di1a5, Rez.Drawables.di1a6, Rez.Drawables.di1a7,
            Rez.Drawables.di1g0, Rez.Drawables.di1g1, Rez.Drawables.di1g2, Rez.Drawables.di1g3, Rez.Drawables.di1g4, Rez.Drawables.di1g5, Rez.Drawables.di1g6, Rez.Drawables.di1g7,
            Rez.Drawables.di2a0, Rez.Drawables.di2a1, Rez.Drawables.di2a2, Rez.Drawables.di2a3, Rez.Drawables.di2a4, Rez.Drawables.di2a5, Rez.Drawables.di2a6, Rez.Drawables.di2a7,
            Rez.Drawables.di2g0, Rez.Drawables.di2g1, Rez.Drawables.di2g2, Rez.Drawables.di2g3, Rez.Drawables.di2g4, Rez.Drawables.di2g5, Rez.Drawables.di2g6, Rez.Drawables.di2g7,
            Rez.Drawables.di3a0, Rez.Drawables.di3a1, Rez.Drawables.di3a2, Rez.Drawables.di3a3, Rez.Drawables.di3a4, Rez.Drawables.di3a5, Rez.Drawables.di3a6, Rez.Drawables.di3a7,
            Rez.Drawables.di3g0, Rez.Drawables.di3g1, Rez.Drawables.di3g2, Rez.Drawables.di3g3, Rez.Drawables.di3g4, Rez.Drawables.di3g5, Rez.Drawables.di3g6, Rez.Drawables.di3g7
        ] : [
            Rez.Drawables.i0a0, Rez.Drawables.i0a1, Rez.Drawables.i0a2, Rez.Drawables.i0a3, Rez.Drawables.i0a4, Rez.Drawables.i0a5, Rez.Drawables.i0a6, Rez.Drawables.i0a7,
            Rez.Drawables.i0g0, Rez.Drawables.i0g1, Rez.Drawables.i0g2, Rez.Drawables.i0g3, Rez.Drawables.i0g4, Rez.Drawables.i0g5, Rez.Drawables.i0g6, Rez.Drawables.i0g7,
            Rez.Drawables.i1a0, Rez.Drawables.i1a1, Rez.Drawables.i1a2, Rez.Drawables.i1a3, Rez.Drawables.i1a4, Rez.Drawables.i1a5, Rez.Drawables.i1a6, Rez.Drawables.i1a7,
            Rez.Drawables.i1g0, Rez.Drawables.i1g1, Rez.Drawables.i1g2, Rez.Drawables.i1g3, Rez.Drawables.i1g4, Rez.Drawables.i1g5, Rez.Drawables.i1g6, Rez.Drawables.i1g7,
            Rez.Drawables.i2a0, Rez.Drawables.i2a1, Rez.Drawables.i2a2, Rez.Drawables.i2a3, Rez.Drawables.i2a4, Rez.Drawables.i2a5, Rez.Drawables.i2a6, Rez.Drawables.i2a7,
            Rez.Drawables.i2g0, Rez.Drawables.i2g1, Rez.Drawables.i2g2, Rez.Drawables.i2g3, Rez.Drawables.i2g4, Rez.Drawables.i2g5, Rez.Drawables.i2g6, Rez.Drawables.i2g7,
            Rez.Drawables.i3a0, Rez.Drawables.i3a1, Rez.Drawables.i3a2, Rez.Drawables.i3a3, Rez.Drawables.i3a4, Rez.Drawables.i3a5, Rez.Drawables.i3a6, Rez.Drawables.i3a7,
            Rez.Drawables.i3g0, Rez.Drawables.i3g1, Rez.Drawables.i3g2, Rez.Drawables.i3g3, Rez.Drawables.i3g4, Rez.Drawables.i3g5, Rez.Drawables.i3g6, Rez.Drawables.i3g7
        ];
        return ids[(type * 2 + (grey ? 1 : 0)) * 8 + k];
    }

    //! Icon beside a reading in the current theme.
    function icon(index as Number, dark as Boolean) as ResourceId {
        var ids = dark ? [Rez.Drawables.dm0, Rez.Drawables.dm1, Rez.Drawables.dm2, Rez.Drawables.dm3] :
            [Rez.Drawables.m0, Rez.Drawables.m1, Rez.Drawables.m2, Rez.Drawables.m3];
        return ids[index];
    }
}
