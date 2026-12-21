import AgentCurtainCore
import SceneKit

func image(_ width: Int, _ height: Int, _ draw: (CGContext, CGFloat, CGFloat) -> Void)
  -> CGImage
{
  let c = CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.translateBy(x: 0, y: CGFloat(height))
  c.scaleBy(x: 1, y: -1)
  draw(c, CGFloat(width), CGFloat(height))
  return c.makeImage()!
}

extension CGContext {
  func ramp(_ colors: [Int], _ stops: [CGFloat], _ h: CGFloat) {
    let gradient = CGGradient(
      colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
      colors: colors.map { color($0).cgColor } as CFArray, locations: stops)!
    drawLinearGradient(
      gradient, start: .zero, end: CGPoint(x: 0, y: h), options: [.drawsAfterEndLocation])
  }

  func haze(
    _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ hex: Int, _ a: CGFloat
  ) {
    saveGState()
    translateBy(x: x, y: y)
    scaleBy(x: rx, y: ry)
    let gradient = CGGradient(
      colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
      colors: [color(hex, a).cgColor, color(hex, a * 0.4).cgColor, color(hex, 0).cgColor]
        as CFArray, locations: [0, 0.43, 1])!
    drawRadialGradient(
      gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
    restoreGState()
  }

  func oval(
    _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ hex: Int, _ a: CGFloat = 1
  ) {
    setFillColor(color(hex, a).cgColor)
    fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
  }
}

public enum Panorama {
  public static func palette(_ theme: Theme) -> [NSColor] {
    switch theme {
    case .aurelia: return [0x030817, 0x102450, 0x285587, 0x122959].map { color($0) }
    case .yunagi: return [0x110d2e, 0x44214e, 0x94484a, 0x251a34].map { color($0) }
    case .kyoto: return [0x041325, 0x154659, 0x36767b, 0x06141d].map { color($0) }
    case .solaris: return [0x010313, 0x151938, 0x36254a, 0x050817].map { color($0) }
    case .aurora: return [0x060938, 0x244581, 0x379987, 0x191643].map { color($0) }
    case .cyber: return [0x100826, 0x412458, 0x155077, 0x030922].map { color($0) }
    case .random, .minimal: return [.black, .black]
    }
  }
  static func studio(_ blue: Bool) -> CGImage {
    image(1024, 512) { c, w, h in
      c.ramp(
        blue
          ? [0xcaeaff, 0x779cd6, 0xf8efff, 0x4c76b3, 0x273861]
          : [0xbcbfff, 0xa492ef, 0xffbf83, 0x603056, 0x221532],
        [0, 0.28, 0.49, 0.55, 1], h)
      c.haze(0.3 * w, 0.42 * h, 130, 65, 0xffffff, 1)
      for x in [0.1, 0.56, 0.74, 0.93] as [CGFloat] {
        c.setFillColor(color(0xfaffff, 0.86).cgColor)
        c.fill(CGRect(x: x * w, y: 0.25 * h, width: w * 0.022, height: h * 0.28))
      }
    }
  }

  static func cloud() -> CGImage {
    image(480, 180) { c, w, h in
      var dice = Dice(seed: 80)
      for _ in 0..<58 {
        let x = dice.signed()
        let y = h * (0.57 + dice.signed() * 0.09 - 0.11 * (1 - x * x))
        c.haze(
          w * (0.5 + 0.34 * x), y, w * (0.085 + dice.unit() * 0.1), h * (0.11 + dice.unit() * 0.32),
          0xd2eaff, 0.22)
      }
    }
  }

  // A 2:1 latitude-longitude texture is projected as a surrounding sky by SceneKit.
  static func sky(_ theme: Theme, aspect: CGFloat) -> CGImage {
    if theme == .aurelia { return celestialDome(aspect) }
    let height = Int(min(3200, 2160 / aspect))
    if theme != .yunagi { return nightSky(theme, height: height == 1080 ? 1081 : height) }
    return image(2160, height == 1080 ? 1081 : height) { c, w, h in
      var d = Dice()
      let sun = w * 0.216
      let horizon = h * 0.374
      do {
        c.ramp(
          [0x19163e, 0x634172, 0xdc6874, 0xff8b49, 0xffc375, 0xa05666, 0x412d57, 0x111331],
          [0, 0.095, 0.225, 0.33, 0.374, 0.38, 0.58, 1], h)
        c.haze(sun, horizon - 0.093 * h, w * 0.46, h * 0.35, 0xff9b4d, 0.95)
        c.haze(sun, horizon - 0.093 * h, h * 0.24, h * 0.24, 0xffca59, 0.9)
      }
      for _ in 0..<(240) {
        let x = d.unit() * w
        let y = d.unit() * h * (0.22)
        let r = pow(d.unit(), 6) * 1.5 + 0.38
        c.oval(x, y, r, r, 0xf3fbff, d.unit() * 0.72)
        if r > 1.7 {
          c.haze(x, y, 12, 12, 0xabdbff, 0.6)
          c.oval(x, y, 0.65, 6, 0xffffff, 0.6)
          c.oval(x, y, 5, 0.55, 0xffffff, 0.6)
        }
      }
      do {
        let sy = horizon - 0.094 * h
        c.oval(sun, sy, h * 0.054, h * 0.054, 0xffedab)
        c.haze(sun, sy, h * 0.109, h * 0.109, 0xfff6ca, 0.8)
      }
      // Wind-sheared bands of dusk clouds.
      for _ in 0..<50 {
        let x = d.unit() * w
        let y = h * (0.10 + d.unit() * 0.25)
        let length = w * (0.015 + d.unit() * 0.13)
        let tint = d.pick([0xffaf80, 0xffcf9b, 0xa04072])
        c.haze(x, y, length, h * (0.008), tint, 0.3)
        for _ in 0..<12 {
          let dx = d.signed() * length
          c.haze(
            x + dx, y + dx * 0.025 + h * d.signed() * (0.003), length * 0.48, h * (0.002), tint,
            0.18)
        }
      }
      do {
        for layer in 0..<3 {
          c.beginPath()
          c.move(to: CGPoint(x: 0, y: horizon))
          var noise: CGFloat = 0
          for i in stride(from: 0, through: Int(w), by: 3) {
            let x = CGFloat(i)
            noise = noise * 0.86 + d.signed() * 0.0018
            let ridge =
              abs(sin(0.005 * x + CGFloat(layer)) * cos(0.012 * x + CGFloat(layer))) * 0.046
            let valley = min(1, abs(x - sun) / h * 3.1)
            c.addLine(
              to: CGPoint(
                x: x, y: horizon - h * ((ridge + 0.028) * valley / (1 + CGFloat(layer)) + noise)))
          }
          c.addLine(to: CGPoint(x: w, y: horizon))
          c.setFillColor(color([0xb65e6e, 0x814668, 0x563456][layer], 0.74).cgColor)
          c.fillPath()
        }
        c.saveGState()
        c.clip(to: CGRect(x: 0, y: horizon, width: w, height: h))
        c.haze(sun, horizon, h * 0.19, h * 0.78, 0xff813c, 0.87)
        c.haze(sun, horizon, h * 0.075, h * 0.45, 0xffac43, 0.84)
        c.haze(w * 0.5, h * 0.65, w * 0.4, h * 0.34, 0x080a25, 0.94)
        for _ in 0..<18400 {
          let depth = pow(d.unit(), 1.45)
          let x = w * d.unit()
          let y = horizon + depth * (h - horizon)
          c.oval(
            x, y, (2 + depth * 24) * d.unit(), 0.35 + depth * d.unit() * 1.7,
            d.pick([0x25163b, 0x9f7399, 0xdb97a0, 0x130e29]), d.unit() * 0.31)
        }
        for _ in 0..<2000 {
          let depth = pow(d.unit(), 2)
          let spread = d.signed() * d.unit()
          let x = sun + spread * (0.052 + depth * 0.13) * h
          let y = horizon + depth * h * 0.65
          c.oval(
            x, y, (1 + depth * 35) * d.unit() + 2, 0.6 + d.unit() * 1.3,
            d.pick([0xffec9e, 0xff9242, 0xffd875]), (1 - depth) * (1 - abs(spread)))
        }
        c.restoreGState()
      }
    }
  }
}

extension Panorama {
  static func lightShaft() -> CGImage {
    image(48, 256) { c, w, h in
      let gradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [
          color(0xffdd8a, 0.34).cgColor, color(0xffb35a, 0.12).cgColor, color(0xff8449, 0).cgColor,
        ] as CFArray,
        locations: [0, 0.34, 1])!
      c.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: h), options: [])
    }
  }

  static func reflection(seed: UInt64) -> CGImage {
    image(1536, 1536) { c, w, h in
      var dice = Dice(seed: seed)
      let k = w / 14
      c.haze(w / 2, h / 2, k * 5.7, k * 5.3, 0x110d25, 0.88)
      for j in -4...4 {
        let x = w / 2 + k * CGFloat(j) * 0.94
        let z = sqrt(max(0, 15.8 - pow(CGFloat(j) * 0.94, 2)))
        let top = h / 2 + k * z
        let length = k * (1.1 + dice.unit() * 1.8)
        c.haze(x, top, k * 0.38, length, 0xff6036, 0.22)
        for _ in 0..<90 {
          let fall = dice.unit()
          let dx = dice.signed()
          let y = top + fall * length
          let alpha = (1 - fall) * (1 - abs(dx)) * dice.unit()
          c.oval(
            x + dx * 0.29 * k, y, 1 + dice.unit() * 14, 1 + dice.unit() * 3.8,
            dice.pick([0xffc458, 0xff6b1c, 0xffb05e, 0xff663e]), alpha)
        }
      }
      for _ in 0..<470 {
        let a = dice.unit() * tau
        let r = (3.8 + pow(dice.unit(), 2) * 1.35) * k
        c.oval(
          w / 2 + r * sin(a), h / 2 + r * cos(a), dice.unit() * 13, 0.6 + dice.unit() * 1.8,
          0xe5c7dc, dice.unit() * 0.54)
      }
    }
  }
}

extension Panorama {
  private static func celestialDome(_ aspect: CGFloat) -> CGImage {
    image(4096, 2048) { c, w, h in
      let center = h * (0.5 + atan(4.9 / 17.8) / CGFloat.pi)
      let span = h * (2 * atan(max(0.302, 0.42 / aspect)) / CGFloat.pi)
      let stops: [CGFloat] = [0, 0.25, 0.46, 0.62, 0.81, 1]
      let locations = stops.map { max(0, min(1, (center + ($0 - 0.5) * span) / h)) }
      c.ramp([0x020820, 0x0d275c, 0x2c72ad, 0x83c8e1, 0x386ab1, 0x0b224d], locations, h)
      var d = Dice(seed: 103)
      for j in 0..<8 {
        let x = (CGFloat(j) + 0.5) * w / 8
        c.haze(x, center + 0.10 * span, 268, 0.34 * span, j % 2 == 0 ? 0x60c7fd : 0xffc3a3, 0.65)
      }
      for _ in 0..<6300 {
        let x = d.unit() * w
        let y = center + (d.unit() * 0.57 - 0.54) * span
        let r = 0.22 + pow(d.unit(), 7) * 0.73
        c.oval(x, y, r, r, 0xe3faff, 0.28 + 0.7 * d.unit())
        if r > 0.9 {
          c.haze(x, y, 5, 5, 0x9ac9ff, 0.7)
          c.oval(x, y, 0.37, 2.6, 0xffffff, 0.65)
          c.oval(x, y, 2.2, 0.29, 0xffffff, 0.65)
        }
      }
      for _ in 0..<360 {
        let x = d.unit() * w
        let y = center + (0.015 + d.unit() * 0.53) * span
        let r = 12 + d.unit() * 73
        let tint = d.pick([0xf4e3ed, 0xaee2ff, 0x81a5e6])
        c.haze(x, y, r * 1.6, r * 0.38, tint, 0.22)
        for _ in 0..<8 {
          c.haze(x + d.signed() * r, y + d.signed() * r * 0.13, r * 0.46, r * 0.20, tint, 0.22)
        }
      }
    }
  }
}
