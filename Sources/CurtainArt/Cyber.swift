import SceneKit

extension Studio {
  func cyber() {
    night(0.346, target: 1.86, elevation: 6.55, fog: 0x493281)
    camera.camera?.bloomIntensity = 0.87
    camera.camera?.bloomThreshold = 0.62
    scene.lightingEnvironment.intensity = 0.23
    lamp(.ambient, 0x8586fa, 89, V())
    lamp(.directional, 0x4cbeff, 460, V(-6, 7, 2), shadow: true)
    lamp(.directional, 0xf645dd, 730, V(5, 4, -5))
    let cyan = 0x22e6ff
    let pink = 0xff3ca6
    let amber = 0xffaa33
    let colors = [cyan, pink, amber]
    let steel = material(0x253557, 0.68, 0.32)
    let black = material(0x0a1023, 0.63, 0.4)
    let roof = material(0x526790, 0.56)
    fixed.column(black, -0.79, 3.35, 1.37, 4.31, 24)
    fixed.column(material(0x14172d, 0.69, 0.14), -0.072, 4.24, 0.14, nil, 96)
    for j in 0..<64 {
      let a = CGFloat(j) * tau / 64
      let hull = fixed.radial(a, 3.9)
      let h = 0.54 + dice.unit() * 1.34
      hull.box(j % 3 == 0 ? black : steel, 0, -h / 2 - 0.02, 0, 0.364, h, 0.56, 0.032)
      hull.box(black, 0, -0.19, 0.31, 0.362, 0.28, 0.13)
      hull.box(lit(j % 4 == 0 ? pink : cyan, 1.46), 0, -0.16, 0.38, 0.319, 0.025, 0.018)
      for k in 0..<4 {
        hull.box(roof, 0, -0.39 - CGFloat(k) * 0.054, 0.288, 0.31, 0.018, 0.022)
      }
      if j % 4 == 1 {
        hull.column(black, -h, 0.137, 0.47)
        hull.ring(lit(0x338bff, 2.1), -h - 0.132, 0.141, 0.021)
      }
    }
    // A wet, broken reflection of the signs across the open streets.
    let asphalt = image(1024, 1024) { c, w, h in
      var d = Dice()
      for _ in 0..<72 {
        let a = d.unit() * tau
        let r = d.unit() * 380
        let x = w / 2 + sin(a) * r
        let y = h / 2 + cos(a) * r
        let tint = d.pick(colors)
        c.haze(x, y, 33, 104, tint, 0.31)
        for _ in 0..<55 {
          c.oval(
            x + d.signed() * 18, y + d.signed() * 71, d.unit() * 10, 0.91, tint, 0.39 * d.unit())
        }
      }
    }
    fixed.part(SCNPlane(width: 8.4, height: 8.4), luminous(asphalt), 0, 0.006, 0).eulerAngles.x =
      -tau / 4
    let heights: [[CGFloat]] = [
      [0, 2.85, 1.35, 2.34, 0], [3.8, 1.52, 4.84, 2.47, 3.34], [2.35, 3.72, 6.13, 3.23, 1.88],
      [3.65, 1.83, 1.3, 4.32, 2.47], [0, 1.25, 2.24, 1.26, 0],
    ]
    for i in -2...2 {
      for k in -2...2 where abs(i) + abs(k) < 4 {
        let x = CGFloat(i) * 1.32
        let z = CGFloat(k) * 1.32
        let dist = hypot(x, z)
        let h = heights[k + 2][i + 2]
        let tint = colors[(i + 2 + (k + 2) * 2) % 3]
        let glow = lit(tint, 1.47)
        let frame = fixed.group(x, 0, z)
        if dist == 0 {
          frame.column(black, h + 0.174, 0.48, 0.31, 0.37, 8)
          frame.ring(lit(cyan, 2.1), h + 0.298, 0.377, 0.021)
          frame.column(roof, h + 0.525, 0.14, 0.48, 0.047, 8)
          frame.ring(glow, h + 0.47, 0.246, 0.018)
        }
        for y in [h * 0.23, h * 0.71] where h > 3 {
          frame.box(steel, 0, y, 0, 1.16, 0.095, 1.16, 0.021)
          frame.box(glow, 0, y + 0.027, 0, 1.166, 0.011, 1.166)
        }
        frame.box(steel, 0, h / 2, 0, 1, h, 1, 0.035)
        frame.box(black, 0, h + 0.033, 0, 1.035, 0.089, 1.035, 0.015)
        frame.box(glow, 0, h - 0.055, 0, 1.012, 0.029, 1.012)
        for j in 0..<4 {
          let wall = frame.radial(CGFloat(j) * tau / 4, 0.506)
          wall.box(black, 0, h * 0.48, 0, 0.92, h * 0.94, 0.031)
          for s in [-1, 1] as [CGFloat] {
            wall.box(roof, s * 0.439, h * 0.5, 0.025, 0.034, h, 0.058)
          }
          if (j + i) % 2 == 0 {
            wall.box(glow, 0.422, h * 0.67, 0.059, 0.016, h * 0.56, 0.018)
          }
          for row in 0..<Int((h - 0.19) / 0.155) {
            let y = CGFloat(row) * 0.155 + 0.105
            if row % 7 == 0 {
              wall.box(steel, 0, y, 0.022, 0.94, 0.086, 0.059)
              continue
            }
            for col in -3...3 where dice.unit() < 0.58 {
              let light = dice.pick([tint, 0xffcc82, 0x548cff, 0x8fcaff])
              wall.box(
                lit(light, dice.pick([0.36, 0.81, 1.26])), CGFloat(col) * 0.115, y, 0.023, 0.084,
                0.064, 0.01)
            }
          }
          if dist > 1
            && ((j == 0 && k > 0) || (j == 2 && k < 0) || (j == 1 && i > 0) || (j == 3 && i < 0))
          {
            let sign = wall.group(-0.22, h * 0.59, 0.155)
            let scale = min(1, h / 2.5)
            sign.scale = V(scale, scale, scale)
            sign.box(black, 0, 0, 0, 0.47, 1.64, 0.073, 0.022)
            for y in [-0.69, 0.69] as [CGFloat] {
              sign.box(steel, 0, y, -0.082, 0.094, 0.078, 0.17)
            }
            let ink = lit(tint, 2.3)
            for s in [-1, 1] as [CGFloat] {
              sign.box(ink, s * 0.219, 0, 0.046, 0.016, 1.57, 0.024)
              sign.box(ink, 0, s * 0.78, 0.047, 0.45, 0.016, 0.024)
            }
            // Geometric neon pictograms: a sun, a double chevron and a mast.
            for n in 0..<3 {
              let glyph = sign.group(0, CGFloat(n - 1) * 0.48, 0.052)
              switch (n + j + abs(i)) % 3 {
              case 0:
                glyph.ring(ink, 0, 0.122, 0.019).eulerAngles.x = tau / 4
                glyph.box(ink, 0, 0, 0, 0.33, 0.016, 0.02)
              case 1:
                for dy in [-0.058, 0.058] as [CGFloat] {
                  for dx in [-0.131, 0.131] as [CGFloat] {
                    glyph.beam(ink, V(dx, dy + 0.061, 0), V(0, dy - 0.055, 0), 0.022)
                  }
                }
              default:
                for a in 0..<4 {
                  glyph.box(ink, 0, 0, 0, 0.184, 0.017, 0.018).position.y =
                    CGFloat(a) * 0.072 - 0.108
                }
                glyph.box(ink, 0, 0, 0, 0.021, 0.34, 0.02)
              }
            }
          }
        }
        if dist > 0 && h < 3 {
          frame.box(roof, -0.15, h + 0.147, 0, 0.67, 0.153, 0.81)
          for k in -3...3 {
            frame.box(black, -0.15, h + 0.233, CGFloat(k) * 0.089, 0.61, 0.024, 0.056)
          }
        }
        for n in 0..<2 where h > 3 && dist > 0 {
          let vent = frame.group(CGFloat(n) * 0.4 - 0.21, h + 0.08, -0.16)
          vent.column(roof, 0.126, 0.163, 0.25, 0.124, 12)
          vent.ring(steel, 0.248, 0.134, 0.035)
          vent.column(black, 0.249, 0.11, 0.008)
        }
        if h > 2.5 && dist > 0 {
          let pole = frame.group(0.24, h, 0.29)
          pole.column(steel, 0.34, 0.079, 0.68, 0.011)
          pole.column(glow, 0.42, 0.021, 0.19)
          let beacon = model.sphere(lit(0xff102c, 3.6), x + 0.24, h + 0.71, z + 0.29, 0.044)
          motions.append { t in beacon.opacity = 0.28 + 0.72 * pow(abs(sin(t * 1.21 + h)), 4) }
        }
      }
    }
    for i in 0..<4 {
      let tint = colors[i % 3]
      let a = CGFloat(i) * tau / 4 + 0.23
      point(V(3.53 * sin(a), 0.78, 3.53 * cos(a)), tint, 26, 2.7)
    }
    for j in 0..<2 {
      let r: CGFloat = j == 0 ? 4.66 : 4.22
      let y: CGFloat = j == 0 ? 0.48 : 1.65
      let level = fixed.group(0, y, 0)
      let lane = level.group()
      lane.scale.y = 0.32
      lane.ring(steel, 0, r, 0.227)
      for side in [-1, 1] as [CGFloat] {
        level.ring(lit(j == 0 ? cyan : pink, 1.16), 0, r + side * 0.219, 0.017)
      }
      for i in 0..<96 {
        let brace = level.radial(CGFloat(i) * tau / 96, r)
        brace.box(material(0xe4ffff, 0.3, 0.38, 0.47), 0, 0.076, 0, 0.13, 0.008, 0.017)
        if i % 6 == 0 {
          brace.beam(steel, V(0, -0.046, 0), V(0, -y - 0.16, 4 - r), 0.079)
          brace.box(black, 0, -0.069, 0, 0.155, 0.096, 0.51)
        }
      }
    }
    for j in 0..<3 {
      let traffic = model.group(0, [0.68, 1.85, 3.12][j], 0)
      let r: CGFloat = [4.66, 4.22, 4.22][j]
      if j == 2 { traffic.eulerAngles.z = 0.16 }
      // Batch at the origin. SceneKit bakes ancestor transforms into flattened geometry.
      let convoy = model.group()
      let sign: CGFloat = j == 1 ? -1 : 1
      for n in 0..<9 {
        let car = convoy.radial((CGFloat(n) + dice.signed() * 0.29) * tau / 9, r)
        if sign < 0 { car.eulerAngles.y += tau / 2 }
        car.box(roof, 0, 0, 0, 0.397, 0.1, 0.174, 0.034)
        car.box(black, -0.014, 0.042, 0, 0.194, 0.082, 0.136, 0.034)
        for z in [-0.049, 0.049] as [CGFloat] {
          car.sphere(lit(0x9decff, 3.3), 0.19, 0, z, 0.032)
          car.box(lit(0xff1439, 2.45), -0.242, 0, z, 0.17, 0.026, 0.024)
        }
      }
      SCNTransaction.flush()
      let batch = convoy.flattenedClone()
      convoy.removeFromParentNode()
      traffic.addChildNode(batch)
      motions.append { t in batch.eulerAngles.y = sign * t * tau / (17 + 4 * CGFloat(j)) }
    }
    weather()
  }
}
