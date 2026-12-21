import AgentCurtainCore
import SceneKit

typealias V = SCNVector3
let tau = CGFloat.pi * 2

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
  NSColor(
    srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

// Reproducible terrain and lighting details, including across display changes.
struct Dice {
  var seed: UInt64 = 638
  mutating func unit() -> CGFloat {
    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return CGFloat(seed >> 32) / 4_294_967_296
  }
  mutating func signed() -> CGFloat { unit() * 2 - 1 }
  mutating func pick<T>(_ options: [T]) -> T { options[Int(unit() * CGFloat(options.count))] }
}

extension SCNNode {
  @discardableResult func part(
    _ shape: SCNGeometry? = nil, _ mat: SCNMaterial? = nil, _ x: CGFloat = 0, _ y: CGFloat = 0,
    _ z: CGFloat = 0
  ) -> SCNNode {
    let n = SCNNode(geometry: shape)
    if let mat { shape?.materials = [mat] }
    n.position = V(x, y, z)
    addChildNode(n)
    return n
  }
  func group(_ x: CGFloat = 0, _ y: CGFloat = 0, _ z: CGFloat = 0) -> SCNNode {
    part(nil, nil, x, y, z)
  }

  @discardableResult func box(
    _ m: SCNMaterial, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ w: CGFloat, _ h: CGFloat,
    _ d: CGFloat, _ bevel: CGFloat = 0
  ) -> SCNNode {
    let g = SCNBox(width: w, height: h, length: d, chamferRadius: bevel)
    if bevel > 0 { g.chamferSegmentCount = 2 }
    return part(g, m, x, y, z)
  }
  @discardableResult func column(
    _ m: SCNMaterial, _ y: CGFloat, _ r: CGFloat, _ h: CGFloat, _ top: CGFloat? = nil,
    _ sides: Int = 64
  ) -> SCNNode {
    let c = SCNCone(topRadius: top ?? r, bottomRadius: r, height: h)
    c.radialSegmentCount = sides
    return part(c, m, 0, y, 0)
  }
  @discardableResult func sphere(
    _ m: SCNMaterial, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ r: CGFloat, _ facets: Int = 12
  ) -> SCNNode {
    let s = SCNSphere(radius: r)
    s.segmentCount = facets
    if facets <= 8 { s.isGeodesic = true }
    return part(s, m, x, y, z)
  }
  @discardableResult func ring(_ m: SCNMaterial, _ y: CGFloat, _ r: CGFloat, _ thickness: CGFloat)
    -> SCNNode
  {
    let t = SCNTorus(ringRadius: r, pipeRadius: thickness)
    t.ringSegmentCount = r > 2 ? 144 : 48
    t.pipeSegmentCount = 8
    return part(t, m, 0, y, 0)
  }
  @discardableResult func beam(_ m: SCNMaterial, _ a: V, _ b: V, _ r: CGFloat) -> SCNNode {
    let length = hypot(hypot(a.x - b.x, a.y - b.y), a.z - b.z)
    let c = SCNCylinder(radius: r, height: length)
    c.radialSegmentCount = 7
    let n = part(c, m, (a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
    n.simdOrientation = simd_quatf(
      from: SIMD3<Float>(0, 1, 0),
      to: simd_normalize(SIMD3<Float>(Float(b.x - a.x), Float(b.y - a.y), Float(b.z - a.z))))
    return n
  }
  func radial(_ theta: CGFloat, _ radius: CGFloat, _ y: CGFloat = 0) -> SCNNode {
    let n = group(sin(theta) * radius, y, cos(theta) * radius)
    n.eulerAngles.y = theta
    return n
  }
}

final class Studio {
  private var paint = [String: SCNMaterial]()
  var dice = Dice()
  let model = SCNNode()
  let fixed = SCNNode()
  let scene = SCNScene()
  let pivot = SCNNode()
  let camera = SCNNode()
  var motions = [(CGFloat) -> Void]()

  func material(
    _ hex: Int, _ metal: CGFloat = 0, _ rough: CGFloat = 0.48, _ glow: CGFloat = 0,
    _ alpha: CGFloat = 1
  ) -> SCNMaterial {
    let key = "\(hex)-\(metal)-\(rough)-\(glow)-\(alpha)"
    if let m = paint[key] { return m }
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = color(hex)
    m.metalness.contents = metal
    m.roughness.contents = rough
    if glow > 0 {
      m.emission.contents = color(hex)
      m.emission.intensity = glow
    }
    if alpha < 1 {
      m.transparency = alpha
      m.writesToDepthBuffer = false
      m.isDoubleSided = true
    }
    paint[key] = m
    return m
  }
  func lit(_ hex: Int, _ power: CGFloat = 2) -> SCNMaterial { material(hex, 0.15, 0.24, power) }

  func lamp(
    _ type: SCNLight.LightType, _ hex: Int, _ energy: CGFloat, _ pos: V, shadow: Bool = false
  ) {
    let n = scene.rootNode.group()
    n.position = pos
    let l = SCNLight()
    l.type = type
    l.color = color(hex)
    l.intensity = energy
    n.light = l
    if type != .ambient { n.look(at: V(0, 0, 0)) }
    if shadow {
      l.castsShadow = true
      l.shadowRadius = 5
      l.shadowSampleCount = 12
      l.shadowMapSize = CGSize(width: 2048, height: 2048)
      l.orthographicScale = 7.5
      l.zNear = 0.1
      l.zFar = 36
      l.shadowBias = 0.008
      l.shadowColor = color(0x100f2f, 0.58)
    }
  }

  func assemble(_ theme: Theme, aspect: CGFloat) {
    let sky = theme == .aurelia
    let daylight = sky || theme == .yunagi
    let root = scene.rootNode
    root.addChildNode(model)
    root.addChildNode(pivot)
    pivot.addChildNode(camera)
    let lens = SCNCamera()
    lens.projectionDirection = .vertical
    lens.fieldOfView = CGFloat(2 * atan(max(sky ? 0.302 : 0.269, 0.42 / aspect)) * 180 / .pi)
    lens.zNear = 0.3
    lens.zFar = 100
    lens.exposureOffset = -0.6
    lens.wantsHDR = true
    lens.wantsExposureAdaptation = false
    lens.bloomIntensity = 0.77
    lens.bloomThreshold = 0.79
    lens.bloomBlurRadius = 9
    lens.screenSpaceAmbientOcclusionIntensity = 1.15
    lens.screenSpaceAmbientOcclusionRadius = 0.32
    lens.screenSpaceAmbientOcclusionBias = 0.018
    camera.camera = lens
    pivot.position.y = sky ? 0.85 : 1.05
    camera.position = V(0, sky ? 4.9 : 6.0, sky ? 17.8 : 18.6)
    camera.look(at: pivot.position)
    scene.background.contents = Panorama.sky(theme, aspect: aspect)
    scene.lightingEnvironment.contents = Panorama.studio(theme != .yunagi)
    if daylight {
      scene.lightingEnvironment.intensity = sky ? 0.48 : 0.36
      scene.fogStartDistance = sky ? 19.0 : 22.3
      scene.fogEndDistance = sky ? 32 : 35
      scene.fogColor = color(sky ? 0x73acf5 : 0xd2858c)
      lamp(.ambient, sky ? 0xb8dfff : 0xffccb6, sky ? 105 : 95, V(0, 0, 0))
      lamp(
        .directional, sky ? 0xffdda1 : 0xffaf6b, sky ? 780 : 850, V(-8, sky ? 10 : 5, 5),
        shadow: true
      )
      lamp(.directional, sky ? 0x7fb9ff : 0x938aff, 265, V(7, 5, 4))
      lamp(.directional, sky ? 0xffc4af : 0xff7540, 890, V(1, 4, -7))
      if sky { aurelia() } else { yunagi() }
    } else {
      switch theme {
      case .kyoto: kyoto()
      case .solaris: solaris()
      case .aurora: aurora()
      case .cyber: cyber()
      default: return
      }
    }
    // Attach and flush transforms before batching, so nested local origins are preserved.
    model.addChildNode(fixed)
    SCNTransaction.flush()
    let batch = fixed.flattenedClone()
    fixed.removeFromParentNode()
    model.addChildNode(batch)
    motions.append { [pivot, model] t in
      switch theme {
      case .kyoto, .aurora: pivot.eulerAngles.y = 0.74 * sin(t * tau / 76 - 0.35)
      case .solaris: pivot.eulerAngles.y = 1.52 + t * tau / 95
      case .cyber: pivot.eulerAngles.y = 0.36 + t * tau / 66
      default: pivot.eulerAngles.y = t * tau / (sky ? 56 : 60)
      }
      if sky { model.position.y = sin(t * 0.68) * 0.075 }
    }
  }
}

/// The render thread owns elapsed time. Pauses discard the gap before the first resumed frame.
struct SceneClock {
  private var previous: TimeInterval?
  private(set) var elapsed: TimeInterval = 0
  var speed: Double = 1 {
    didSet { if speed == 0 || oldValue == 0 { previous = nil } }
  }

  mutating func sample(_ time: TimeInterval) -> TimeInterval {
    if let previous { elapsed += max(0, time - previous) * speed }
    previous = time
    return elapsed
  }
}

public final class Diorama: NSObject, SCNSceneRendererDelegate {
  public let scene: SCNScene
  public let camera: SCNNode
  private let motions: [(CGFloat) -> Void]
  private let clockLock = NSLock()
  private var clock = SceneClock()

  public func setSpeed(_ multiplier: Double) {
    clockLock.withLock { clock.speed = multiplier }
  }
  public init(theme: Theme, aspect: CGFloat) {
    let studio = Studio()
    studio.assemble(theme, aspect: max(0.2, aspect))
    scene = studio.scene
    camera = studio.camera
    motions = studio.motions
    super.init()
    pose(at: 0)
  }
  public func pose(at time: TimeInterval) {
    for update in motions { update(CGFloat(time)) }
  }
  public func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
    let elapsed = clockLock.withLock { clock.sample(time) }
    pose(at: elapsed)
  }
}
