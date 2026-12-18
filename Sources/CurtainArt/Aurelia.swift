import SceneKit

extension Studio {
  func aurelia() {
    let pearl = material(0xe4f4ff, 0.19, 0.31)
    let silver = material(0x9baec8, 0.78, 0.29)
    let night = material(0x253b61, 0.64)
    let brass = material(0xf2ad53, 0.78, 0.22)
    let aqua = lit(0x41eeff, 2.6)
    let gold = lit(0xffbf56, 2.6)
    let glass = material(0x237fb2, 0.52, 0.12, 0.115)
    let deck = fixed
    deck.column(pearl, -0.15, 3.55, 0.3, 3.76, 128)
    deck.column(night, -0.48, 3.34, 0.38, 3.56, 128)
    deck.column(silver, -0.79, 2.83, 0.25, 3.37, 128)
    deck.column(pearl, -1.085, 2.19, 0.33, 2.87, 128)
    deck.column(night, -1.36, 1.76, 0.28, 2.23)
    deck.column(silver, -1.67, 1.1, 0.39, 1.8)
    for (j, r) in [3.71, 3.53, 3.35, 2.83, 2.18, 1.77, 1.09].enumerated() {
      let y: CGFloat = [-0.059, -0.319, -0.64, -0.911, -1.23, -1.48, -1.84][j]
      deck.ring(j % 2 == 0 ? brass : aqua, y, CGFloat(r), 0.033)
    }
    for j in 0..<96 {
      let rib = deck.radial(CGFloat(j) * tau / 96, 3.48, -0.455)
      rib.box(j % 4 == 0 ? gold : silver, 0, 0, 0, 0.082, 0.21, 0.067).eulerAngles.x = 0.47
      if j % 3 == 0 {
        rib.beam(silver, V(0, -0.32, -0.28), V(0, -1.18, -1.96), 0.046)
        let length = 0.35 + dice.unit() * 0.65
        let needle = rib.group(0, -0.56, -1.24)
        needle.column(night, -length / 2, 0.024, length, 0.102, 6)
        needle.sphere(aqua, 0, -length, 0, 0.022)
      }
    }
    deck.column(glass, -2.45, 0.14, 1.26, 1.14, 12)
    deck.column(aqua, -3.31, 0.007, 0.48, 0.127, 12)
    for i in 0..<12 {
      let blade = deck.radial(CGFloat(i) * tau / 12, 0, -1.85)
      blade.beam(i % 2 == 0 ? aqua : brass, V(0, 0, 1.13), V(0, -1.25, 0.14), 0.024)
    }
    for i in 0..<3 {
      let orbit = model.group(0, -2.18 - 0.16 * CGFloat(i), 0)
      let g = orbit.group()
      g.eulerAngles.z = [0.32, -0.27, 0.14][i]
      let r: CGFloat = [2.92, 2.4, 1.48][i]
      g.ring(i == 1 ? aqua : gold, 0, r, 0.018)
      for j in 0..<4 {
        let jewel = g.radial(CGFloat(j) * tau / 4, r)
        jewel.sphere(i == 1 ? gold : aqua, 0, 0, 0, 0.057)
      }
      motions.append { t in orbit.eulerAngles.y = (i == 1 ? -1 : 1) * t * (0.16 + CGFloat(i) * 0.04)
      }
    }

    deck.column(material(0x18e6e7, 0.32, 0.09, 0.74), 0.016, 3.34, 0.032, nil, 128)
    for r in [3.36, 3.48, 2.67] as [CGFloat] { deck.ring(pearl, 0.06, r, 0.048) }
    deck.column(pearl, 0.10, 2.72, 0.2, 2.65)
    deck.column(silver, 0.28, 1.53, 0.23)
    deck.ring(gold, 0.37, 1.54, 0.026)
    deck.column(pearl, 0.43, 1.63, 0.12)
    for j in 0..<60 {
      let line = deck.radial(tau * CGFloat(j) / 60, 2.54, 0.211)
      line.box(brass, 0, 0, 0, 0.018, 0.011, 0.22)
      if j % 5 == 0 { line.sphere(aqua, 0, 0.034, 0, 0.043) }
    }
    for r in [1.64, 1.75, 2.44, 2.63] as [CGFloat] {
      deck.ring(r == 1.75 ? aqua : brass, 0.208, r, 0.019)
    }
    for j in 0..<12 {
      let path = deck.radial(tau * CGFloat(j) / 12, 3.02)
      path.box(pearl, 0, 0.122, 0, 0.32, 0.097, 0.91, 0.027)
      for l in [-1, 1] as [CGFloat] {
        let p = path.group(0.42 * l, 0, 0.02)
        p.column(brass, 0.071, 0.27, 0.108, nil, 18)
        p.column(material(0x328171), 0.139, 0.256, 0.05, nil, 18)
        tree(p, 0, 0.16, 0, 0.32 + dice.unit() * 0.36)
      }
    }
    func spire(_ x: CGFloat, _ z: CGFloat, _ r: CGFloat, _ h: CGFloat, _ base: CGFloat) {
      let n = deck.group(x, base, z)
      n.column(silver, 0.09, r * 1.19, 0.18, nil, 12)
      n.column(glass, 0.39 * h, r, h * 0.78, r * 0.69, 8)
      n.column(material(0x69cdec, 0.55, 0.11, 0.16), h * 0.89, r * 0.69, 0.22 * h, 0.016, 8)
      for j in 0..<8 {
        let fin = n.radial(tau * CGFloat(j) / 8, 0)
        fin.beam(j % 2 == 0 ? pearl : brass, V(0, 0, r), V(0, 0.78 * h, r * 0.7), r * 0.067)
        fin.beam(j % 2 == 0 ? brass : aqua, V(0, 0.78 * h, r * 0.7), V(0, h, 0.012), r * 0.028)
        let facet = fin.radial(tau / 16, 0)
        for k in 1..<Int(h * 4.6) {
          let y = CGFloat(k) * 0.166
          let width = r * (1 - 0.39 * y / h)
          facet.box(
            dice.unit() < 0.26 ? gold : lit(0x69cfff, 0.78), 0, y, width * 0.93, width * 0.53,
            0.027, 0.024)
        }
      }
      for y in [0.14, 0.52, 0.755] as [CGFloat] {
        let r1 = r * (1 - 0.39 * y)
        n.column(silver, h * y, r1 + 0.04, 0.045, nil, 8)
        n.column(aqua, h * y - 0.031, r1 + 0.032, 0.016, nil, 8)
      }
      n.ring(brass, h * 0.78, r * 0.68, 0.027)
      n.column(silver, h + 0.07, 0.023, 0.22, 0.01, 8)
      n.sphere(gold, 0, h + 0.18, 0, 0.036)
    }
    spire(0, -0.24, 0.56, 4.33, 0.49)
    spire(-0.98, 0.15, 0.36, 2.93, 0.49)
    spire(0.93, 0.31, 0.31, 2.35, 0.49)
    spire(0.67, -1.01, 0.32, 3.14, 0.49)
    spire(-0.86, -1.01, 0.27, 2.05, 0.49)
    spire(0.1, 0.86, 0.33, 1.78, 0.49)
    for a in [0.24, 2.47, 4.26] as [CGFloat] {
      let dome = deck.radial(a, 2.08, 0.2)
      dome.column(pearl, 0.13, 0.68, 0.26)
      dome.ring(brass, 0.27, 0.68, 0.037)
      dome.sphere(material(0x70eafa, 0.36, 0.08, 0.13, 0.36), 0, 0.27, 0, 0.645, 36)
      for j in 0..<6 {
        dome.radial(tau * CGFloat(j) / 12, 0).ring(pearl, 0.27, 0.65, 0.017).eulerAngles.x = .pi / 2
      }
      dome.ring(silver, 0.65, 0.53, 0.016)
      dome.sphere(gold, 0, 0.95, 0, 0.047)
      tree(dome, 0, 0.25, 0, 0.48)
    }
    for a in [1.32, 3.34, 5.35] as [CGFloat] {
      let garden = deck.radial(a, 2.1, 0.2)
      for j in 0..<3 {
        let tier = garden.group(0, 0.12 + CGFloat(j) * 0.24, 0)
        let r = 0.59 - CGFloat(j) * 0.106
        tier.column(pearl, 0, r, 0.226)
        tier.column(material(0x339779), 0.12, r * 0.96, 0.06)
        tier.ring(brass, 0.08, r, 0.019)
      }
      tree(garden, 0, 0.75, 0, 0.8)
      for j in 0..<6 {
        garden.box(pearl, 0, 0.04 + CGFloat(j) * 0.058, 0.93 - CGFloat(j) * 0.11, 0.42, 0.07, 0.13)
      }
    }
    train(radius: 4.61, y: 0.29, coastal: false)
    for j in 0..<3 {
      let n = model.group()
      let drone = n.group()
      drone.sphere(pearl, 0, 0, 0, 0.132).scale = V(1.65, 0.67, 1)
      drone.box(silver, 0, 0, 0, 0.12, 0.046, 0.61, 0.018)
      for s in [-1, 1] as [CGFloat] { drone.group(0, 0, s * 0.28).ring(aqua, 0, 0.09, 0.018) }
      drone.sphere(gold, 0.18, 0, 0, 0.044)
      motions.append { t in
        let a = CGFloat(j) * tau / 3 + 0.95 + t * 0.177
        drone.position = V(5.65 * sin(a), 2.35 + sin(a * 2) * 0.65, 3.26 * cos(a))
        drone.eulerAngles.y = a
      }
    }
    let mist = SCNMaterial()
    mist.lightingModel = .constant
    mist.diffuse.contents = Panorama.cloud()
    mist.writesToDepthBuffer = false
    for i in 0..<15 {
      let n = model.group()
      let width = 3 + dice.unit() * 3.8
      let cloud = n.part(
        SCNPlane(width: width, height: width * 0.39), mist, 0, -1.65 - dice.unit() * 2.9,
        5 + dice.unit() * 3.5)
      cloud.castsShadow = false
      cloud.opacity = 0.54
      cloud.constraints = [SCNBillboardConstraint()]
      motions.append { t in n.eulerAngles.y = CGFloat(i) * 2.4 + t * 0.029 }
    }
    sparkles(count: 110, coastal: false)
  }
}
