import SceneKit

extension Studio {
  func solaris() {
    night(0.36, target: 0.2, elevation: 5.3, fog: 0x18234c)
    scene.fogEndDistance = 57
    scene.lightingEnvironment.intensity = 0.54
    lamp(.ambient, 0xffd9ab, 72, V())
    lamp(.directional, 0x83bdff, 1130, V(6, 3, -6))
    lamp(.directional, 0xffd486, 470, V(-4, 6, 6))
    let center: CGFloat = 0.92
    point(V(0, center, 0), 0xffae46, 52, 7)
    let brass = material(0xf2ac4a, 0.88, 0.27, 0.085)
    let edge = material(0xffd485, 0.78, 0.19, 0.44)
    let enamel = material(0x11172d, 0.78, 0.18)
    let ruby = lit(0xff8135, 1.96)
    let base = fixed.group(0, -4.57, 0)
    base.column(enamel, 0.26, 2.36, 0.49, 2.21, 112)
    base.column(brass, 0.63, 2.23, 0.26, 1.71, 112)
    base.column(enamel, 0.84, 1.71, 0.21, 1.47, 112)
    for (y, r) in [(0.07, 2.35), (0.19, 2.32), (0.49, 2.25), (0.78, 1.73), (0.96, 1.48)]
      as [(CGFloat, CGFloat)]
    {
      base.ring(brass, y, r, 0.048)
    }
    for j in 0..<144 {
      let tick = base.radial(CGFloat(j) * tau / 144, 2.291, 0.34)
      tick.box(j % 6 == 0 ? edge : brass, 0, 0, 0, 0.019, j % 6 == 0 ? 0.21 : 0.096, 0.061)
      if j % 12 == 0 {
        tick.sphere(ruby, 0, 0.277, -0.205, 0.05)
        tick.box(brass, 0, -0.34, -0.1, 0.26, 0.17, 0.31, 0.05)
      }
    }
    for j in 0..<48 {
      let gear = base.radial(CGFloat(j) * tau / 48, 1.28, 0.97)
      gear.box(brass, 0, 0, 0, 0.072, 0.084, 0.255)
      if j % 6 == 0 {
        let arch = base.radial(CGFloat(j) * tau / 48, 0, 0)
        arch.beam(brass, V(0, 1, 0.91), V(0, 1.76, 0.12), 0.026)
        arch.sphere(edge, 0, 1, 0.92, 0.072)
      }
    }
    base.ring(edge, 1.006, 1.18, 0.018)
    base.ring(brass, 1.018, 1.37, 0.029)
    base.column(brass, 1.09, 1.06, 0.35, 0.31)
    base.column(enamel, 2.95, 0.15, 3.42, 0.107)
    for j in 0..<9 {
      base.ring(brass, 1.33 + CGFloat(j) * 0.222, 0.195 - 0.009 * CGFloat(j), 0.045)
    }
    base.column(brass, 4.56, 0.34, 0.35, 0.14)
    let system = model.group(0, center, 0)
    let sun = system.sphere(lit(0xff8018, 1.63), 0, 0, 0, 0.72, 72)
    let flame = image(512, 256) { c, w, h in
      var d = Dice(seed: 883)
      c.ramp([0xff8519, 0xffb33c, 0xff5a02], [0, 0.46, 1], h)
      for _ in 0..<3000 {
        c.haze(
          d.unit() * w, d.unit() * h, d.unit() * 27 + 3, d.unit() * 16 + 2,
          d.pick([0xff4302, 0xffd466]), 0.47)
      }
    }
    let plasma = SCNMaterial()
    plasma.lightingModel = .constant
    plasma.diffuse.contents = flame
    plasma.emission.contents = flame
    plasma.emission.intensity = 0.92
    sun.geometry?.materials = [plasma]
    motions.append { t in sun.eulerAngles.y = t * 0.15 }
    sun.name = "Helios"
    halo(system, V(0, 0, 0), 5.6, 0xff6a12, 0.63)
    halo(system, V(0, 0, 0), 3.3, 0xff962a, 0.69)
    for j in 0..<17 {
      let arc = system.ring(
        material(0xffae32, 0.46, 0.19, 1.9, 0.33), 0, 0.75 + dice.unit() * 0.09, 0.007)
      arc.eulerAngles.x = dice.unit() * tau
      arc.eulerAngles.z = CGFloat(j)
    }
    for j in 0..<3 {
      let axis = system.group()
      let r = 3.76 + CGFloat(j) * 0.25
      let frame = axis.group()
      frame.eulerAngles.x = [0.76, -0.82, 1.305][j]
      let band = model.group()
      band.ring(brass, 0, r, 0.058)
      band.ring(edge, 0.077, r, 0.017)
      band.ring(edge, -0.077, r, 0.017)
      for k in 0..<180 {
        let tick = band.radial(CGFloat(k) * tau / 180, r)
        tick.box(
          k % 5 == 0 ? edge : brass, 0, 0, 0, k % 5 == 0 ? 0.047 : 0.018, 0.17,
          k % 5 == 0 ? 0.21 : 0.13)
        if k % 15 == 0 {
          tick.sphere(brass, 0, 0, 0, 0.116, 20)
          tick.sphere(k % 30 == 0 ? ruby : lit(0x5cffff, 1.86), 0, 0, 0.104, 0.055)
        }
      }
      SCNTransaction.flush()
      let scale = band.flattenedClone()
      frame.addChildNode(scale)
      band.removeFromParentNode()
      let sign: CGFloat = j == 1 ? -1 : 1
      motions.append { t in
        axis.eulerAngles.y = [0.35, -0.94, 1.32][j] + t * 0.044 * sign
        scale.eulerAngles.y = t * 0.077 * sign
      }
    }
    let colors = [
      [0x9a493d, 0xff7233, 0xc63319], [0x00419a, 0x1dc2da, 0xa0fff5],
      [0xb97a4c, 0xffd69e, 0xe39e69], [0x473699, 0x768fff, 0x88e7ff],
    ]
    for i in 0..<4 {
      let axis = system.group()
      axis.eulerAngles.z = [-0.55, 0.41, -0.44, 0.52][i]
      axis.eulerAngles.x = [0.36, -0.23, 0.17, 0.44][i]
      let r: CGFloat = [1.23, 1.86, 2.73, 3.53][i]
      axis.ring(edge, 0, r, 0.011)
      let wheel = axis.group()
      let body = wheel.group(0, 0, r)
      let skin = SCNMaterial()
      skin.lightingModel = .physicallyBased
      let map = image(768, 384) { c, w, h in
        var d = Dice(seed: UInt64(i + 6))
        c.ramp(colors[i], [0, 0.55, 1], h)
        for _ in 0..<1200 {
          let x = d.unit() * w
          let y = d.unit() * h
          let tint = d.pick(colors[i])
          if i == 2 || i == 3 {
            c.oval(w / 2, y, w, 1 + d.unit() * 7, tint, 0.35)
          } else {
            let u = y + sin(x * 0.024) * 19
            c.haze(x, u, 3 + d.unit() * 55, 3 + d.unit() * 16, tint, 0.72)
          }
        }
      }
      skin.diffuse.contents = map
      skin.emission.contents = map
      skin.emission.intensity = 0.38
      skin.roughness.contents = 0.47
      let globe = body.sphere(skin, 0, 0, 0, [0.183, 0.28, 0.34, 0.173][i], 48)
      globe.eulerAngles.z = 0.32
      if i == 2 {
        let disk = body.group()
        disk.eulerAngles.x = 0.22
        for k in 0..<18 where k != 11 && k != 12 {
          disk.ring(
            material(k % 4 == 0 ? 0xffdd91 : 0xfbb072, 0.3, 0.32, 0.51, 0.6), 0,
            0.418 + CGFloat(k) * 0.011, 0.007)
        }
      }
      let moon = body.group()
      if i == 1 {
        moon.sphere(material(0xeee8de, 0.12, 0.5, 0.24), 0.47, 0, 0, 0.069)
        moon.eulerAngles.z = 0.4
      }
      motions.append { t in
        wheel.eulerAngles.y = [0.88, 2.34, 5.39, 3.43][i] + t * tau / (19 + CGFloat(i) * 13)
        moon.eulerAngles.y = t * 0.78
        globe.eulerAngles.y = t * 0.38
      }
    }
    let belt = model.group(0, center, 0)
    belt.eulerAngles.z = 0.196
    let dust = model.group()
    for _ in 0..<1400 {
      let a = dice.unit() * tau
      let r = 4.72 + pow(dice.unit(), 2) * 1.81
      dust.sphere(
        lit(dice.pick([0xffc769, 0x83ddff, 0xffeddc]), 0.74), r * sin(a),
        dice.signed() * dice.unit() * 0.31, r * cos(a), 0.004 + 0.012 * dice.unit(), 5)
    }
    SCNTransaction.flush()
    let particles = dust.flattenedClone()
    dust.removeFromParentNode()
    belt.addChildNode(particles)
    motions.append { t in particles.eulerAngles.y = t * 0.038 }
    sparkles(count: 86, coastal: false)
  }
}
