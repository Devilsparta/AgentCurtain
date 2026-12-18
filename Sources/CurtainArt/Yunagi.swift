import SceneKit

extension Studio {
  func yunagi() {
    let stone = material(0x574e59, 0, 0.93)
    let stoneLight = material(0x9a857e)
    let timber = material(0x552d2a)
    let roof = material(0x25243c, 0.19, 0.6)
    let ember = lit(0xff9a28, 3)
    let cream = material(0xffe0b2)
    let iron = material(0x232438, 0.54)
    let vermilion = material(0xc33021, 0.29)
    let quay = fixed
    func wall(_ radius: CGFloat, _ base: CGFloat, _ height: CGFloat, _ rows: Int) {
      quay.column(stone, base + height / 2, radius - 0.035, height, nil, 96)
      let count = Int(radius * 15)
      for j in 0..<rows {
        let h = height / CGFloat(rows)
        for i in 0..<count {
          let theta = tau * (CGFloat(i) + (j % 2 == 0 ? 0 : 0.5)) / CGFloat(count)
          let block = quay.radial(theta, radius - 0.065, base + h * (0.5 + CGFloat(j)))
          let m = material(dice.pick([0x8b746f, 0x64545c, 0x554c58, 0x786369, 0x675767]))
          block.box(m, 0, 0, 0, tau * radius / CGFloat(count) * 0.973, h * 0.945, 0.14, 0.014)
        }
      }
      quay.column(stoneLight, base + height + 0.015, radius + 0.023, 0.055, nil, 96)
    }
    wall(3.47, -0.68, 0.72, 4)
    wall(2.07, 0.08, 0.61, 3)
    wall(0.96, 0.72, 0.52, 3)
    // Stepped approaches from the seaside promenade to the top of the hill.
    for a in [0.025, 1.79, 3.23, 4.29] as [CGFloat] {
      let ramp = quay.radial(a, 2.04)
      for j in 0..<10 {
        ramp.box(
          stoneLight, 0, 0.093 + CGFloat(j) * 0.065, 0.91 - CGFloat(j) * 0.095, 0.43, 0.092, 0.114)
      }
      for s in [-0.24, 0.24] as [CGFloat] {
        ramp.beam(timber, V(s, 0.38, 0.95), V(s, 1.02, 0.03), 0.023)
        for j in 0..<4 {
          let y = 0.12 + 0.21 * CGFloat(j)
          let z = 0.94 - 0.301 * CGFloat(j)
          ramp.beam(timber, V(s, y, z), V(s, y + 0.28, z), 0.022)
        }
      }
    }

    func house(_ n: SCNNode, _ w: CGFloat, _ d: CGFloat, _ floors: Int, _ tint: Int) {
      let h = CGFloat(floors) * 0.5
      let stucco = material(tint)
      let tiles = material(dice.pick([0x263249, 0x453044, 0x43334d, 0x384059, 0x26324a]), 0.23)
      n.box(stucco, 0, h / 2, 0, w, h, d, 0.012)
      for side in [-1, 1] as [CGFloat] {
        let front = n.group(0, 0, side * d * 0.5)
        for x in [-w / 2, w / 2, 0] {
          front.box(timber, x, h / 2, 0, 0.035, h, 0.053)
        }
        for level in 0..<floors {
          let y = CGFloat(level) * 0.5
          front.box(timber, 0, y + 0.046, 0, w + 0.05, 0.096, 0.066)
          for bay in [-1, 1] as [CGFloat] {
            let sash = front.group(bay * w * 0.25, y + 0.278, 0)
            sash.box(timber, 0, 0, 0, w * 0.41, 0.312, 0.048)
            let lantern = lit(
              dice.pick([0xff9829, 0xff7823, 0xffb044, 0xffb657]), dice.pick([0.9, 1.7, 2.5]))
            sash.box(lantern, 0, 0, 0, w * 0.354, 0.246, 0.058)
            for bar in [-1, 0, 1] as [CGFloat] {
              sash.box(timber, bar * w * 0.088, 0, 0, 0.012, 0.26, 0.069)
            }
            sash.box(timber, 0, 0.037, 0, w * 0.38, 0.014, 0.072)
          }
          if level > 0 {
            front.box(tiles, 0, y, side * 0.075, w + 0.11, 0.052, 0.21).eulerAngles.x = side * 0.22
          }
          n.box(timber, side * w / 2, y + 0.249, 0, 0.046, 0.27, d * 0.54)
          for k in -1...1 {
            n.box(ember, side * w / 2, y + 0.249, CGFloat(k) * d * 0.152, 0.056, 0.2, d * 0.105)
          }
        }
        // Timber gables with a descending row of tile ridges on each face.
        let rise = d * 0.37
        let pitch = atan(rise / (d / 2))
        let slope = hypot(rise, d / 2)
        let panel = n.group(0, h + rise / 2, side * d / 4)
        panel.eulerAngles.x = side * pitch
        panel.box(tiles, 0, 0, 0, w + 0.22, 0.079, slope + 0.19, 0.012)
        let count = Int(w * 10)
        for i in 0...count {
          panel.box(
            roof, (w + 0.15) * (CGFloat(i) / CGFloat(count) - 0.5), 0.046, 0, 0.023, 0.024,
            slope + 0.202)
        }
        n.box(timber, 0, h - 0.03, side * (d * 0.5 + 0.054), w + 0.235, 0.059, 0.056)
        if side < 0 { continue }
        for i in 0..<7 {
          let f = (CGFloat(i) + 0.5) / 7
          n.box(stucco, 0, h + rise * f, 0, w - 0.01, rise / 7 + 0.004, max(0.01, d * (1 - f)))
        }
      }
      n.box(tiles, 0, h + d * 0.37 + 0.05, 0, w + 0.31, 0.084, 0.095, 0.024)
      if dice.unit() > 0.4 {
        let sign = n.group(w * 0.42, 0.378, d / 2 + 0.102)
        sign.column(lit(0xff4218, 1.2), -0.05, 0.06, 0.17, nil, 10)
        sign.column(iron, 0.064, 0.036, 0.065, nil, 8)
        sign.column(iron, -0.144, 0.034, 0.024, nil, 8)
      }
    }
    let plaster = [0xffdeb7, 0xe1b986, 0x965544, 0x813729, 0xffecd1]
    for (a, floors) in [
      (0.36, 1), (0.82, 2), (1.32, 1), (2.16, 2), (2.67, 1), (3.62, 2), (4.02, 1), (5.42, 1),
      (5.91, 2),
    ] {
      let n = quay.radial(CGFloat(a), 2.57, 0.08)
      house(n, 0.82 + dice.unit() * 0.115, 0.70, floors, dice.pick(plaster))
    }
    for (a, floors) in [(0.54, 2), (1.31, 2), (2.29, 1), (3.08, 2), (4.77, 2), (5.56, 1)] {
      let n = quay.radial(CGFloat(a), 1.47, 0.73)
      house(n, 0.8, 0.7, floors, dice.pick(plaster))
    }
    let inn = quay.group(0, 1.28, -0.12)
    inn.eulerAngles.y = -0.28
    house(inn, 1.16, 0.94, 2, 0xffedd9)
    // Hillside greenery and clusters of flowering cherry.
    for (a, r, y, h, pink) in [
      (1.6, 2.72, 0.08, 1.25, true), (1.98, 2.23, 0.08, 0.68, false),
      (2.95, 2.62, 0.08, 1.2, true), (4.22, 2.62, 0.08, 1.0, false), (5.17, 2.37, 0.08, 0.83, true),
      (0.09, 1.51, 0.73, 0.86, true), (3.86, 1.47, 0.73, 1.25, false),
      (2.83, 0.75, 1.28, 1.28, true), (4.68, 0.72, 1.28, 1.1, false),
      (1.31, 0.66, 1.28, 1.21, true),
    ] {
      tree(quay.radial(CGFloat(a), CGFloat(r), CGFloat(y)), 0, 0, 0, CGFloat(h), pink: pink)
    }
    for i in 0..<75 {
      let n = quay.radial(tau * CGFloat(i) / 75, 3.24, 0.09)
      if i % 3 != 0 {
        n.sphere(
          material(dice.pick([0x22605a, 0x507547, 0x4b5b49])), 0, 0.09, 0,
          0.085 + dice.unit() * 0.13, 6)
      }
    }
    func streetlight(_ n: SCNNode) {
      n.column(iron, 0.42, 0.026, 0.84, 0.019, 8)
      n.column(iron, 0.12, 0.048, 0.24, nil, 8)
      n.column(ember, 0.87, 0.066, 0.159, 0.093, 6)
      n.column(iron, 0.992, 0.127, 0.095, 0.019, 6)
      n.ring(iron, 0.795, 0.072, 0.014)
    }
    for j in 0..<14 {
      streetlight(quay.radial(tau * CGFloat(j) / 14 + 0.135, 3.15, 0.085))
    }

    let lighthouse = quay.radial(-1.53, 2.69, 0.08)
    lighthouse.column(stoneLight, 0.113, 0.59, 0.226, 0.53)
    for j in 0..<5 {
      let r: CGFloat = 0.424 - CGFloat(j) * 0.029
      lighthouse.column(
        j % 2 == 0 ? cream : vermilion, 0.48 + CGFloat(j) * 0.514, r, 0.515, r - 0.029)
      let port = lighthouse.radial(1.07, r - 0.013, 0.468 + CGFloat(j) * 0.514)
      port.box(iron, 0, 0, 0, 0.12, 0.19, 0.031)
      port.box(ember, 0, 0, 0, 0.075, 0.137, 0.037)
    }
    lighthouse.column(cream, 2.855, 0.305, 0.14, 0.46)
    lighthouse.column(vermilion, 2.98, 0.515, 0.112)
    lighthouse.ring(iron, 3.255, 0.48, 0.018)
    for j in 0..<16 {
      let p = lighthouse.radial(tau * CGFloat(j) / 16, 0.48, 3.14)
      p.column(iron, 0, 0.012, 0.237, nil, 6)
      if j % 2 == 0 { p.group(0, 0, -0.182).column(iron, 0.145, 0.024, 0.53, nil, 7) }
    }
    lighthouse.column(lit(0xffc34c, 4), 3.305, 0.282, 0.5, nil, 12)
    lighthouse.column(vermilion, 3.695, 0.42, 0.315, 0.043)
    lighthouse.column(iron, 3.952, 0.026, 0.238)
    lighthouse.sphere(ember, 0, 4.09, 0, 0.045)
    let beacon = model.group(lighthouse.position.x, 3.395, lighthouse.position.z)
    let spot = SCNLight()
    spot.type = .spot
    spot.color = color(0xffb350)
    spot.intensity = 64
    spot.spotInnerAngle = 12
    spot.spotOuterAngle = 28
    spot.attenuationEndDistance = 7
    let lamp = beacon.group(0, 0, -0.33)
    lamp.light = spot
    lamp.eulerAngles.x = -0.24
    let shaft = beacon.group(0, 0, -0.32)
    shaft.eulerAngles.x = .pi / 2
    let volume = SCNMaterial()
    volume.lightingModel = .constant
    volume.diffuse.contents = Panorama.lightShaft()
    volume.blendMode = .add
    volume.writesToDepthBuffer = false
    let beam = shaft.column(volume, -1.98, 0.56, 3.96, 0.11, 48)
    let end = SCNMaterial()
    end.colorBufferWriteMask = []
    end.writesToDepthBuffer = false
    beam.geometry?.materials = [volume, end, end]
    beam.castsShadow = false
    motions.append { t in beacon.eulerAngles.y = 1.16 + t * 0.34 }
    train(radius: 3.79, y: 0.17, coastal: true)

    let pier = quay.radial(0.29, 3.93, -0.085)
    for j in 0..<16 {
      let z = CGFloat(j) * 0.108
      pier.box(material(j % 3 == 0 ? 0x995232 : 0xa46846), 0, 0, z, 0.815, 0.075, 0.1, 0.006)
      if j % 5 == 0 {
        for x in [-0.37, 0.37] as [CGFloat] {
          let p = pier.group(x, 0, z)
          p.column(timber, -0.217, 0.058, 0.855, nil, 10)
          p.column(stoneLight, 0.177, 0.063, 0.039, nil, 10)
        }
      }
    }
    for s in [-1, 1] as [CGFloat] {
      for j in 0..<3 {
        for k in 0..<6 {
          func point(_ u: CGFloat) -> V {
            V(s * 0.37, 0.125 - sin(u * CGFloat.pi) * 0.068, 0.54 * (CGFloat(j) + u))
          }
          pier.beam(timber, point(CGFloat(k) / 6), point(CGFloat(k + 1) / 6), 0.011)
        }
      }
    }
    streetlight(pier.group(0.33, 0.04, 1.3))
    for i in 0..<6 {
      let p = quay.radial(0.64 + CGFloat(i) * 0.12, 4.15, -0.24)
      p.sphere(material(0x473748), 0, 0, 0, 0.195 + dice.unit() * 0.18, 6)
    }
    // A little moored fishing skiff.
    let boat = model.group(-0.44, -0.38, 4.53)
    let hull = boat.sphere(vermilion, 0, 0, 0, 0.43, 18)
    hull.scale = V(1.41, 0.34, 0.5)
    boat.sphere(cream, 0, 0.093, 0, 0.42, 20).scale = V(1.39, 0.151, 0.47)
    boat.box(cream, -0.10, 0.25, 0, 0.36, 0.22, 0.28, 0.035)
    boat.box(iron, -0.10, 0.312, 0, 0.38, 0.072, 0.285)
    boat.box(roof, -0.1, 0.385, 0, 0.43, 0.04, 0.33)
    boat.column(timber, 0.53, 0.014, 0.34, nil, 6)
    boat.sphere(ember, 0, 0.714, 0, 0.035)
    boat.eulerAngles.y = 0.25
    motions.append { t in
      boat.eulerAngles.z = sin(t * 1.2) * 0.051
      boat.position.y = -0.36 + 0.036 * sin(t * 1.3)
    }
    for s in [-1, 1] as [CGFloat] {
      boat.beam(timber, V(0, 0.62, 0), V(s * 0.51, 0.108, 0), 0.006)
      boat.box(ember, -0.106, 0.306, s * 0.146, 0.222, 0.056, 0.016)
    }
    let foam = material(0xe1a090, 0, 0.42, 0.44)
    for i in 0..<160 {
      let p = quay.radial(CGFloat(i) * tau / 160, 3.56 + 0.51 * dice.unit(), -0.48)
      p.sphere(foam, 0, 0, 0, 0.018).scale = V(dice.unit() * 6, 0.36, 0.58)
    }
    water()
    sparkles(count: 84, coastal: true)
  }

  private func water() {
    // Horizontal glints on a camera-relative plane below the pier and rails.
    let pool = pivot.group(0, -1.55, 0)
    for index in 0..<2 {
      let sea = SCNMaterial()
      sea.lightingModel = .constant
      sea.diffuse.contents = Panorama.reflection(seed: UInt64(index + 10))
      sea.writesToDepthBuffer = false
      sea.blendMode = .alpha
      let plane = pool.part(SCNPlane(width: 14, height: 14), sea)
      plane.eulerAngles.x = -.pi / 2
      plane.castsShadow = false
      plane.renderingOrder = index + 1
      motions.append { t in
        let phase = t * 1.32 + CGFloat(index) * CGFloat.pi
        plane.opacity = 0.72 + 0.24 * sin(phase)
        plane.position.z = 0.061 * cos(phase)
      }
    }
  }
}
