import SceneKit

extension Studio {
  func kyoto() {
    night(0.284, target: 0.24, elevation: 6.5, fog: 0x3d8793)
    lamp(.ambient, 0x8ccfff, 165, V())
    lamp(.directional, 0x8adaff, 820, V(6, 10, -6), shadow: true)
    lamp(.directional, 0xffb489, 410, V(-6, 4, 8))
    point(V(-1.35, 1.26, -0.25), 0xff8722, 18, 3.9)
    point(V(3.4, 1.1, 0.76), 0xff8434, 13, 2.6)
    let slate = material(0x273945, 0.2)
    let moss = [0x258068, 0x59953e, 0x81a541, 0x306449].map { material($0) }
    let ground = fixed.group()
    ground.scale.z = 0.83
    ground.column(slate, -0.79, 3.5, 1.48, 4.96, 30)
    ground.column(material(0x064954, 0.56, 0.31, 0.19), -0.045, 4.92, 0.09)
    for i in 0..<55 {
      let a = CGFloat(i) * tau / 55
      let back = cos(a) < 0
      let clump = ground.radial(a, 4.76 + dice.signed() * 0.18)
      let top: CGFloat = back ? 0.31 + dice.unit() * 0.75 : 0.03 + dice.unit() * 0.22
      let depth = 1.22 + dice.unit() * 0.89
      let rock = clump.sphere(
        material(dice.pick([0x1e3646, 0x274956, 0x517076, 0x365363])), 0, top - depth / 2, 0, 0.57,
        5)
      rock.scale = V(0.94, depth, 1.02)
      rock.eulerAngles.y = a
      let cap = clump.sphere(dice.pick(moss), 0, top - 0.05, 0, 0.57, 6)
      cap.scale = V(1, 0.29, 1)
      for _ in 0..<4 {
        clump.sphere(
          dice.pick(moss), dice.signed() * 0.38, top + 0.028, dice.signed() * 0.38,
          0.09 + dice.unit() * 0.085, 5)
      }
    }
    // Broken amber reflections beneath the veranda and stone lights.
    let glints = image(1024, 1024) { c, w, h in
      var d = Dice()
      for (x, z) in [(340, 415), (896, 560), (169, 624), (481, 451)] {
        c.haze(CGFloat(x), CGFloat(z), 81, 194, 0xff9927, 0.37)
        for _ in 0..<145 {
          let y = d.unit()
          c.oval(
            CGFloat(x) + d.signed() * 50, CGFloat(z) + y * 226, d.unit() * 22, 1.2, 0xffaf45,
            (1 - y) * d.unit() * 0.76)
        }
      }
      for _ in 0..<340 {
        c.oval(
          w / 2 + 350 * d.signed(), h / 2 + 300 * d.signed(), 15 * d.unit(), 0.68, 0x8bf8ff,
          0.34 * d.unit())
      }
    }
    fixed.part(SCNPlane(width: 10, height: 9), luminous(glints), 0, 0.009, 0).eulerAngles.x =
      -tau / 4
    let wood = material(0x662d1d)
    let gold = material(0xe5a03c, 0.6)
    let tile = material(0x1b2938, 0.32)
    let tea = fixed.group(-1.55, 0, -1.77)
    tea.eulerAngles.y = 0.16
    for x in [-1.64, -0.83, 0, 0.83, 1.64] as [CGFloat] {
      for z in [-1.08, 1.08] as [CGFloat] { tea.box(wood, x, 0, z, 0.14, 1.12, 0.14) }
    }
    for i in -15...15 {
      tea.box(
        material(i % 3 == 0 ? 0x91472a : 0xab6039), CGFloat(i) * 0.12, 0.52, 0, 0.115, 0.14, 2.54)
    }
    tea.box(lit(0xff9628, 1.27), 0, 1.34, 0, 3.04, 1.5, 1.53)
    for j in 0..<4 {
      let side = tea.group()
      side.eulerAngles.y = CGFloat(j) * tau / 4
      let wide = j % 2 == 0
      let face = side.group(0, 1.33, wide ? 0.78 : 1.53)
      let count = wide ? 12 : 6
      for n in -count...count {
        let w: CGFloat = n % 6 == 0 ? 0.07 : 0.014
        face.box(wood, CGFloat(n) * 0.126, 0, 0, w, 1.57, 0.044)
      }
      for n in -4...4 {
        face.box(wood, 0, CGFloat(n) * 0.18, 0, wide ? 3.1 : 1.58, n == -4 ? 0.16 : 0.021, 0.04)
      }
    }
    for x in [-1.68, 1.68] as [CGFloat] { tea.box(wood, x, 1.33, 1.08, 0.105, 1.6, 0.105) }
    tea.box(wood, 0, 2.12, 0, 3.84, 0.2, 2.47)
    for i in 0..<16 {
      let f = CGFloat(i) / 16
      tea.box(tile, 0, 2.23 + f * f * 0.74, 0, 4.36 - 1.58 * f, 0.102, 2.94 * (1 - f), 0.032)
    }
    for s in [-1, 1] as [CGFloat] {
      tea.box(tile, 0, 2.59, s * 0.74, 2.75, 0.089, 1.7).eulerAngles.x = s * 0.48
      for n in -13...13 {
        let x = CGFloat(n) * 0.102
        tea.beam(material(0x465164, 0.34), V(x, 3, 0), V(x, 2.23, s * 1.49), 0.042)
      }
      for u in [-1, 1] as [CGFloat] {
        tea.beam(tile, V(u * 1.31, 3, 0), V(u * 2.22, 2.3, s * 1.5), 0.087)
      }
    }
    tea.box(tile, 0, 3.05, 0, 3.02, 0.15, 0.18, 0.052)
    // The planks and handrails share the same parabolic span.
    let bridge = fixed.group(1.92, 0, 0.34)
    bridge.eulerAngles.y = 0.49
    let red = material(0xcc2714, 0.18, 0.29, 0.15)
    for j in -15...15 {
      let x = CGFloat(j) * 0.13
      let y = 0.89 - 0.148 * x * x
      bridge.box(material(0x862317), x, y, 0, 0.128, 0.14, 0.98).eulerAngles.z = atan(-0.296 * x)
      for s in [-0.47, 0.47] as [CGFloat] {
        if j % 3 == 0 {
          bridge.box(red, x, y + 0.21, s, 0.083, 0.72, 0.083)
          bridge.sphere(gold, x, y + 0.59, s, 0.06)
        }
        for dy in [-0.07, 0.3, 0.49] as [CGFloat] {
          bridge.box(red, x, y + dy, s, 0.152, dy < 0 ? 0.22 : 0.065, 0.101, 0.012).eulerAngles.z =
            atan(-0.296 * x)
        }
      }
    }
    for x in [-1.84, 1.84] as [CGFloat] { bridge.box(wood, x, 0, 0, 0.22, 0.76, 0.9) }
    for i in 0...5 {
      let z = 1.24 - CGFloat(i) * 0.35
      fixed.sphere(material(0x536366), 0.17 + 0.24 * (z - 1.24), 0.025, z, 0.52, 6).scale = V(
        1, 0.55, 0.75)
    }
    for (x, z) in [(-3.54, 1.22), (3.61, 1.03)] as [(CGFloat, CGFloat)] {
      let l = fixed.group(x, 0, z)
      l.sphere(slate, 0, -0.1, 0, 0.64, 6).scale.y = 0.62
      l.column(slate, 0.51, 0.17, 0.54, 0.1, 6)
      l.column(slate, 0.8, 0.18, 0.15, 0.33, 6)
      l.box(lit(0xff8c26, 3), 0, 1.05, 0, 0.34, 0.37, 0.34)
      for j in 0..<4 {
        l.radial(tau * (CGFloat(j) + 0.5) / 4, 0.243, 1.05).column(wood, 0, 0.03, 0.39)
      }
      l.column(slate, 1.36, 0.47, 0.27, 0.09, 6)
      l.sphere(slate, 0, 1.56, 0, 0.108)
      halo(model, V(x, 1.05, z), 1.8, 0xff7520, 0.85)
    }
    for (x, z, size, maple) in [
      (-4.17, -0.65, 2.84, true), (2.78, -2.21, 3.32, true), (4.32, -0.62, 1.58, false),
      (-2.65, 2.55, 1.14, false), (0.46, -2.94, 2.64, false),
    ] as [(CGFloat, CGFloat, CGFloat, Bool)] {
      let t = fixed.group(x, 0, z)
      t.column(wood, size * 0.36, 0.12, size * 0.79, 0.041, 7)
      for j in 0..<10 {
        let a = CGFloat(j) * 2.4
        let h = (0.48 + CGFloat(j) * 0.055) * size
        let r = size * (0.35 - 0.026 * CGFloat(j))
        let p = V(r * sin(a), h, r * cos(a))
        t.beam(wood, V(0, h * 0.54, 0), p, 0.046)
        for _ in 0..<23 {
          let tint = dice.pick(
            maple
              ? [0xd71918, 0xff5820, 0xad1010, 0xff7825, 0xb71035] : [0x116450, 0x359d69, 0x158462])
          let tuft = t.sphere(
            material(tint, 0, 0.81, maple ? 0.19 : 0.06), p.x + dice.signed() * 0.16 * size,
            h + dice.signed() * 0.073 * size, p.z + dice.signed() * 0.16 * size,
            size * (0.038 + dice.unit() * 0.085), 5)
          tuft.scale.y = 0.66
          let r = CGFloat(tuft.boundingSphere.radius)
          for _ in 0..<5 {
            let a = dice.unit() * tau
            let b = dice.signed()
            let u = sqrt(1 - b * b) * r
            let leaf = tuft.sphere(
              material(tint, 0, 0.8, 0.23), u * sin(a), b * r, u * cos(a), 0.062, 5)
            leaf.scale.y = 0.63
          }
        }
      }
    }
    for i in 0..<4 {
      let koi = model.group()
      let pearl = lit(i % 2 == 0 ? 0xfff4da : 0xffab26, 0.62)
      koi.sphere(pearl, 0, 0, 0, 0.091).scale.x = 2.45
      for x in [-0.106, 0.095] as [CGFloat] { koi.sphere(lit(0xff3310, 0.85), x, 0.042, 0, 0.068) }
      let tail = koi.group(-0.18, 0, 0)
      for s in [-1, 1] as [CGFloat] {
        tail.sphere(pearl, -0.076, 0, s * 0.047, 0.04).scale = V(2.08, 0.42, 1)
        koi.sphere(pearl, 0.045, 0, s * 0.086, 0.049).scale.y = 0.32
      }
      let phase = 0.42 + CGFloat(i) * tau / 4
      motions.append { t in
        let a = t * 0.212 + phase
        koi.position = V(sin(a) * 2.45, -0.012, 2.05 + 0.67 * sin(2 * a) + 0.4 * cos(a))
        koi.eulerAngles.y = -atan2(1.34 * cos(2 * a) - 0.4 * sin(a), 2.45 * cos(a))
        tail.eulerAngles.y = sin(6 * t + phase) * 0.48
      }
    }
    for _ in 0..<30 {
      let wave = model.group(dice.signed() * 3.15, 0.024, 1.23 + dice.signed() * 1.23)
      wave.ring(lit(0x74ffff, 1), 0, 0.29, 0.009)
      wave.ring(lit(0x74ffff, 1), 0, 0.185, 0.006)
      let phase = dice.unit()
      motions.append { t in
        let u = (phase + t * 0.56).truncatingRemainder(dividingBy: 1)
        wave.opacity = (1 - u) * 0.65
        wave.scale = V(u, 1, u)
      }
    }
    weather()
  }
}
