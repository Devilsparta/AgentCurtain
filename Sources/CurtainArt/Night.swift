import AgentCurtainCore
import SceneKit

extension Panorama {
  static func nightSky(_ theme: Theme, height: Int) -> CGImage {
    image(2160, height) { c, w, h in
      var d = Dice(seed: 431)
      let space = theme == .solaris
      let winter = theme == .aurora
      let city = theme == .cyber
      let colors = palette(theme).map { $0.cgColor }
      let gradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray,
        locations: [0, 0.26, 0.48, 0.94])!
      c.drawLinearGradient(
        gradient, start: .zero, end: CGPoint(x: 0, y: h), options: [.drawsAfterEndLocation])
      if space || winter {
        if space {
          for _ in 0..<560 {
            let u = d.unit()
            let v = 0.81 - 0.69 * u + sin(u * 12) * 0.07 + d.signed() * d.unit() * 0.18
            let r = h * (0.02 + d.unit() * 0.17)
            c.haze(
              u * w, v * h, r * 1.5, r, d.pick([0x194778, 0x6d5bba, 0xb94c81, 0x070f38, 0x060e26]),
              0.15)
          }
        }
        for _ in 0..<(space ? 3200 : 980) {
          let x = w * d.unit()
          let y = h * d.unit()
          let r = 0.3 + pow(d.unit(), 14) * 1.6
          let tint = d.pick([0xffdda8, 0xb0e8ff, 0xfbfbff])
          c.oval(x, y, r, r, tint, d.unit() * 0.88)
          if r > 1.63 {
            c.haze(x, y, 13, 13, 0x84cbff, 0.58)
            c.oval(x, y, 0.47, 7, tint, 0.7)
            c.oval(x, y, 5, 0.43, tint, 0.7)
          }
        }
        if space {
          c.haze(w / 2, h / 2, w * 0.48, h * 0.68, 0x020519, 0.92)
          return
        }
      }
      if !winter && !city {
        c.haze(w * 0.814, h * 0.195, h * 0.29, h * 0.29, 0x78eeee, 0.53)
        c.oval(w * 0.814, h * 0.195, h * 0.049, h * 0.049, 0xbef8ee)
      }
      for layer in 0..<4 {
        let y = (0.39 + CGFloat(layer) * 0.074) * h
        let tint =
          winter
          ? [0x364478, 0x283367, 0x181b51, 0x090f35][layer]
          : city
            ? [0x232452, 0x161e48, 0x0d193b, 0x050b21][layer]
            : [0x1b505b, 0x133948, 0x0b2634, 0x051624][layer]
        if city {
          var x: CGFloat = 0
          while x < w {
            let a = 12 + d.unit() * 79
            let b = y - pow(d.unit(), 2) * h * 0.29
            c.setFillColor(color(tint, 0.72).cgColor)
            c.fill(CGRect(x: x, y: b, width: a, height: h))
            for _ in 0..<24 {
              c.oval(
                x + d.unit() * a, b + d.unit() * h * 0.24, d.unit() * 1.9, 1,
                d.pick([0x55bafa, 0xfe9a9a]), 0.24)
            }
            x += a
          }
        } else {
          c.beginPath()
          c.move(to: CGPoint(x: 0, y: h))
          var noise: CGFloat = 0
          for i in stride(from: 0, through: Int(w), by: 3) {
            let x = CGFloat(i)
            noise = noise * 0.935 + d.signed() * 0.008
            let ridge =
              abs(sin(x * 0.008 + CGFloat(layer)) * cos(x * 0.005)) * (winter ? 0.155 : 0.107)
            c.addLine(to: CGPoint(x: x, y: y - h * (ridge + noise)))
          }
          c.addLine(to: CGPoint(x: w, y: h))
          c.setFillColor(color(tint, 0.89).cgColor)
          c.fillPath()
        }
        c.haze(w / 2, y, w, h * 0.14, winter ? 0x81dfff : 0x52ced4, 0.43)
        for _ in 0..<52 {
          c.haze(
            w * d.unit(), y + h * d.signed() * 0.12, w * (0.03 + 0.23 * d.unit()),
            h * (0.005 + 0.039 * d.unit()), city ? 0xac45ef : 0x84f3fc, 0.088)
        }
      }
      c.haze(w / 2, h * 0.83, w * 0.43, h * 0.23, 0x000312, 0.85)
    }
  }
}

extension Studio {
  func night(_ aspectHeight: CGFloat, target: CGFloat, elevation: CGFloat, fog: Int) {
    pivot.position.y = target
    camera.position = V(0, elevation, 17)
    camera.look(at: pivot.position)
    if let lens = camera.camera {
      lens.fieldOfView = max(lens.fieldOfView, 2 * atan(aspectHeight) * 180 / .pi)
      lens.bloomIntensity = 0.96
      lens.bloomBlurRadius = 12
      lens.bloomThreshold = 0.68
    }
    scene.lightingEnvironment.intensity = 0.26
    scene.fogStartDistance = 18.5
    scene.fogEndDistance = 33
    scene.fogColor = color(fog)
  }

  func point(_ pos: V, _ tint: Int, _ intensity: CGFloat, _ radius: CGFloat) {
    let light = SCNLight()
    light.type = .omni
    light.color = color(tint)
    light.intensity = intensity
    light.attenuationStartDistance = 0.2
    light.attenuationEndDistance = radius
    light.attenuationFalloffExponent = 2
    let node = model.group()
    node.position = pos
    node.light = light
  }

  func luminous(_ map: CGImage, power: CGFloat = 1) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .constant
    m.diffuse.contents = map
    m.diffuse.intensity = power
    m.blendMode = .add
    m.writesToDepthBuffer = false
    m.isDoubleSided = true
    return m
  }

  func halo(_ parent: SCNNode, _ p: V, _ diameter: CGFloat, _ tint: Int, _ strength: CGFloat) {
    let glow = luminous(image(128, 128) { c, _, _ in c.haze(64, 64, 64, 64, tint, strength) })
    let plane = parent.part(SCNPlane(width: diameter, height: diameter), glow, p.x, p.y, p.z)
    plane.constraints = [SCNBillboardConstraint()]
    plane.castsShadow = false
    plane.renderingOrder = 4
  }

  // Interleave falling layers. Wrap outside the frame to avoid hundreds of per-frame transforms.
  func weather(snow: Bool = false) {
    for band in 0..<8 {
      let layer = model.group()
      for _ in 0..<(snow ? 94 : 175) {
        let r = 0.008 + dice.unit() * 0.016
        let flake = layer.sphere(
          lit(0xb0eaff, snow ? 1.6 : 0.8), dice.signed() * 11, dice.signed() * 1.35,
          dice.signed() * 6, snow ? r : r * 0.25, 5)
        if !snow {
          flake.scale.y = 12 + dice.unit() * 15
          flake.eulerAngles.z = -0.17
        }
      }
      SCNTransaction.flush()
      let batch = layer.flattenedClone()
      layer.removeFromParentNode()
      model.addChildNode(batch)
      batch.castsShadow = false
      batch.opacity = snow ? 0.72 : 0.28
      motions.append { t in
        let phase = CGFloat(band) * 2.7 - t * (snow ? 0.57 : 5.8)
        let y = phase - 21.6 * floor(phase / 21.6) - 9
        batch.position = V(snow ? sin(t * 0.54 + CGFloat(band)) : 0.17 * y, y, 0)
      }
    }
  }
}
