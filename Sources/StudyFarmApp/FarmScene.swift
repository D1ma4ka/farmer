#if os(macOS)
import AppKit
import SpriteKit
import StudyFarmCore
import SwiftUI

extension PixelArt {
    var texture: SKTexture {
        let texture = SKTexture(cgImage: cgImage)
        texture.filteringMode = .nearest
        return texture
    }
}

struct PlantImage: View {
    private static let ripeImages = Dictionary(uniqueKeysWithValues: Crop.allCases.map {
        ($0, PixelArt.plant($0, stage: 5).cgImage)
    })
    let crop: Crop

    var body: some View {
        if let image = Self.ripeImages[crop] {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
        }
    }
}

struct FarmCanvas: NSViewRepresentable {
    let crop: Crop
    let stage: Int
    let running: Bool
    let visible: Bool
    let night: Bool
    let weather: FarmWeather
    let harvest: Crop?
    let harvestSequence: Int

    func makeNSView(context: Context) -> SKView {
        let view = SKView()
        view.preferredFramesPerSecond = 15
        view.ignoresSiblingOrder = true
        view.presentScene(FarmScene())
        return view
    }

    func updateNSView(_ view: SKView, context: Context) {
        guard let scene = view.scene as? FarmScene else { return }
        scene.configure(
            crop: crop, stage: stage, running: running, visible: visible, night: night, weather: weather,
            harvest: harvest, harvestSequence: harvestSequence
        )
    }

    static func dismantleNSView(_ view: SKView, coordinator: ()) {
        view.presentScene(nil)
    }
}

private final class FarmScene: SKScene {
    private let backdrop = SKSpriteNode()
    private let precipitation = SKSpriteNode()
    private var precipitationTextures: [SKTexture] = []
    private var lastWeatherFrame: Int?
    private var weather = FarmWeather.clear
    private let crops = (0..<3).map { _ in SKSpriteNode() }
    private let farmer = SKSpriteNode()
    private var particles: [SKSpriteNode] = []
    private struct Sky: Hashable {
        let night: Bool
        let weather: FarmWeather
    }

    private var backgrounds: [Sky: SKTexture] = [:]
    private var spriteFrames: [PixelArt.FarmWork: [SKTexture]] = [:]
    private var currentCrop: Crop?
    private var currentStage: Int?
    private var currentNight: Bool?
    private var working = false
    private var visible = true
    private var harvestCrop: Crop?
    private var displayedHarvest = 0
    private var phaseStart: TimeInterval?
    private var lastPose: Pose?
    private var drawThenPark = false
    private let quietAnimation = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

    private struct Pose: Equatable {
        let work: PixelArt.FarmWork
        let frame: Int
        let x: Int
        let y: Int
        let facingLeft: Bool
    }

    override init() {
        super.init(size: CGSize(width: PixelArt.worldWidth, height: PixelArt.worldHeight))
        scaleMode = .aspectFit
        backgroundColor = .black
        backdrop.anchorPoint = .zero
        addChild(backdrop)
        precipitation.anchorPoint = .zero
        precipitation.zPosition = 5
        addChild(precipitation)
        for (index, node) in crops.enumerated() {
            node.anchorPoint = .zero
            node.position = CGPoint(x: 87 + 15 * index, y: index == 1 ? 12 : 14)
            node.zPosition = index == 1 ? 2 : 1
            addChild(node)
        }
        farmer.anchorPoint = CGPoint(x: 0.5, y: 0)
        farmer.zPosition = 3
        addChild(farmer)
    }

    required init?(coder: NSCoder) { nil }

    func configure(
        crop: Crop, stage: Int, running: Bool, visible: Bool, night: Bool, weather: FarmWeather,
        harvest: Crop?, harvestSequence: Int
    ) {
        guard currentNight != night || self.weather != weather || currentCrop != crop || currentStage != stage
            || working != running || self.visible != visible || displayedHarvest != harvestSequence else { return }
        if currentNight != night || self.weather != weather {
            let sky = Sky(night: night, weather: weather)
            let texture = backgrounds[sky] ?? PixelArt.farm(night: night, weather: weather).texture
            backgrounds[sky] = texture
            backdrop.texture = texture
            backdrop.size = texture.size()
            spriteFrames.removeAll()
            lastPose = nil
            currentNight = night
        }
        if self.weather != weather {
            self.weather = weather
            precipitationTextures.removeAll()
            lastWeatherFrame = nil
            precipitation.isHidden = !weather.hasPrecipitation
            if weather.hasPrecipitation { showWeatherFrame(0) }
        }
        if currentCrop != crop || currentStage != stage {
            let texture = PixelArt.plant(crop, stage: stage).texture
            for node in crops {
                node.texture = texture
                node.size = texture.size()
            }
            currentCrop = crop
            currentStage = stage
        }
        if working != running || self.visible != visible {
            phaseStart = nil
            if !visible { stopCelebration() }
        }
        working = running
        self.visible = visible

        if displayedHarvest != harvestSequence {
            displayedHarvest = harvestSequence
            if visible, !quietAnimation, let harvest { celebrate(harvest) }
        }
        if harvestCrop == nil && (!working || phaseStart == nil) { showRest() }
        drawThenPark = !working && !weatherMoves && harvestCrop == nil
        view?.isPaused = !visible
    }

    override func update(_ currentTime: TimeInterval) {
        guard visible else { return }
        if phaseStart == nil { phaseStart = currentTime }
        let elapsed = currentTime - (phaseStart ?? currentTime)
        if weatherMoves { showWeatherFrame(Int(currentTime * 8) % PixelArt.precipitationFrames) }
        if let harvestCrop {
            if elapsed >= celebrationDuration(harvestCrop) {
                stopCelebration()
                phaseStart = nil
                showRest()
                drawThenPark = !working && !weatherMoves
            } else {
                let frame = min(3, Int(elapsed * 4))
                show(Pose(work: .harvest, frame: frame, x: 89, y: 7, facingLeft: false))
                animateCelebration(elapsed, crop: harvestCrop)
            }
            return
        }
        guard working, !quietAnimation else {
            if !quietAnimation { showRest() }
            else if working { show(Pose(work: .water, frame: 2, x: 88, y: 7, facingLeft: false)) }
            drawThenPark = !weatherMoves
            return
        }
        let t = elapsed.truncatingRemainder(dividingBy: 10)
        let frame = Int(t * 7) % 4
        let pose: Pose
        switch t {
        case 0..<2:
            pose = Pose(work: .walk, frame: frame, x: 71 + Int(t * 9), y: 7, facingLeft: false)
        case 2..<4.6:
            pose = Pose(work: .water, frame: Int(t * 5) % 4, x: 88, y: 7, facingLeft: false)
        case 4.6..<6:
            pose = Pose(work: .walk, frame: frame, x: 88 + Int((t - 4.6) * 17), y: 7, facingLeft: false)
        case 6..<8:
            pose = Pose(work: .till, frame: Int(t * 6) % 4, x: 111, y: 7, facingLeft: false)
        default:
            pose = Pose(work: .walk, frame: frame, x: 111 - Int((t - 8) * 20), y: 7, facingLeft: true)
        }
        show(pose)
    }

    override func didFinishUpdate() {
        guard drawThenPark else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.drawThenPark else { return }
            self.drawThenPark = false
            self.view?.isPaused = true
        }
    }

    private var weatherMoves: Bool { weather.hasPrecipitation && !quietAnimation }

    private func showWeatherFrame(_ frame: Int) {
        guard lastWeatherFrame != frame else { return }
        if precipitationTextures.isEmpty {
            precipitationTextures = (0..<(quietAnimation ? 1 : PixelArt.precipitationFrames)).map {
                PixelArt.precipitation(weather, frame: $0).texture
            }
        }
        precipitation.texture = precipitationTextures[frame]
        precipitation.size = precipitationTextures[frame].size()
        lastWeatherFrame = frame
    }

    private func showRest() {
        show(Pose(work: .rest, frame: 0, x: 71, y: 7, facingLeft: false))
    }

    private func show(_ pose: Pose) {
        guard pose != lastPose else { return }
        if spriteFrames[pose.work] == nil {
            spriteFrames[pose.work] = (0..<4).map {
                PixelArt.farmer(work: pose.work, frame: $0, night: currentNight == true).texture
            }
        }
        if let texture = spriteFrames[pose.work]?[pose.frame] {
            farmer.texture = texture
            farmer.size = texture.size()
        }
        farmer.xScale = pose.facingLeft ? -1 : 1
        farmer.position = CGPoint(x: pose.x, y: pose.y)
        lastPose = pose
    }

    private func celebrationDuration(_ crop: Crop) -> TimeInterval {
        1.15 + Double(Crop.allCases.firstIndex(of: crop) ?? 0) * 0.22
    }

    private func celebrate(_ crop: Crop) {
        stopCelebration()
        phaseStart = nil
        harvestCrop = crop
        let fruit = PixelArt.plant(crop, stage: 5).texture
        let sparkle = PixelArt.sparkle(gold: crop == .pumpkin || crop == .watermelon).texture
        let count = 2 + (Crop.allCases.firstIndex(of: crop) ?? 0)
        for index in 0..<count {
            let node = SKSpriteNode(texture: index == 0 ? fruit : sparkle)
            node.zPosition = 4
            addChild(node)
            particles.append(node)
        }
    }

    private func animateCelebration(_ elapsed: TimeInterval, crop: Crop) {
        let progress = min(1, elapsed / celebrationDuration(crop))
        for (index, particle) in particles.enumerated() {
            let local = max(0, min(1, progress * 1.25 - Double(index % 4) * 0.075))
            let distance = Double((index + 2) / 2) * (index % 2 == 0 ? 1 : -1)
            particle.position = CGPoint(
                x: Int(105 + distance * 10 * local),
                y: Int(24 + (index == 0 ? 24 : 34) * sin(.pi * local))
            )
            particle.isHidden = local == 0 || local == 1
        }
    }

    private func stopCelebration() {
        for node in particles { node.removeFromParent() }
        particles.removeAll()
        harvestCrop = nil
    }
}
#endif
