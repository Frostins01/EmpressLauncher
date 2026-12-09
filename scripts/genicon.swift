import CoreGraphics
import ImageIO
import Foundation

let S = 1024
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8,
                    bytesPerRow: 0, space: cs,
                    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!

// Фон
let bg = CGGradient(colorsSpace: cs, colors: [
    CGColor(red: 0.08, green: 0.03, blue: 0.24, alpha: 1),
    CGColor(red: 0.45, green: 0.15, blue: 0.75, alpha: 1),
    CGColor(red: 0.98, green: 0.42, blue: 0.68, alpha: 1)
] as CFArray, locations: [0, 0.55, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])

// Свечение
let glow = CGGradient(colorsSpace: cs, colors: [
    CGColor(red: 1, green: 1, blue: 1, alpha: 0.35),
    CGColor(red: 1, green: 1, blue: 1, alpha: 0)
] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 560), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 560), endRadius: 560, options: [])

// Корона
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 40,
              color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.4))
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.97))
ctx.beginPath()
ctx.move(to: CGPoint(x: 272, y: 400))
ctx.addLine(to: CGPoint(x: 272, y: 650))
ctx.addLine(to: CGPoint(x: 392, y: 520))
ctx.addLine(to: CGPoint(x: 512, y: 705))
ctx.addLine(to: CGPoint(x: 632, y: 520))
ctx.addLine(to: CGPoint(x: 752, y: 650))
ctx.addLine(to: CGPoint(x: 752, y: 400))
ctx.closePath()
ctx.fillPath()
ctx.addEllipse(in: CGRect(x: 244, y: 640, width: 56, height: 56))
ctx.addEllipse(in: CGRect(x: 484, y: 695, width: 56, height: 56))
ctx.addEllipse(in: CGRect(x: 724, y: 640, width: 56, height: 56))
ctx.fillPath()
let band = CGPath(roundedRect: CGRect(x: 272, y: 322, width: 480, height: 62),
                  cornerWidth: 31, cornerHeight: 31, transform: nil)
ctx.addPath(band)
ctx.fillPath()
ctx.restoreGState()

// Камень на короне
ctx.setFillColor(CGColor(red: 0.95, green: 0.35, blue: 0.65, alpha: 1))
ctx.fillEllipse(in: CGRect(x: 494, y: 335, width: 36, height: 36))

// Стеклянный блик сверху
ctx.saveGState()
ctx.clip(to: CGRect(x: 0, y: 512, width: 1024, height: 512))
let shine = CGGradient(colorsSpace: cs, colors: [
    CGColor(red: 1, green: 1, blue: 1, alpha: 0.22),
    CGColor(red: 1, green: 1, blue: 1, alpha: 0)
] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(shine, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 0, y: 512), options: [])
ctx.restoreGState()

let img = ctx.makeImage()!
let url = URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL
let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, img, nil)
CGImageDestinationFinalize(dest)
