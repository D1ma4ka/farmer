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
products.append(.executable(name: "StudyFarmWidget", targets: ["StudyFarmWidget"]))
targets.append(.executableTarget(
    name: "StudyFarmWidget",
    dependencies: ["StudyFarmCore"],
    swiftSettings: [.unsafeFlags(["-application-extension"])],
    // Foundation starts the extension and then calls the Swift widget entry.
    linkerSettings: [.unsafeFlags([
        "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain",
        "-Xlinker", "-u", "-Xlinker", "_main"
    ])]
))
#endif

let package = Package(
    name: "StudyFarm",
    platforms: [.macOS(.v13)],
    products: products,
    targets: targets
)
