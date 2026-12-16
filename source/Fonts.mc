import Toybox.Lang;

// Written by tools/fonts.sh: do not edit. The fonts of the field and their measures.
module Fnt {
    //! Figures: height (px) of the digits of each size, largest first.
    const FIG = [22, 19, 16, 14] as Array<Number>;
    //! How far below the top of its line the digits of each size start.
    const FIG_TOP = [2, 2, 7, 2] as Array<Number>;
    //! Small texts: height (px) of the capitals, and how far below the top of the line they start.
    const CAP = 13;
    const CAP_TOP = 6;

    function fig(k as Number) as ResourceId {
        var ids = [Rez.Fonts.f22, Rez.Fonts.f19, Rez.Fonts.f16, Rez.Fonts.f14];
        return ids[k];
    }

    function cap() as ResourceId {
        return Rez.Fonts.c13;
    }
}
