// swift-tools-version: 5.9
import PackageDescription

var products: [Product] = []
var targets: [Target] = [
    .target(name: "StudyFarmCore"),
    .testTarget(name: "StudyFarmCoreTests", dependencies: ["StudyFarmCore"])
]
#if os(macOS)
products.append(.executable(name: "StudyFarm", targets: ["StudyFarmApp"]))
targets.append(.executableTarget(name: "StudyFarmApp", dependencies: ["StudyFarmCore"]))
#endif

let package = Package(
    name: "StudyFarm",
    platforms: [.macOS(.v13)],
    products: products,
    targets: targets
)
