import Foundation

enum GuestLaunchMode: String, Codable {
  case automatic = "auto"
  case inProcess = "in-process"
  case fullProcess = "full-process"
}

/// Declarative requirements for capabilities already implemented by the host.
/// This contract never supplies executable patches or native plug-ins.
struct GuestRuntimeProfile: Codable, Hashable {
  static let hostRuntimeVersion = 2
  static let manifestFileName = "appbox-runtime.json"
  static let supportedCapabilities: Set<String> = [
    "nivm-v1", "in-process-bootstrap", "full-process-bootstrap",
    "scene-lifecycle-v1", "hbuilder-bootstrap-v1", "flutter-sidecar-v1",
  ]

  let schemaVersion: Int
  let minimumHostRuntime: Int
  let launchMode: String
  let requiredCapabilities: [String]

  init(
    schemaVersion: Int = 1,
    minimumHostRuntime: Int = 2,
    launchMode: String = "auto",
    requiredCapabilities: [String] = []
  ) {
    self.schemaVersion = schemaVersion
    self.minimumHostRuntime = minimumHostRuntime
    self.launchMode = launchMode
    self.requiredCapabilities = requiredCapabilities
  }

  func validateHostSupport() throws {
    guard schemaVersion == 1 else {
      throw CompatibilityError("此应用使用新的运行配置格式，请升级爱锦后重试")
    }
    guard minimumHostRuntime > 0, minimumHostRuntime <= Self.hostRuntimeVersion else {
      throw CompatibilityError("此应用需要运行时版本 \(minimumHostRuntime)，当前为 \(Self.hostRuntimeVersion)，请升级爱锦")
    }
    guard GuestLaunchMode(rawValue: launchMode) != nil else {
      throw CompatibilityError("当前版本不支持此应用的启动方式：\(launchMode)")
    }
    let missing = Set(requiredCapabilities).subtracting(Self.supportedCapabilities).sorted()
    guard missing.isEmpty else {
      throw CompatibilityError("此应用需要当前版本尚未支持的运行能力：\(missing.joined(separator: "、"))，请升级爱锦")
    }
  }

  static func resolve(
    appInfo: [String: Any],
    catalogProfile: Self? = nil,
    packageProfile: Self? = nil,
    usesFlutterSidecar: Bool = false
  ) throws -> GuestLaunchMode {
    let profiles = [catalogProfile, packageProfile].compactMap { $0 }
    for profile in profiles { try profile.validateHostSupport() }
    let explicitModes = Set(profiles.map(\.launchMode).filter { $0 != "auto" })
    guard explicitModes.count <= 1 else {
      throw CompatibilityError("应用目录与安装包的启动要求不一致，请联系提供方更新运行配置")
    }

    // Detect the actual bootstrap, independent of bundle ID, name and catalog ID.
    let isHBuilder = appInfo["CFBundleExecutable"] as? String == "HBuilder"
    let needsFullProcess = isHBuilder || usesFlutterSidecar
    if let explicit = explicitModes.first, let mode = GuestLaunchMode(rawValue: explicit) {
      guard mode != .inProcess || !needsFullProcess else {
        throw CompatibilityError("此应用需要完整进程启动，运行配置不能指定进程内启动")
      }
      return mode
    }
    return needsFullProcess ? .fullProcess : .inProcess
  }

  static func resolve(
    appBundleURL: URL,
    catalogProfile: Self? = nil
  ) throws -> GuestLaunchMode {
    let infoData = try Data(contentsOf: appBundleURL.appendingPathComponent("Info.plist"))
    guard let info = try PropertyListSerialization.propertyList(
      from: infoData, format: nil
    ) as? [String: Any] else {
      throw CompatibilityError("无法读取应用的启动信息")
    }
    let manifestURL = appBundleURL.appendingPathComponent(manifestFileName)
    var packageProfile: Self?
    if FileManager.default.fileExists(atPath: manifestURL.path) {
      let size = try manifestURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      guard size <= 65_536 else { throw CompatibilityError("应用运行配置文件过大") }
      do {
        packageProfile = try JSONDecoder().decode(Self.self, from: Data(contentsOf: manifestURL))
      } catch {
        throw CompatibilityError("应用运行配置文件格式错误，请联系提供方重新生成安装包")
      }
    }
    return try resolve(appInfo: info, catalogProfile: catalogProfile, packageProfile: packageProfile)
  }

  struct CompatibilityError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
  }
}
