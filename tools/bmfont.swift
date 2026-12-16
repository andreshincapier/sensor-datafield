// Usage: bmfont <font.ttf> <weight> <cap-height-px> <out-dir> <id> [characters]
//
// Draws a TrueType font, at the weight asked for (the 'wght' axis of a variable font) and with
// capitals and digits exactly <cap-height-px> pixels high, into the pair of files the Connect IQ
// resource compiler takes for a custom font: <id>.fnt (BMFont text format) and <id>.png (white
// glyphs on black, 8-bit grey, antialiased). Only [characters] when given; else Latin-1 plus the
// dashes.
// Prints one line: "<id> <cap> <top> <lineHeight>", where <top> is how far below the top of the
// line the capitals start.
import AppKit
import CoreText
import ImageIO

let a = CommandLine.arguments
guard a.count >= 6, let wght = Double(a[2]), let capPx = Double(a[3]) else {
    FileHandle.standardError.write("usage: bmfont <font.ttf> <weight> <cap-height-px> <out-dir> <id> [characters]\n".data(using: .utf8)!)
    exit(2)
}
let outDir = a[4]
let id = a[5]
guard let descs = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: a[1]) as CFURL) as? [CTFontDescriptor],
      let d0 = descs.first else {
    FileHandle.standardError.write("cannot read \(a[1])\n".data(using: .utf8)!)
    exit(1)
}
let desc = CTFontDescriptorCreateCopyWithVariation(d0, NSNumber(value: 0x77676874), CGFloat(wght))     // 'wght'
let probe = CTFontCreateWithFontDescriptor(desc, 100, nil)
let font = CTFontCreateWithFontDescriptor(desc, CGFloat(capPx) * 100 / CTFontGetCapHeight(probe), nil)

struct G {
    var code: UInt32
    var glyph: CGGlyph
    var adv: Int
    var x0: Int, y0: Int, w: Int, h: Int        // cell: left and bottom edge from the pen position on the baseline
    var ax = 0, ay = 0                          // where it is in the picture (from the top left)
}

var codes: [UInt32] = Array(32...126) + Array(161...255).filter { $0 != 173 } + [0x2013, 0x2014, 0x2026]
if a.count >= 7 {
    codes = Array(Set(a[6].unicodeScalars.map { $0.value }.filter { $0 <= 0xFFFF })).sorted()
}
var gs: [G] = []
for c in codes {
    var u = [UniChar(c)]
    var g = CGGlyph(0)
    guard CTFontGetGlyphsForCharacters(font, &u, &g, 1), g != 0 else { continue }
    var adv = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &g, &adv, 1)
    let bb = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &g, nil, 1)
    if bb.isNull || bb.width <= 0 || bb.height <= 0 {
        gs.append(G(code: c, glyph: g, adv: Int(adv.width.rounded()), x0: 0, y0: 0, w: 0, h: 0))
    } else {
        let x0 = Int(floor(bb.minX)) - 1, x1 = Int(ceil(bb.maxX)) + 1
        let y0 = Int(floor(bb.minY)) - 1, y1 = Int(ceil(bb.maxY)) + 1
        gs.append(G(code: c, glyph: g, adv: Int(adv.width.rounded()), x0: x0, y0: y0, w: x1 - x0, h: y1 - y0))
    }
}
let base = gs.map { $0.y0 + $0.h }.max() ?? 0           // top of the line down to the baseline
let below = gs.map { -$0.y0 }.max() ?? 0
let lineHeight = base + below

// Pack in rows. The top left pixel stays black: glyphs without ink point at it.
let W = 256
var x = 2, y = 0, rowH = 0
for i in gs.indices where gs[i].w > 0 {
    if x + gs[i].w > W {
        x = 0
        y += rowH + 1
        rowH = 0
    }
    gs[i].ax = x
    gs[i].ay = y
    x += gs[i].w + 1
    rowH = max(rowH, gs[i].h)
}
let H = y + rowH

guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W,
                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { exit(1) }
ctx.setFillColor(gray: 0, alpha: 1)
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
ctx.setShouldAntialias(true)
ctx.setAllowsFontSmoothing(false)       // no stem darkening: the weight is the font's own
ctx.setShouldSmoothFonts(false)
ctx.setShouldSubpixelPositionFonts(false)
ctx.setShouldSubpixelQuantizeFonts(false)
ctx.setFillColor(gray: 1, alpha: 1)
for g in gs where g.w > 0 {
    let cell = CGRect(x: g.ax, y: H - g.ay - g.h, width: g.w, height: g.h)
    ctx.saveGState()
    ctx.clip(to: cell)
    var glyph = g.glyph
    var pos = CGPoint(x: CGFloat(g.ax - g.x0), y: cell.minY - CGFloat(g.y0))
    CTFontDrawGlyphs(font, &glyph, &pos, 1, ctx)
    ctx.restoreGState()
}
guard let img = ctx.makeImage(),
      let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(outDir)/\(id).png") as CFURL, "public.png" as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(dst, img, nil)
guard CGImageDestinationFinalize(dst) else { exit(1) }

var s = "info face=\"\(CTFontCopyFamilyName(font) as String)\" size=-\(Int(CTFontGetSize(font).rounded())) bold=0 italic=0 charset=\"\" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0\n"
s += "common lineHeight=\(lineHeight) base=\(base) scaleW=\(W) scaleH=\(H) pages=1 packed=0 alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0\n"
s += "page id=0 file=\"\(id).png\"\n"
s += "chars count=\(gs.count)\n"
for g in gs {
    if g.w > 0 {
        s += "char id=\(g.code) x=\(g.ax) y=\(g.ay) width=\(g.w) height=\(g.h) xoffset=\(g.x0) yoffset=\(base - (g.y0 + g.h)) xadvance=\(g.adv) page=0 chnl=15\n"
    } else {
        s += "char id=\(g.code) x=0 y=0 width=1 height=1 xoffset=0 yoffset=\(base - 1) xadvance=\(g.adv) page=0 chnl=15\n"
    }
}
try! s.write(toFile: "\(outDir)/\(id).fnt", atomically: true, encoding: .utf8)
print("\(id) \(Int(capPx)) \(base - Int(capPx)) \(lineHeight)")
