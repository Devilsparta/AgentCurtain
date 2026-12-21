import SceneKit

extension Studio {
  // A pleated surface with a softly tapered lower edge and long vertical rays.
  private func ribbon(_ index: Int) {
    let phase = CGFloat(index) * 2.34
    let map = image(1536, 384) { c, w, h in
      var d = Dice(seed: UInt64(181 + index))
      for i in 0..<Int(w) {
        let u = CGFloat(i) / w
        let v = sin(10 * u + phase) * 0.5 + 0.5
        let a = (0.46 + d.unit() * 0.34 + sin(44 * u) * 0.13) * min(1, min(u, 1 - u) * 8)
        let low = NSColor(
          srgbRed: 0.12 + 0.24 * v, green: 1 - 0.42 * v, blue: 0.27 + v * 0.73, alpha: a)
        let stops = [
          color(0x915bff, 0), color(0x9066ff, 0.17 * a), color(0x13ff9d, 0.52 * a), low,
          low.withAlphaComponent(0),
        ]
        let g = CGGradient(
          colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
          colors: stops.map(\.cgColor) as CFArray, locations: [0, 0.45, 0.755, 0.88, 1])!
        c.saveGState()
        c.clip(to: CGRect(x: i, y: 0, width: 1, height: Int(h)))
        c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: h), options: [])
        c.restoreGState()
      }
    }
    func surface(_ offset: CGFloat) -> SCNGeometry {
      var vertices = [V]()
      var uv = [CGPoint]()
      var indices = [Int32]()
      for i in 0...192 {
        let u = CGFloat(i) / 192
        let a = tau * u + phase + offset
        let x = 32 * (u - 0.5)
        let y = sin(a * 1.7) * 1.24 + cos(4 * a) * 0.54 + CGFloat(index) * 0.78
        let z = -8.6 + sin(3 * a) * 1.6
        vertices += [V(x, y, z), V(x * 1.06, y + 5.8 + cos(a), z - 0.9)]
        uv += [CGPoint(x: u, y: 1), CGPoint(x: u, y: 0)]
        if i > 0 {
          let j = Int32(2 * i)
          indices += [j - 2, j, j - 1, j - 1, j, j + 1]
        }
      }
      return SCNGeometry(
        sources: [
          SCNGeometrySource(vertices: vertices), SCNGeometrySource(textureCoordinates: uv),
        ], elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    }
    let wave = pivot.part(surface(0), luminous(map, power: 1.55), 0, -0.75, 0)
    wave.castsShadow = false
    let morph = SCNMorpher()
    morph.targets = [surface(0.8)]
    wave.morpher = morph
    motions.append { t in
      morph.setWeight(0.5 + 0.5 * sin(t * 0.19 + phase), forTargetAt: 0)
      wave.position.x = sin(t * 0.14 + phase) * 1.42
    }
  }

  func aurora() {
    night(0.302, target: 0.43, elevation: 6.7, fog: 0x5267bd)
    lamp(.ambient, 0x9793fd, 142, V())
    lamp(.directional, 0x7bffe9, 650, V(-7, 8, -4), shadow: true)
    lamp(.directional, 0x9a86ff, 470, V(7, 5, 4))
    lamp(.directional, 0x91c9ff, 225, V(-2, 4, 7))
    for i in 0..<3 { ribbon(i) }
    let snow = material(0xd7ebff, 0, 0.73, 0.055)
    let basalt = material(0x192641, 0.31, 0.47)
    let bed = fixed.group()
    bed.scale.z = 0.82
    bed.column(basalt, -0.79, 3.74, 1.4, 4.9, 27)
    bed.column(material(0x30619f, 0.68, 0.16), -0.08, 4.89, 0.16)
    for i in 0..<51 {
      let a = CGFloat(i) * tau / 51
      let ledge = bed.radial(a, 4.79 + dice.signed() * 0.16)
      let h = 1.25 + dice.unit() * 1.22
      let y = 0.05 + dice.unit() * 0.16 + max(0, -cos(a)) * 0.58
      ledge.column(
        dice.pick([basalt, material(0x31496c), material(0x1f3f60)]), y - h / 2, 0.31, h, 0.65, 6)
      ledge.sphere(snow, 0, y, 0, 0.67, 6).scale.y = 0.32
      for j in 0..<3 {
        let ice = ledge.group(0.18 * CGFloat(j - 1), y - 0.18, 0.49)
        ice.column(
          material(0x59cdff, 0.41, 0.15, 0.21), 0, 0.007, dice.unit() * 0.54 + 0.35, 0.083, 5)
      }
    }
    for (x, z, h, r) in [
      (-3.85, -1.1, 2.08, 1.01), (-2.74, -2.26, 3.42, 1.68), (-1.38, -2.38, 4.36, 1.81),
      (0.13, -2.63, 2.52, 1.17), (2.83, -2.26, 2.1, 1.11),
    ] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
      let peak = fixed.group(x, 0, z)
      alpineRidge(peak, h, r)
    }
    for _ in 0..<45 {
      let a = dice.unit() * tau
      let floe = bed.radial(a, 3.43 + dice.unit() * 0.95)
      floe.column(snow, 0.028, 0.08 + dice.unit() * 0.24, 0.079, nil, 6)
    }
    let glow = image(1024, 1024) { c, w, h in
      var d = Dice()
      for (x, tint) in [(290, 0x19ffba), (476, 0x31ebff), (706, 0xa759ff), (658, 0xff7833)] {
        c.haze(CGFloat(x), h * 0.53, 140, 389, tint, 0.51)
        for _ in 0..<322 {
          let u = d.signed()
          let v = d.signed()
          c.oval(
            CGFloat(x) + u * 105, h * 0.54 + v * 303, d.unit() * 27, 1.1, tint,
            d.unit() * (1 - abs(v)) * 0.47)
        }
      }
      for _ in 0..<50 {
        c.haze(
          w / 2 + d.signed() * 272, h / 2 + d.signed() * 320, 109, 4, 0xddffff, 0.19 * d.unit())
      }
    }
    let reflection = model.part(SCNPlane(width: 8.8, height: 7.5), luminous(glow), 0, 0.013, 0)
    reflection.eulerAngles.x = -tau / 4
    motions.append { t in reflection.opacity = 0.79 + 0.19 * cos(t * 0.18) }
    let wood = material(0x693738)
    let amber = lit(0xff8621, 1.53)
    let house = fixed.group(1.55, 0, -0.68)
    house.eulerAngles.y = -0.19
    house.sphere(snow, 0, -0.09, 0, 1.69, 8).scale = V(1.09, 0.33, 0.92)
    for i in 0..<20 {
      let y = 0.43 + CGFloat(i) * 0.126
      let width = min(2.02, (3 - y) * 1.3)
      house.box(i % 2 == 0 ? wood : material(0x84402c), 0, y, 0, width, 0.128, 1.81, 0.018)
    }
    for s in [-1, 1] as [CGFloat] {
      let roof = house.group(s * 0.64, 2.08, 0)
      roof.eulerAngles.z = s * 0.579
      roof.box(basalt, 0, 0, 0, 0.18, 2.36, 2.32, 0.026)
      roof.box(snow, s * 0.12, 0, 0, 0.16, 2.38, 2.37, 0.068)
      for i in 0..<13 {
        roof.sphere(snow, s * 0.11, -1.14, CGFloat(i - 6) * 0.178, 0.122 + dice.unit() * 0.049)
      }
      house.box(amber, s * 1.016, 1, 0, 0.036, 0.61, 1.1)
      for j in -2...2 { house.box(wood, s * 1.047, 1, CGFloat(j) * 0.26, 0.056, 0.64, 0.04) }
    }
    house.box(snow, 0, 3.085, 0, 0.28, 0.15, 2.38, 0.071)
    house.box(amber, 0, 1.25, 0.92, 1.37, 1.4, 0.049)
    for i in -2...2 { house.box(wood, CGFloat(i) * 0.318, 1.24, 0.957, 0.056, 1.42, 0.042) }
    for y in [1.31, 1.83] as [CGFloat] { house.box(wood, 0, y, 0.96, 1.39, 0.069, 0.049) }
    house.sphere(amber, 0, 2.27, 0.93, 0.158, 32).scale.z = 0.28
    house.box(basalt, 0.56, 2.61, -0.34, 0.27, 1.13, 0.29)
    house.box(snow, 0.56, 3.17, -0.34, 0.36, 0.1, 0.37, 0.034)
    for i in 0..<17 {
      let z = 1.02 + CGFloat(i) * 0.142
      house.box(wood, 0, 0.41, z, 0.82, 0.105, 0.132)
      if i % 5 == 0 {
        for x in [-0.43, 0.43] as [CGFloat] {
          house.box(wood, x, 0.24, z, 0.09, 0.83, 0.09)
          house.sphere(amber, x, 0.68, z, 0.074)
        }
      }
    }
    point(V(1.12, 1.43, 0.86), 0xff7625, 12, 3.4)
    halo(model, V(1.21, 1.32, 0.43), 3.8, 0xff6b0e, 0.65)
    for (x, z, h) in [
      (-4.27, 0.12, 1.86), (-3.46, 0.5, 1.35), (-2.93, -0.18, 2.08), (-2.33, 0.03, 0.96),
      (3.24, 0.17, 1.8), (3.86, -0.67, 2.24), (4.15, 0.63, 1.03), (2.78, 1.05, 1.17),
      (-3.39, 2.23, 0.85),
    ] as [(CGFloat, CGFloat, CGFloat)] {
      let pine = fixed.group(x, 0, z)
      pine.sphere(snow, 0, -0.047, 0, 0.64, 6).scale.y = 0.49
      pine.column(wood, 0.35, 0.067, 0.71)
      for j in 0..<4 {
        let r = h * (0.235 - CGFloat(j) * 0.035)
        let y = 0.29 + h * (0.23 + 0.177 * CGFloat(j))
        pine.column(material(0x054442), y, r, h * 0.46, 0, 9)
        pine.column(snow, y + 0.094 * h, r * 0.94, h * 0.37, 0, 9)
        for k in 0..<10 {
          let limb = pine.radial(CGFloat(k) * tau / 10, 0, y - 0.16 * h + dice.unit() * 0.064 * h)
          limb.beam(material(0x10635b), V(0, 0.19 * h, 0), V(0, 0, r * 1.06), r * 0.145)
          let tuft = limb.sphere(snow, 0, 0.082 * h, r * 0.73, r * 0.33, 6)
          tuft.scale = V(0.68, 0.56, 1.66)
          tuft.eulerAngles.x = 0.53
        }
      }
    }
    weather(snow: true)
  }

  // Adjacent peaks have individual snow lines. Shared vertices keep the rock face watertight.
  private func alpineRidge(_ peak: SCNNode, _ h: CGFloat, _ r: CGFloat) {
    var rock = [V]()
    var ice = [V]()
    let n = 19
    var prior = [V](repeating: V(r * dice.signed() * 0.3, h, 0), count: n)
    for tier in 1...6 {
      let ring = (0..<n).map { j -> V in
        let a = CGFloat(j) * tau / CGFloat(n)
        let u = CGFloat(tier) / 6
        let radius = u * r * (j % 2 == 0 ? 1.09 : 0.79) * (1 + dice.signed() * 0.13)
        let y = h * (1 - u + (tier == 6 ? -0.03 : 0.098 * dice.signed()))
        return V(radius * sin(a), y, radius * cos(a))
      }
      for j in 0..<n {
        let k = (j + 1) % n
        var face = [prior[j], ring[j], ring[k]]
        if tier > 1 { face += [prior[j], ring[k], prior[k]] }
        if tier < 3 || (tier <= 4 && dice.unit() > 0.47) { ice += face } else { rock += face }
      }
      prior = ring
    }
    for (points, m) in [
      (ice, material(0xbdeeff, 0.05, 0.65, 0.09)), (rock, material(0x384d7b, 0.18)),
    ] {
      var normals = [V]()
      for k in stride(from: 0, to: points.count, by: 3) {
        let a = SIMD3<Float>(points[k])
        let b = SIMD3<Float>(points[k + 1])
        let c = SIMD3<Float>(points[k + 2])
        let v = simd_cross(b - a, c - a)
        let normal = simd_length(v) > 0 ? simd_normalize(v) : SIMD3<Float>(0, 1, 0)
        normals += Array(repeating: V(normal), count: 3)
      }
      let mesh = SCNGeometry(
        sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals)],
        elements: [
          SCNGeometryElement(indices: points.indices.map(Int32.init), primitiveType: .triangles)
        ])
      peak.part(mesh, m)
    }
  }
}
