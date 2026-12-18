import SceneKit

extension Studio {
  func train(radius: CGFloat, y: CGFloat, coastal: Bool) {
    let steel = material(coastal ? 0x433946 : 0x344669, 0.68)
    let rim = material(coastal ? 0xaa8576 : 0xc9e7fa, 0.58)
    let track = fixed.group(0, y, 0)
    let count = coastal ? 80 : 120
    for rail in [-0.11, 0.11] as [CGFloat] {
      track.ring(rim, 0, radius + rail, 0.024)
    }
    track.ring(steel, -0.078, radius, 0.082)
    if !coastal { track.ring(lit(0xffc75c, 1.5), -0.062, radius + 0.082, 0.017) }
    for i in 0..<count {
      let theta = CGFloat(i) * tau / CGFloat(count)
      let b = track.radial(theta, radius, -0.043)
      b.box(steel, 0, 0, 0, 0.065, 0.048, 0.33)
      if i % (coastal ? 5 : 8) == 0 {
        if coastal {
          b.box(material(0x756370), 0, -0.36, 0, 0.15, 0.69, 0.2)
          b.box(steel, 0, -0.11, 0, 0.23, 0.15, 0.38)
        } else {
          b.beam(rim, V(0, -0.06, 0), V(0, -0.57, -1.14), 0.05)
          b.beam(steel, V(0, -0.05, 0), V(0, -0.07, -1.03), 0.034)
          b.sphere(lit(0xadfaff), 0, 0, 0.16, 0.035)
        }
      }
    }
    let route = model.group(0, y, 0)
    let cars = coastal ? 2 : 4
    let length: CGFloat = coastal ? 1.04 : 0.88
    let body = material(coastal ? 0xad2a24 : 0xe9f7ff, 0.32)
    for i in 0..<cars {
      let wagon = route.radial(-CGFloat(i) * (length + 0.036) / radius, radius)
      wagon.box(steel, 0, 0.09, 0, length * 0.86, 0.09, 0.22, 0.03)
      wagon.box(body, 0, 0.21, 0, length, coastal ? 0.33 : 0.245, 0.32, coastal ? 0.048 : 0.105)
      wagon.box(
        coastal ? material(0xffedd0) : steel, 0, 0.252, 0, length * 0.96, 0.143, 0.326, 0.047)
      for j in 0..<6 {
        wagon.box(
          lit(coastal ? 0xffb457 : 0x68d4ff, coastal ? 2.4 : 1.3),
          (CGFloat(j) - 2.5) * length * 0.137, 0.255, 0,
          length * 0.11, 0.097, 0.333, 0.011)
      }
      if coastal {
        wagon.box(material(0xffca73), 0, 0.134, 0, length * 0.994, 0.019, 0.323)
        wagon.box(steel, 0, 0.39, 0, length * 0.93, 0.042, 0.33, 0.019)
        for j in [-0.26, 0.26] as [CGFloat] { wagon.box(rim, j, 0.436, 0, 0.2, 0.05, 0.17, 0.014) }
      }
      if i == 0 || i == cars - 1 {
        let sign: CGFloat = i == 0 ? 1 : -1
        for z in [-0.087, 0.087] as [CGFloat] {
          wagon.sphere(
            lit(i == 0 ? 0xffedb6 : 0xff3124, 4), sign * (length / 2 - 0.016), 0.18, z, 0.033)
        }
      }
    }
    motions.append { t in
      route.eulerAngles.y = (coastal ? -0.04 : 0.71) + t * tau / (coastal ? 36 : 27)
    }
  }

  func tree(
    _ parent: SCNNode, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ size: CGFloat, pink: Bool = false
  ) {
    let trunk = material(0x593238)
    let t = parent.group(x, y, z)
    t.scale = V(size, size, size)
    t.column(trunk, 0.28, 0.065, 0.56, 0.035, 7)
    var foliage = Dice(seed: UInt64(size * 10000))
    let colors =
      pink ? [0xf27794, 0xffb7ad, 0xf995ad, 0xd34d79] : [0x239179, 0x42ac76, 0x7fbc66, 0x136c67]
    for j in 0..<(pink ? 10 : 4) {
      let a = CGFloat(j) * 2.4
      let r: CGFloat = j == 0 ? 0 : pink ? 0.24 : 0.14
      let dx = r * sin(a)
      let dz = r * cos(a)
      let top: CGFloat = j == 0 ? 0.92 : 0.62 + dice.signed() * 0.14
      if j > 0 { t.beam(trunk, V(0, 0.28, 0), V(dx, top, dz), 0.023) }
      let crown = t.sphere(material(dice.pick(colors)), dx, top, dz, 0.26 + dice.unit() * 0.08, 6)
      crown.scale.y = pink ? 0.82 : 1.24
      for k in 0..<(pink ? 14 : 4) {
        let u = foliage.signed()
        let a = CGFloat(k) * 2.4
        let r = sqrt(1 - u * u) * 0.263
        let tint =
          pink
          ? foliage.pick([0xff96af, 0xffc3b4, 0xffdfc0, 0xe96691, 0xff8c9d]) : foliage.pick(colors)
        let leaf = t.sphere(
          material(tint, 0, 0.93, pink ? 0.16 : 0.04), dx + r * cos(a),
          top + u * (pink ? 0.226 : 0.33), dz + r * sin(a), 0.077 + foliage.unit() * 0.079, 5)
        leaf.scale.y = 0.85
      }
    }
  }

  func sparkles(count: Int, coastal: Bool) {
    let lights = model.group()
    for i in 0..<count {
      let a = dice.unit() * tau
      let r = 3.3 + dice.unit() * (coastal ? 1.8 : 4.1)
      let y = dice.unit() * 6 - (coastal ? 0 : 2.8)
      let p = lights.sphere(
        lit(coastal ? 0xffbd52 : dice.pick([0x9affff, 0xffdc91]), 3.3), r * sin(a), y, r * cos(a),
        0.007 + dice.unit() * 0.016, 6)
      p.castsShadow = false
      let phase = CGFloat(i)
      motions.append { t in
        let u = t * 0.32 + phase
        p.position.y = y + (coastal ? 0.52 : 0.24) * sin(u)
        p.opacity = coastal ? max(0, cos(u)) : 0.55 + 0.43 * sin(3 * u)
      }
    }
    motions.append { t in lights.eulerAngles.y = t * 0.014 }
  }
}
