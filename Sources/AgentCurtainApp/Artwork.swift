import AgentCurtainCore
import AppKit
import CurtainArt
import SceneKit

/// Scene construction runs after the opaque cover is up. Stale completions never open a window.
final class Artwork: NSView {
  private static let builder = DispatchQueue(label: "dev.agentcurtain.models", qos: .userInitiated)
  private var diorama: Diorama?
  private var renderer: SCNView?
  private var plan: Presentation
  private var frozen = false
  private var lidPaused = false

  func pauseForLid(_ paused: Bool) {
    guard paused != lidPaused else { return }
    lidPaused = paused
    apply(plan)
  }

  init(frame: NSRect, theme: Theme, plan: Presentation) {
    self.plan = plan
    super.init(frame: frame)
    guard plan.background != .black else { return }
    let gradient = CAGradientLayer()
    gradient.colors = Panorama.palette(theme).map(\.cgColor)
    gradient.startPoint = CGPoint(x: 0.5, y: 1)
    gradient.endPoint = CGPoint(x: 0.5, y: 0)
    wantsLayer = true
    gradient.frame = bounds
    gradient.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
    layer?.addSublayer(gradient)
    guard plan.background == .scene, MTLCreateSystemDefaultDevice() != nil else { return }
    let aspect = frame.width / frame.height
    Self.builder.async { [weak self] in
      guard self != nil else { return }
      let art = autoreleasepool { Diorama(theme: theme, aspect: aspect) }
      DispatchQueue.main.async { [weak self] in
        self?.install(art)
      }
    }
  }
  required init?(coder: NSCoder) { nil }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  private func install(_ art: Diorama) {
    guard !frozen, window != nil else { return }
    let view = SCNView(
      frame: bounds,
      options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
    view.autoresizingMask = [.width, .height]
    view.backgroundColor = .black
    view.antialiasingMode = .multisampling4X
    view.allowsCameraControl = plan.allowsCameraControl
    view.autoenablesDefaultLighting = false
    view.scene = art.scene
    view.pointOfView = art.camera
    diorama = art
    renderer = view
    addSubview(view)
    apply(plan)
  }

  func apply(_ plan: Presentation) {
    guard !frozen else { return }
    self.plan = plan
    guard let view = renderer, let art = diorama else { return }
    if lidPaused {
      view.rendersContinuously = false
      view.isPlaying = false
      view.delegate = nil
      view.scene?.isPaused = true
      return
    }
    view.scene?.isPaused = false
    art.setSpeed(plan.speedMultiplier)
    view.preferredFramesPerSecond = plan.framesPerSecond
    view.delegate = plan.animated ? art : nil
    view.isPlaying = plan.animated
    view.rendersContinuously = plan.animated
    // Request one frame even when continuous updates are suspended.
    view.needsDisplay = true
  }

  // Keep the last drawable and opaque backing. Also reject late scene builds
  // and playback changes until the entire window is torn down.
  func freezeForLock() {
    guard !frozen else { return }
    frozen = true
    renderer?.rendersContinuously = false
    renderer?.isPlaying = false
    renderer?.delegate = nil
  }

  func stop() {
    freezeForLock()
    renderer?.scene = nil
    renderer?.removeFromSuperview()
    renderer = nil
    diorama = nil
  }
}
