import AgentCurtainCore
import AppKit
import CurtainArt
import SceneKit

/// Scene construction runs after the opaque cover is up. Stale completions never open a window.
final class Artwork: NSView {
  private static let builder = DispatchQueue(label: "dev.agentcurtain.models", qos: .userInitiated)
  private var diorama: Diorama?
  private var renderer: SCNView?
  private var stopped = false

  init(frame: NSRect, theme: Theme, plan: Presentation) {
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
        self?.install(art, plan: plan)
      }
    }
  }
  required init?(coder: NSCoder) { nil }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  private func install(_ art: Diorama, plan: Presentation) {
    guard !stopped, window != nil else { return }
    let view = SCNView(
      frame: bounds,
      options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
    view.autoresizingMask = [.width, .height]
    view.backgroundColor = .black
    view.antialiasingMode = .multisampling4X
    view.allowsCameraControl = plan.allowsCameraControl
    view.preferredFramesPerSecond = plan.framesPerSecond
    view.autoenablesDefaultLighting = false
    view.scene = art.scene
    view.pointOfView = art.camera
    diorama = art
    renderer = view
    if plan.animated { view.delegate = art }
    view.isPlaying = plan.animated
    view.rendersContinuously = plan.animated
    addSubview(view)
    view.needsDisplay = true
  }

  func stop() {
    stopped = true
    renderer?.rendersContinuously = false
    renderer?.isPlaying = false
    renderer?.delegate = nil
    renderer?.scene = nil
    renderer?.removeFromSuperview()
    renderer = nil
    diorama = nil
  }
}
