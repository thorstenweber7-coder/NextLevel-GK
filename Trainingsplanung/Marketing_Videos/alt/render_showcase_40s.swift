import Foundation
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO

// MARK: - Color Palette (NextLevel Goalkeeping PRO)

struct RGBA {
    let r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat
    var cgColor: CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
    init(_ hex: UInt32, _ alpha: CGFloat = 1.0) {
        self.r = CGFloat((hex >> 16) & 0xFF) / 255.0
        self.g = CGFloat((hex >> 8) & 0xFF) / 255.0
        self.b = CGFloat(hex & 0xFF) / 255.0
        self.a = alpha
    }
}

let cSlate950 = RGBA(0x020617)
let cSlate900 = RGBA(0x0f172a)
let cSlate800 = RGBA(0x1e293b)
let cSlate700 = RGBA(0x334155)
let cSlate400 = RGBA(0x94a3b8)
let cSlate200 = RGBA(0xe2e8f0)
let cWhite    = RGBA(0xf8fafc)
let cEmerald  = RGBA(0x10b981)
let cEmeraldL = RGBA(0x34d399)
let cEmeraldD = RGBA(0x064e3b)
let cAmber    = RGBA(0xf59e0b)
let cPurple   = RGBA(0xa855f7)
let cCyan     = RGBA(0x06b6d4)
let cRose     = RGBA(0xf43f5e)

func clamp01(_ x: Double) -> Double { max(0.0, min(1.0, x)) }
func easeOutCubic(_ t: Double) -> Double {
    let u = clamp01(t)
    return 1.0 - pow(1.0 - u, 3.0)
}
func easeInOutCubic(_ t: Double) -> Double {
    let u = clamp01(t)
    return u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2
}
func easeOutBack(_ t: Double) -> Double {
    let u = clamp01(t)
    let c1 = 1.35
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)
}

func loadImage(_ path: String) -> CGImage? {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

// MARK: - CoreGraphics Top-Down Drawing Helpers

func drawImageUpright(_ ctx: CGContext, _ img: CGImage, in rect: CGRect, alpha: CGFloat = 1.0) {
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func drawImageAspectFill(_ ctx: CGContext, _ img: CGImage, in rect: CGRect, zoom: CGFloat = 1.0, panX: CGFloat = 0.0, panY: CGFloat = 0.0, alpha: CGFloat = 1.0) {
    let iw = CGFloat(img.width)
    let ih = CGFloat(img.height)
    let scale = max(rect.width / iw, rect.height / ih) * zoom
    let drawW = iw * scale
    let drawH = ih * scale
    let dx = rect.midX - drawW * 0.5 + panX
    let dy = rect.midY - drawH * 0.5 + panY
    ctx.saveGState()
    ctx.clip(to: rect)
    drawImageUpright(ctx, img, in: CGRect(x: dx, y: dy, width: drawW, height: drawH), alpha: alpha)
    ctx.restoreGState()
}

func drawImageAspectFitRounded(_ ctx: CGContext, _ img: CGImage, in container: CGRect, radius: CGFloat, microZoom: CGFloat = 1.0, borderColor: RGBA, alpha: CGFloat = 1.0) -> CGRect {
    let iw = CGFloat(img.width)
    let ih = CGFloat(img.height)
    let scale = min(container.width / iw, container.height / ih)
    let fitW = iw * scale
    let fitH = ih * scale
    let frame = CGRect(x: container.midX - fitW * 0.5, y: container.midY - fitH * 0.5, width: fitW, height: fitH)

    ctx.saveGState()
    ctx.setAlpha(alpha)
    // Soft ambient shadow behind app frame
    drawRadialGlow(ctx, center: CGPoint(x: frame.midX, y: frame.midY), radius: max(fitW, fitH) * 0.65, color: RGBA(0x10b981, 0.16 * Double(alpha)))

    // Clip rounded rect and draw with subtle Ken Burns micro-zoom
    let clipPath = CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(clipPath)
    ctx.clip()
    let zw = fitW * microZoom
    let zh = fitH * microZoom
    let zRect = CGRect(x: frame.midX - zw * 0.5, y: frame.midY - zh * 0.5, width: zw, height: zh)
    drawImageUpright(ctx, img, in: zRect, alpha: 1.0)
    ctx.restoreGState()

    // Sleek border
    strokeRoundedRect(ctx, frame, radius: radius, color: borderColor, lineWidth: 2.5)
    ctx.restoreGState()
    return frame
}

func fillRoundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: RGBA) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.setFillColor(color.cgColor)
    ctx.addPath(path)
    ctx.fillPath()
    ctx.restoreGState()
}

func strokeRoundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: RGBA, lineWidth: CGFloat) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.setStrokeColor(color.cgColor)
    ctx.setLineWidth(lineWidth)
    ctx.addPath(path)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawGradientOverlay(_ ctx: CGContext, rect: CGRect, topColor: RGBA, midColor: RGBA, bottomColor: RGBA) {
    ctx.saveGState()
    let cs = CGColorSpaceCreateDeviceRGB()
    let colors = [topColor.cgColor, midColor.cgColor, bottomColor.cgColor] as CFArray
    let locs: [CGFloat] = [0.0, 0.5, 1.0]
    if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: locs) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
    }
    ctx.restoreGState()
}

func drawRadialGlow(_ ctx: CGContext, center: CGPoint, radius: CGFloat, color: RGBA) {
    ctx.saveGState()
    let cs = CGColorSpaceCreateDeviceRGB()
    let colors = [color.cgColor, RGBA(0x000000, 0.0).cgColor] as CFArray
    let locs: [CGFloat] = [0.0, 1.0]
    if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: locs) {
        ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }
    ctx.restoreGState()
}

enum TextAlign { case left, center, right }

func makeFont(size: CGFloat, bold: Bool, heavy: Bool = false) -> CTFont {
    let name: CFString = heavy ? "HelveticaNeue-CondensedBlack" as CFString : (bold ? "HelveticaNeue-Bold" as CFString : "HelveticaNeue-Medium" as CFString)
    return CTFontCreateWithName(name, size, nil)
}

func drawText(_ ctx: CGContext, _ text: String, x: CGFloat, y: CGFloat, size: CGFloat, color: RGBA, bold: Bool = false, heavy: Bool = false, align: TextAlign = .left, maxWidth: CGFloat? = nil) {
    let font = makeFont(size: size, bold: bold, heavy: heavy)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color.cgColor
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    var bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    var drawScale: CGFloat = 1.0
    if let mw = maxWidth, bounds.width > mw, bounds.width > 0 {
        drawScale = mw / bounds.width
        bounds.size.width *= drawScale
    }
    var drawX = x
    if align == .center { drawX = x - bounds.width * 0.5 }
    else if align == .right { drawX = x - bounds.width }

    ctx.saveGState()
    ctx.translateBy(x: drawX, y: y + size * 0.85)
    ctx.scaleBy(x: drawScale, y: -drawScale)
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawWrappedText(_ ctx: CGContext, _ text: String, centerX: CGFloat, topY: CGFloat, maxWidth: CGFloat, size: CGFloat, lineHeight: CGFloat, color: RGBA, bold: Bool = true, align: TextAlign = .center) -> CGFloat {
    let words = text.split(separator: " ").map(String.init)
    var lines: [String] = []
    var current = ""
    let font = makeFont(size: size, bold: bold)
    let attrs: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font]

    for w in words {
        let candidate = current.isEmpty ? w : "\(current) \(w)"
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: candidate, attributes: attrs))
        let width = CTLineGetBoundsWithOptions(line, .useOpticalBounds).width
        if width > maxWidth && !current.isEmpty {
            lines.append(current)
            current = w
        } else {
            current = candidate
        }
    }
    if !current.isEmpty { lines.append(current) }

    var y = topY
    for l in lines {
        drawText(ctx, l, x: centerX, y: y, size: size, color: color, bold: bold, align: align)
        y += lineHeight
    }
    return y
}

// MARK: - Slide & Transition Definitions

enum TransitionStyle {
    case slideLeft
    case zoomPunch
    case slideUp
    case flashGlow
}

enum SlideKind {
    case logoIntro
    case appScreenshot(stepBadge: String, title: String, subtitle: String, accent: RGBA, image: CGImage)
    case ctaEndcard
}

struct SlideSpec {
    let duration: Double
    let transition: TransitionStyle
    let bgKey: String
    let kind: SlideKind
}

// MARK: - Energetic Sports-Commercial Instrumental Music Generator (NO Speech)

func generatePromoMusic(totalDuration: Double, bpm: Double, cutTimes: [Double], sampleRate: Int = 44100) -> [Int16] {
    let totalFrames = Int(totalDuration * Double(sampleRate))
    var out = [Int16](repeating: 0, count: totalFrames * 2)

    // Modern uplifting sports-tech progression (Am - F - C - G)
    let bassFreqs: [Double] = [55.00, 43.65, 65.41, 49.00]
    let chordNotes: [[Double]] = [
        [220.00, 261.63, 329.63, 440.00], // Am
        [174.61, 220.00, 261.63, 349.23], // F
        [130.81, 196.00, 261.63, 329.63], // C
        [196.00, 246.94, 293.66, 392.00]  // G
    ]
    let arpPattern = [0, 1, 2, 3, 2, 1, 3, 2]
    let beatDur = 60.0 / bpm
    let barDur = beatDur * 4.0

    // Deterministic PRNG for crisp hi-hat / snare noise
    var noiseState: UInt64 = 0x9E3779B97F4A7C15
    @inline(__always) func nextNoise() -> Double {
        noiseState = noiseState &* 6364136223846793005 &+ 1442695040888963407
        let val = Double((noiseState >> 33) & 0x7FFFFFFF) / Double(0x7FFFFFFF)
        return val * 2.0 - 1.0
    }

    var hpPrev = 0.0

    for i in 0..<totalFrames {
        let t = Double(i) / Double(sampleRate)
        let barIdx = Int(t / barDur)
        let chordIdx = barIdx % 4
        let beatInBar = (t / beatDur).truncatingRemainder(dividingBy: 4.0)
        let beatPos = t.truncatingRemainder(dividingBy: beatDur)
        let sixteenthIdx = Int(t / (beatDur * 0.25))
        let sixteenthPos = t.truncatingRemainder(dividingBy: beatDur * 0.25)

        // Dynamic energy curve: Punchy from second 0, peak energy through screenshots, warm resolve at CTA
        let isOutro = t > (totalDuration - 4.5)
        let grooveGain = isOutro ? max(0.25, 1.0 - (t - (totalDuration - 4.5)) / 4.5) : 1.0

        // 1. Punchy 4-on-the-floor Sports Kick
        let kickEnv = exp(-beatPos * 20.0)
        let kickPitch = 48.0 + 115.0 * exp(-beatPos * 38.0)
        let kick = sin(2.0 * .pi * kickPitch * beatPos) * kickEnv * 0.36 * grooveGain

        // 2. Crisp Clap/Snare on beats 2 & 4
        let rawNoise = nextNoise()
        let hpNoise = rawNoise - hpPrev * 0.85
        hpPrev = rawNoise
        var snare = 0.0
        let bInt = Int(beatInBar)
        if bInt == 1 || bInt == 3 {
            let sEnv = exp(-beatPos * 26.0)
            snare = (hpNoise * 0.65 + sin(2.0 * .pi * 210.0 * beatPos) * 0.35) * sEnv * 0.20 * grooveGain
        }

        // 3. Driving 16th-note Hi-Hat Groove
        let hatAccent = (sixteenthIdx % 2 == 0) ? 0.075 : 0.04
        let hat = hpNoise * exp(-sixteenthPos * 75.0) * hatAccent * grooveGain

        // 4. Driving Sidechained Synth Bass (octave pumping)
        let sidechain = 1.0 - 0.70 * exp(-beatPos * 14.0)
        let bFreq = bassFreqs[chordIdx] * ((sixteenthIdx % 4 == 2) ? 2.0 : 1.0)
        let bassWave = sin(2.0 * .pi * bFreq * t) * 0.7 + sin(4.0 * .pi * bFreq * t) * 0.3
        let bass = bassWave * 0.24 * sidechain

        // 5. Lush Wide Stereo Pad Chords
        let notes = chordNotes[chordIdx]
        var padL = 0.0
        var padR = 0.0
        for (idx, f) in notes.enumerated() {
            let w = 0.14 / Double(idx + 1) + 0.04
            padL += sin(2.0 * .pi * f * t) * w
            padR += sin(2.0 * .pi * (f * 1.004) * t + 0.6) * w
        }
        padL *= sidechain
        padR *= sidechain

        // 6. Modern Plucky Synth Arpeggio (gives high-converting commercial momentum)
        let arpNote = notes[arpPattern[sixteenthIdx % arpPattern.count]] * 2.0
        let arpEnv = exp(-sixteenthPos * 22.0)
        let arpSig = (sin(2.0 * .pi * arpNote * t) * 0.7 + sin(4.0 * .pi * arpNote * t) * 0.3) * arpEnv * 0.14 * grooveGain
        let arpPan = (sixteenthIdx % 2 == 0) ? 0.3 : -0.3

        // 7. Subtle Whoosh Accent right at each dynamic slide transition
        var whoosh = 0.0
        for ct in cutTimes {
            let dt = t - ct
            if dt > -0.25 && dt < 0.22 {
                let wEnv = dt < 0 ? exp(dt * 12.0) : exp(-dt * 14.0)
                whoosh += hpNoise * wEnv * 0.10
            }
        }

        // Master Fade In/Out + Soft Limiter
        let fadeIn = clamp01(t / 0.35)
        let fadeOut = clamp01((totalDuration - t) / 1.8)
        let master = 0.85 * fadeIn * fadeOut

        let mixL = (kick + snare + hat + bass + padL + arpSig * (1.0 - arpPan) + whoosh) * master
        let mixR = (kick + snare + hat + bass + padR + arpSig * (1.0 + arpPan) + whoosh) * master

        out[i * 2]     = Int16(max(-0.98, min(0.98, tanh(mixL))) * 32767.0)
        out[i * 2 + 1] = Int16(max(-0.98, min(0.98, tanh(mixR))) * 32767.0)
    }
    return out
}

// MARK: - Slide Content Renderer

func renderSlideLayer(
    ctx: CGContext,
    slide: SlideSpec,
    localT: Double,
    W: CGFloat,
    H: CGFloat,
    isPortrait: Bool,
    images: [String: CGImage],
    logo: CGImage?,
    alpha: CGFloat,
    offsetX: CGFloat,
    offsetY: CGFloat,
    scale: CGFloat
) {
    let prog = clamp01(localT / slide.duration)

    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: W * 0.5 + offsetX, y: H * 0.5 + offsetY)
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -W * 0.5, y: -H * 0.5)

    // Atmospheric Stadium/Tactical Background
    ctx.setFillColor(cSlate950.cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    if let bg = images[slide.bgKey] {
        let z = 1.04 + 0.08 * CGFloat(prog)
        drawImageAspectFill(ctx, bg, in: CGRect(x: 0, y: 0, width: W, height: H), zoom: z, panX: 0, panY: 0, alpha: 0.42)
    }
    drawGradientOverlay(ctx, rect: CGRect(x: 0, y: 0, width: W, height: H),
                        topColor: RGBA(0x020617, 0.84),
                        midColor: RGBA(0x0f172a, 0.72),
                        bottomColor: RGBA(0x020617, 0.92))

    switch slide.kind {
    case .logoIntro:
        drawRadialGlow(ctx, center: CGPoint(x: W * 0.5, y: H * 0.40), radius: W * 0.55, color: RGBA(0x10b981, 0.28))
        let pop = easeOutBack(localT / 0.65)
        let logoSize: CGFloat = (isPortrait ? 310 : 250) * CGFloat(0.82 + 0.18 * pop)
        let logoCenterY = isPortrait ? H * 0.34 : H * 0.33
        let logoRect = CGRect(x: W * 0.5 - logoSize * 0.5, y: logoCenterY - logoSize * 0.5, width: logoSize, height: logoSize)

        if let lg = logo {
            ctx.saveGState()
            let circle = CGPath(roundedRect: logoRect, cornerWidth: 44, cornerHeight: 44, transform: nil)
            ctx.addPath(circle)
            ctx.clip()
            drawImageUpright(ctx, lg, in: logoRect)
            ctx.restoreGState()
            strokeRoundedRect(ctx, logoRect, radius: 44, color: cEmeraldL, lineWidth: 3.5)
        }

        let textTop = logoRect.maxY + (isPortrait ? 65 : 42)
        if isPortrait {
            // Ultra-strong 2-second Social Media Hook
            let pillW: CGFloat = 560
            let pill = CGRect(x: W * 0.5 - pillW * 0.5, y: textTop - 16, width: pillW, height: 46)
            fillRoundedRect(ctx, pill, radius: 23, color: RGBA(0x064e3b, 0.92))
            strokeRoundedRect(ctx, pill, radius: 23, color: cEmeraldL, lineWidth: 1.8)
            drawText(ctx, "FÜR AMBITIONIERTE TORWARTTRAINER", x: W * 0.5, y: pill.minY + 11, size: 20, color: cEmeraldL, bold: true, align: .center)

            _ = drawWrappedText(ctx, "SCHLUSS MIT ZETTELCHAOS.", centerX: W * 0.5, topY: pill.maxY + 34, maxWidth: W * 0.88, size: 70, lineHeight: 78, color: cWhite, bold: true, align: .center)
            drawText(ctx, "NEXTLEVEL GOALKEEPING PRO", x: W * 0.5, y: pill.maxY + 216, size: 34, color: cEmeraldL, bold: true, align: .center)
            drawText(ctx, "Alle Funktionen in 40 Sekunden", x: W * 0.5, y: pill.maxY + 270, size: 26, color: cSlate200, bold: false, align: .center)
        } else {
            drawText(ctx, "NEXTLEVEL GOALKEEPING PRO", x: W * 0.5, y: textTop, size: 62, color: cWhite, bold: true, heavy: true, align: .center)
            drawText(ctx, "Strukturiertes & ganzheitliches Torwarttraining – Vom Platz für den Platz.", x: W * 0.5, y: textTop + 82, size: 28, color: cEmeraldL, bold: true, align: .center)
            drawText(ctx, "Ab 3,99 € / Monat  ·  nextlevel-gk.de/torwarttrainer", x: W * 0.5, y: textTop + 132, size: 22, color: cSlate200, bold: false, align: .center)
        }

    case .appScreenshot(let stepBadge, let title, let subtitle, let accent, let img):
        // Subtle Top Brand Bar
        let topPad: CGFloat = isPortrait ? 86 : 36
        let sidePad: CGFloat = isPortrait ? 52 : 60
        if let lg = logo {
            ctx.saveGState()
            let r = CGRect(x: sidePad, y: topPad, width: 44, height: 44)
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: 10, cornerHeight: 10, transform: nil))
            ctx.clip()
            drawImageUpright(ctx, lg, in: r)
            ctx.restoreGState()
        }
        drawText(ctx, "NEXTLEVEL GOALKEEPING", x: sidePad + 56, y: topPad + 5, size: 17, color: cWhite, bold: true)
        drawText(ctx, "PRO", x: sidePad + 282, y: topPad + 5, size: 17, color: cEmeraldL, bold: true)
        drawText(ctx, "nextlevel-gk.de/torwarttrainer", x: sidePad + 56, y: topPad + 26, size: 13, color: cSlate400, bold: true)

        // Step Badge Pill
        let badgeW: CGFloat = isPortrait ? 330 : 320
        let badgeH: CGFloat = 38
        let badgeRect: CGRect
        if isPortrait {
            badgeRect = CGRect(x: W * 0.5 - badgeW * 0.5, y: topPad + 92, width: badgeW, height: badgeH)
        } else {
            badgeRect = CGRect(x: W - sidePad - badgeW, y: topPad + 3, width: badgeW, height: badgeH)
        }
        fillRoundedRect(ctx, badgeRect, radius: 19, color: RGBA(0x0f172a, 0.9))
        strokeRoundedRect(ctx, badgeRect, radius: 19, color: accent, lineWidth: 1.8)
        drawText(ctx, stepBadge, x: badgeRect.midX, y: badgeRect.minY + 9, size: 16, color: accent, bold: true, align: .center)

        // Headline & Subtitle
        let lift = CGFloat(1.0 - easeOutCubic(localT / 0.42)) * 22.0
        if isPortrait {
            drawText(ctx, title, x: W * 0.5, y: badgeRect.maxY + 26 + lift, size: 54, color: cWhite, bold: true, heavy: true, align: .center, maxWidth: W - 90)
            _ = drawWrappedText(ctx, subtitle, centerX: W * 0.5, topY: badgeRect.maxY + 96 + lift, maxWidth: W - 110, size: 28, lineHeight: 35, color: cSlate200, bold: false, align: .center)

            // Huge crystal-clear App Screenshot Container in center
            let imgBox = CGRect(x: 42, y: badgeRect.maxY + 205, width: W - 84, height: H - (badgeRect.maxY + 205) - 340)
            let microZoom = CGFloat(1.00 + 0.045 * prog)
            _ = drawImageAspectFitRounded(ctx, img, in: imgBox, radius: 22, microZoom: microZoom, borderColor: accent, alpha: 1.0)

            // Bottom Social Safe-Zone Feature Callout + Price/URL Strip
            let footRect = CGRect(x: 56, y: H - 280, width: W - 112, height: 84)
            fillRoundedRect(ctx, footRect, radius: 22, color: RGBA(0x020617, 0.86))
            strokeRoundedRect(ctx, footRect, radius: 22, color: RGBA(0x10b981, 0.55), lineWidth: 1.5)
            drawText(ctx, "AB 3,99 € / MONAT  ·  14 TAGE KOSTENLOS", x: footRect.midX, y: footRect.minY + 14, size: 20, color: cEmeraldL, bold: true, align: .center)
            drawText(ctx, "https://nextlevel-gk.de/torwarttrainer", x: footRect.midX, y: footRect.minY + 46, size: 22, color: cWhite, bold: true, align: .center)
        } else {
            // Widescreen 16:9: Sleek Title at top, maximized real App Screenshot in center, clean lower-third caption
            drawText(ctx, title, x: W * 0.5, y: topPad + 64 + lift, size: 44, color: cWhite, bold: true, heavy: true, align: .center, maxWidth: W - 180)
            drawText(ctx, subtitle, x: W * 0.5, y: topPad + 118 + lift, size: 22, color: cSlate200, bold: false, align: .center, maxWidth: W - 200)

            let imgBox = CGRect(x: 84, y: topPad + 162, width: W - 168, height: H - (topPad + 162) - 82)
            let microZoom = CGFloat(1.00 + 0.035 * prog)
            _ = drawImageAspectFitRounded(ctx, img, in: imgBox, radius: 20, microZoom: microZoom, borderColor: accent, alpha: 1.0)

            // Subtle clean bottom bar
            drawText(ctx, "Ab 3,99 € / Monat  ·  https://nextlevel-gk.de/torwarttrainer", x: W * 0.5, y: H - 52, size: 20, color: cEmeraldL, bold: true, align: .center)
        }

    case .ctaEndcard:
        drawRadialGlow(ctx, center: CGPoint(x: W * 0.5, y: H * 0.42), radius: W * 0.60, color: RGBA(0x10b981, 0.30))
        let pop = easeOutBack(localT / 0.65)
        let logoSize: CGFloat = (isPortrait ? 230 : 185) * CGFloat(0.86 + 0.14 * pop)
        let cy = isPortrait ? H * 0.28 : H * 0.24
        let logoRect = CGRect(x: W * 0.5 - logoSize * 0.5, y: cy - logoSize * 0.5, width: logoSize, height: logoSize)

        if let lg = logo {
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: logoRect, cornerWidth: 36, cornerHeight: 36, transform: nil))
            ctx.clip()
            drawImageUpright(ctx, lg, in: logoRect)
            ctx.restoreGState()
            strokeRoundedRect(ctx, logoRect, radius: 36, color: cEmeraldL, lineWidth: 3.0)
        }

        let tTop = logoRect.maxY + (isPortrait ? 54 : 38)
        drawText(ctx, "NEXTLEVEL GOALKEEPING PRO", x: W * 0.5, y: tTop, size: isPortrait ? 54 : 62, color: cWhite, bold: true, heavy: true, align: .center, maxWidth: W * 0.90)
        drawText(ctx, "VOM PLATZ FÜR DEN PLATZ.", x: W * 0.5, y: tTop + (isPortrait ? 72 : 76), size: isPortrait ? 30 : 30, color: cEmeraldL, bold: true, align: .center)

        // Price Card
        let pW: CGFloat = isPortrait ? W - 140 : 680
        let pH: CGFloat = isPortrait ? 130 : 108
        let pRect = CGRect(x: W * 0.5 - pW * 0.5, y: tTop + (isPortrait ? 140 : 132), width: pW, height: pH)
        fillRoundedRect(ctx, pRect, radius: 24, color: RGBA(0x0f172a, 0.92))
        strokeRoundedRect(ctx, pRect, radius: 24, color: cEmerald, lineWidth: 2.0)
        drawText(ctx, "AB 3,99 € / MONAT", x: pRect.midX, y: pRect.minY + (isPortrait ? 20 : 14), size: isPortrait ? 48 : 44, color: cWhite, bold: true, heavy: true, align: .center)
        drawText(ctx, "Für Einzeltrainer & Vereine  ·  14 Tage kostenlos testen", x: pRect.midX, y: pRect.minY + (isPortrait ? 82 : 68), size: isPortrait ? 22 : 21, color: cSlate200, bold: true, align: .center)

        // Glowing CTA Button with full Homepage URL
        let btnW: CGFloat = isPortrait ? W - 100 : 820
        let btnH: CGFloat = isPortrait ? 96 : 86
        let btn = CGRect(x: W * 0.5 - btnW * 0.5, y: pRect.maxY + (isPortrait ? 48 : 38), width: btnW, height: btnH)
        let glow = 0.24 + 0.12 * sin(localT * 5.0)
        drawRadialGlow(ctx, center: CGPoint(x: btn.midX, y: btn.midY), radius: btnW * 0.52, color: RGBA(0x10b981, glow))
        fillRoundedRect(ctx, btn, radius: btnH * 0.5, color: cEmerald)
        strokeRoundedRect(ctx, btn, radius: btnH * 0.5, color: cWhite, lineWidth: 2.5)
        drawText(ctx, "https://nextlevel-gk.de/torwarttrainer", x: btn.midX, y: btn.midY - (isPortrait ? 18 : 17), size: isPortrait ? 31 : 32, color: cSlate950, bold: true, align: .center, maxWidth: btnW - 44)
    }

    ctx.restoreGState()
}

// MARK: - Main Video Export (Interleaved AVAssetWriter, Music Only)

func renderShowcaseVideo(
    outputPath: String,
    width: Int,
    height: Int,
    fps: Int32,
    bpm: Double,
    slides: [SlideSpec],
    bgImages: [String: CGImage],
    logo: CGImage?
) throws {
    let url = URL(fileURLWithPath: outputPath)
    try? FileManager.default.removeItem(at: url)

    let transitionDur = 0.42
    var starts: [Double] = []
    var acc = 0.0
    for (idx, s) in slides.enumerated() {
        starts.append(acc)
        acc += s.duration - (idx < slides.count - 1 ? transitionDur : 0.0)
    }
    let totalDuration = acc
    let totalFrames = Int(round(totalDuration * Double(fps)))
    let isPortrait = height > width
    let W = CGFloat(width)
    let H = CGFloat(height)

    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)

    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: width,
        AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: isPortrait ? 9_500_000 : 12_000_000,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoMaxKeyFrameIntervalKey: Int(fps * 2)
        ]
    ]
    let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    videoInput.expectsMediaDataInRealTime = false

    let pbAttrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: videoInput, sourcePixelBufferAttributes: pbAttrs)
    writer.add(videoInput)

    let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVNumberOfChannelsKey: 2,
        AVSampleRateKey: 44100.0,
        AVEncoderBitRateKey: 192_000
    ]
    let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
    audioInput.expectsMediaDataInRealTime = false
    writer.add(audioInput)

    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let cutTimes = Array(starts.dropFirst())
    let audioSamples = generatePromoMusic(totalDuration: totalDuration, bpm: bpm, cutTimes: cutTimes)

    var asbd = AudioStreamBasicDescription(
        mSampleRate: 44100.0,
        mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
        mBytesPerPacket: 4,
        mFramesPerPacket: 1,
        mBytesPerFrame: 4,
        mChannelsPerFrame: 2,
        mBitsPerChannel: 16,
        mReserved: 0
    )
    var formatDesc: CMAudioFormatDescription?
    CMAudioFormatDescriptionCreate(allocator: kCFAllocatorDefault, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &formatDesc)

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

    print("Rendering \(outputPath) (\(width)x\(height), \(totalFrames) frames, \(String(format: "%.2f", totalDuration))s)...")
    fflush(stdout)

    let group = DispatchGroup()
    let videoQueue = DispatchQueue(label: "showcase.video.queue")
    let audioQueue = DispatchQueue(label: "showcase.audio.queue")

    group.enter()
    var frameIdx = 0
    var videoFinished = false
    videoInput.requestMediaDataWhenReady(on: videoQueue) {
        while videoInput.isReadyForMoreMediaData && frameIdx < totalFrames {
            autoreleasepool {
                var pbOpt: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pbOpt)
                guard let pb = pbOpt else { frameIdx += 1; return }
                CVPixelBufferLockBaseAddress(pb, [])

                if let base = CVPixelBufferGetBaseAddress(pb),
                   let ctx = CGContext(data: base, width: width, height: height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: colorSpace, bitmapInfo: bitmapInfo) {

                    ctx.translateBy(x: 0, y: H)
                    ctx.scaleBy(x: 1, y: -1)
                    ctx.interpolationQuality = .high

                    let t = Double(frameIdx) / Double(fps)
                    ctx.setFillColor(cSlate950.cgColor)
                    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

                    // Find active slide(s) including dynamic transition overlaps
                    for i in 0..<slides.count {
                        let sStart = starts[i]
                        let sEnd = sStart + slides[i].duration
                        if t >= sStart && t <= sEnd {
                            let localT = t - sStart
                            var alpha: CGFloat = 1.0
                            var ox: CGFloat = 0.0
                            var oy: CGFloat = 0.0
                            var sc: CGFloat = 1.0

                            // Incoming dynamic transition (for slides > 0)
                            if i > 0 && localT < transitionDur {
                                let p = easeInOutCubic(localT / transitionDur)
                                switch slides[i].transition {
                                case .slideLeft:
                                    ox = W * CGFloat(1.0 - p)
                                    alpha = CGFloat(clamp01(p * 1.4))
                                case .zoomPunch:
                                    sc = CGFloat(0.84 + 0.16 * p)
                                    alpha = CGFloat(p)
                                case .slideUp:
                                    oy = H * 0.45 * CGFloat(1.0 - p)
                                    alpha = CGFloat(p)
                                case .flashGlow:
                                    sc = CGFloat(1.06 - 0.06 * p)
                                    alpha = CGFloat(p)
                                }
                            }

                            // Outgoing dynamic transition (for slides < last)
                            if i < slides.count - 1 && (sEnd - t) < transitionDur {
                                let p = easeInOutCubic((transitionDur - (sEnd - t)) / transitionDur)
                                switch slides[i + 1].transition {
                                case .slideLeft:
                                    ox = -W * 0.35 * CGFloat(p)
                                    alpha = CGFloat(1.0 - p * 0.85)
                                case .zoomPunch:
                                    sc = CGFloat(1.0 + 0.12 * p)
                                    alpha = CGFloat(1.0 - p)
                                case .slideUp:
                                    oy = -H * 0.22 * CGFloat(p)
                                    alpha = CGFloat(1.0 - p)
                                case .flashGlow:
                                    alpha = CGFloat(1.0 - p)
                                }
                            }

                            // Global intro fade-in & outro fade-out
                            if i == 0 && t < 0.25 {
                                alpha *= CGFloat(easeOutCubic(t / 0.25))
                            }
                            if i == slides.count - 1 && (totalDuration - t) < 0.7 {
                                alpha *= CGFloat(clamp01((totalDuration - t) / 0.7))
                            }

                            renderSlideLayer(ctx: ctx, slide: slides[i], localT: localT, W: W, H: H, isPortrait: isPortrait, images: bgImages, logo: logo, alpha: alpha, offsetX: ox, offsetY: oy, scale: sc)

                            // Subtle Emerald Light-Sweep Flash right at transition peak
                            if i > 0 && localT < transitionDur {
                                let flash = sin(clamp01(localT / transitionDur) * .pi)
                                if slides[i].transition == .flashGlow {
                                    ctx.setFillColor(RGBA(0x10b981, 0.22 * flash).cgColor)
                                    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
                                } else {
                                    let barX = W * CGFloat(1.0 - localT / transitionDur)
                                    drawRadialGlow(ctx, center: CGPoint(x: barX, y: H * 0.5), radius: W * 0.25, color: RGBA(0x34d399, 0.16 * flash))
                                }
                            }
                        }
                    }

                    // Bottom timeline progress bar
                    let progW = W * CGFloat(t / totalDuration)
                    ctx.setFillColor(cEmerald.cgColor)
                    ctx.fill(CGRect(x: 0, y: H - 6, width: progW, height: 6))
                }

                CVPixelBufferUnlockBaseAddress(pb, [])
                adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(frameIdx), timescale: fps))
                frameIdx += 1
                if frameIdx % 300 == 0 || frameIdx == totalFrames {
                    print("  Video progress: \(Int(Double(frameIdx) * 100.0 / Double(totalFrames)))% (\(frameIdx)/\(totalFrames))")
                    fflush(stdout)
                }
            }
        }
        if frameIdx >= totalFrames && !videoFinished {
            videoFinished = true
            videoInput.markAsFinished()
            group.leave()
        }
    }

    group.enter()
    let totalAudioFrames = audioSamples.count / 2
    let chunkFrames = 4096
    var offsetFrame = 0
    var audioFinished = false
    audioInput.requestMediaDataWhenReady(on: audioQueue) {
        while audioInput.isReadyForMoreMediaData && offsetFrame < totalAudioFrames {
            let count = min(chunkFrames, totalAudioFrames - offsetFrame)
            let byteCount = count * 4
            var blockBuf: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: byteCount, blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0, dataLength: byteCount, flags: 0, blockBufferOut: &blockBuf)
            if let bb = blockBuf {
                audioSamples.withUnsafeBytes { raw in
                    let ptr = raw.baseAddress!.advanced(by: offsetFrame * 4)
                    CMBlockBufferReplaceDataBytes(with: ptr, blockBuffer: bb, offsetIntoDestination: 0, dataLength: byteCount)
                }
                var sampleBuf: CMSampleBuffer?
                CMAudioSampleBufferCreateReadyWithPacketDescriptions(
                    allocator: kCFAllocatorDefault,
                    dataBuffer: bb,
                    formatDescription: formatDesc!,
                    sampleCount: count,
                    presentationTimeStamp: CMTime(value: CMTimeValue(offsetFrame), timescale: 44100),
                    packetDescriptions: nil,
                    sampleBufferOut: &sampleBuf
                )
                if let sb = sampleBuf { audioInput.append(sb) }
            }
            offsetFrame += count
        }
        if offsetFrame >= totalAudioFrames && !audioFinished {
            audioFinished = true
            audioInput.markAsFinished()
            group.leave()
        }
    }

    group.wait()
    let sema = DispatchSemaphore(value: 0)
    writer.finishWriting { sema.signal() }
    sema.wait()

    if writer.status != .completed {
        throw writer.error ?? NSError(domain: "ShowcaseRender", code: 1, userInfo: [NSLocalizedDescriptionKey: "AVAssetWriter failed"])
    }
    print("DONE -> \(outputPath)")
    fflush(stdout)
}

// MARK: - Load Numbered User Images (0..10) & Run Both Exports

let cwd = FileManager.default.currentDirectoryPath
let bilderDir = "\(cwd)/Marketing_Videos/Bilder"
let bgDir = "\(cwd)/Marketing_Videos/assets"

// Discover and strictly sort by leading number (0, 1, 2, ..., 10)
let fm = FileManager.default
let rawFiles = (try? fm.contentsOfDirectory(atPath: bilderDir)) ?? []
let numberedFiles: [(Int, String)] = rawFiles.compactMap { name in
    if name.hasPrefix(".") { return nil }
    let digits = name.prefix(while: { $0.isNumber })
    guard let num = Int(digits) else { return nil }
    return (num, name)
}.sorted { $0.0 < $1.0 }

var userImgs: [Int: CGImage] = [:]
for (num, name) in numberedFiles {
    if let im = loadImage("\(bilderDir)/\(name)") {
        userImgs[num] = im
        print("Loaded [\(num)] \(name) (\(im.width)x\(im.height))")
    } else {
        print("ERROR loading [\(num)] \(name)")
    }
}

var bgImgs: [String: CGImage] = [:]
for key in ["bg_floodlight_gk", "bg_coach_sideline", "bg_stadium_tactics", "bg_reaction_lights", "bg_gloves_focus"] {
    if let im = loadImage("\(bgDir)/\(key).jpg") { bgImgs[key] = im }
}

let logoImg = userImgs[0] ?? loadImage("\(cwd)/src/assets/Logo.png")

struct MetaSlide {
    let idx: Int
    let badge: String
    let title: String
    let subtitleSocial: String
    let subtitleWeb: String
    let accent: RGBA
    let bgKey: String
    let trans: TransitionStyle
    let durSocial: Double
    let durWeb: Double
}

let screenshotMeta: [MetaSlide] = [
    MetaSlide(idx: 1, badge: "01 / 10 · ÜBUNGSERSTELLUNG", title: "Übungserstellung",
              subtitleSocial: "Interaktives Taktikboard, Animationen & Coaching Points",
              subtitleWeb: "Interaktives Taktikboard mit Animationen, 6-Stufen-Methodik & Coaching Points",
              accent: cEmerald, bgKey: "bg_stadium_tactics", trans: .slideLeft, durSocial: 3.35, durWeb: 3.45),
    MetaSlide(idx: 2, badge: "02 / 10 · TRAININGSPLANUNG", title: "Trainingsplanung",
              subtitleSocial: "Komplette 5-Phasen-Einheit per Drag & Drop in Minuten",
              subtitleWeb: "5-Phasen-Trainingsstruktur per Drag & Drop – gefiltert nach Alter, Material & Kognition",
              accent: cAmber, bgKey: "bg_coach_sideline", trans: .zoomPunch, durSocial: 3.35, durWeb: 3.45),
    MetaSlide(idx: 3, badge: "03 / 10 · PDF-EXPORT", title: "PDF-Export",
              subtitleSocial: "Druckfertige Trainingspläne für Platz & Trainerteam",
              subtitleWeb: "Strukturierte Trainingspläne mit Skizzen & Materialliste als PDF-Export",
              accent: cCyan, bgKey: "bg_stadium_tactics", trans: .slideUp, durSocial: 3.05, durWeb: 3.15),
    MetaSlide(idx: 4, badge: "04 / 10 · LIVE-MODUS", title: "Live-Modus am Platz",
              subtitleSocial: "Offlinefähig · Timer · Live-Wettkämpfe (Gamification)",
              subtitleWeb: "Offlinefähige PWA direkt am Platz mit Live-Timer HUD & motivierenden Wettkämpfen",
              accent: cRose, bgKey: "bg_reaction_lights", trans: .flashGlow, durSocial: 3.35, durWeb: 3.45),
    MetaSlide(idx: 5, badge: "05 / 10 · NACHBEREITUNG", title: "Einheit nachbereiten",
              subtitleSocial: "RPE-Belastung, Platzbelag-Faktor & direktes Debriefing",
              subtitleWeb: "Schnelles Session-Debriefing, Belastungssteuerung nach Platzbelag & Spielererkenntnisse",
              accent: cAmber, bgKey: "bg_gloves_focus", trans: .slideLeft, durSocial: 3.15, durWeb: 3.25),
    MetaSlide(idx: 6, badge: "06 / 10 · PERIODISIERUNG", title: "Saison-Periodisierung",
              subtitleSocial: "Makro-, Meso- & Mikroplanung mit rotem Faden",
              subtitleWeb: "Professionelle Makro-, Meso- und Mikrozyklen abgestimmt auf Team- & Torwarttraining",
              accent: cPurple, bgKey: "bg_stadium_tactics", trans: .zoomPunch, durSocial: 3.40, durWeb: 3.45),
    MetaSlide(idx: 7, badge: "07 / 10 · DATENAUSWERTUNG", title: "Datenauswertung",
              subtitleSocial: "Trainingsinhalte, Präsenz & Entwicklung im Überblick",
              subtitleWeb: "Lückenlose Auswertung von Trainingsschwerpunkten, Anwesenheit & Spielzeiten",
              accent: cEmeraldL, bgKey: "bg_coach_sideline", trans: .slideUp, durSocial: 3.05, durWeb: 3.10),
    MetaSlide(idx: 8, badge: "08 / 10 · DIAGNOSTIK", title: "Belastung & Athletik",
              subtitleSocial: "Belastungssteuerung, 7-teiliger Athletiktest & PHV",
              subtitleWeb: "Belastungssteuerung, 7-teiliger Torwart-Athletiktest inkl. BlazePods & biologischem Alter",
              accent: cCyan, bgKey: "bg_reaction_lights", trans: .slideLeft, durSocial: 3.05, durWeb: 3.10),
    MetaSlide(idx: 9, badge: "09 / 10 · TAKTIK & MENTAL", title: "4-Säulen-Diagnostik",
              subtitleSocial: "Technik, Taktik-Radar, Athletik & Mentalprofil",
              subtitleWeb: "Messbare Fortschritte in Technik, Taktik-Radar, Athletik und Mentalität",
              accent: cPurple, bgKey: "bg_gloves_focus", trans: .flashGlow, durSocial: 3.05, durWeb: 3.10),
    MetaSlide(idx: 10, badge: "10 / 10 · ENTWICKLUNG", title: "Messbare Entwicklung",
              subtitleSocial: "Transparente Berichte für Keeper, Trainer & Verein",
              subtitleWeb: "Professionelle Entwicklungsberichte für Torhüter, Cheftrainer und Vereinsleitung",
              accent: cEmerald, bgKey: "bg_floodlight_gk", trans: .zoomPunch, durSocial: 3.05, durWeb: 3.10)
]

func buildSlides(isSocial: Bool) -> [SlideSpec] {
    var list: [SlideSpec] = []
    // 0) Logo Intro (strong 0-2s hook in Social, cinematic intro in YouTube)
    list.append(SlideSpec(duration: isSocial ? 3.20 : 3.60, transition: .flashGlow, bgKey: "bg_floodlight_gk", kind: .logoIntro))
    // 1..10) User's numbered app screenshots in exact order
    for m in screenshotMeta {
        if let img = userImgs[m.idx] {
            list.append(SlideSpec(
                duration: isSocial ? m.durSocial : m.durWeb,
                transition: m.trans,
                bgKey: m.bgKey,
                kind: .appScreenshot(stepBadge: m.badge, title: m.title, subtitle: isSocial ? m.subtitleSocial : m.subtitleWeb, accent: m.accent, image: img)
            ))
        }
    }
    // CTA Endcard (keeps total runtime strictly <= 40.0s accounting for 11 x 0.42s = 4.62s overlaps!)
    // Social: 3.20 + 31.85 + 8.60 - 4.62 = 39.03s -> let's use 8.4s? No, 5.2s CTA is punchier: 3.20 + 31.85 + 6.50 - 4.62 = 36.93s; let's hit ~38.8s!
    list.append(SlideSpec(duration: isSocial ? 7.80 : 7.60, transition: .flashGlow, bgKey: "bg_stadium_tactics", kind: .ctaEndcard))
    return list
}

do {
    try renderShowcaseVideo(
        outputPath: "\(cwd)/Marketing_Videos/NextLevel_Goalkeeping_PRO_Social_9x16_40s.mp4",
        width: 1080, height: 1920, fps: 30, bpm: 122.0,
        slides: buildSlides(isSocial: true), bgImages: bgImgs, logo: logoImg
    )
    try renderShowcaseVideo(
        outputPath: "\(cwd)/Marketing_Videos/NextLevel_Goalkeeping_PRO_YouTube_16x9_40s.mp4",
        width: 1920, height: 1080, fps: 30, bpm: 110.0,
        slides: buildSlides(isSocial: false), bgImages: bgImgs, logo: logoImg
    )
} catch {
    fputs("ERROR: \(error)\n", stderr)
    exit(1)
}
