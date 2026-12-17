import Foundation

@main
enum GuestRuntimeProfileCheck {
  static func main() throws {
    var passed = 0
    func check(_ condition: @autoclosure () throws -> Bool, _ name: String) throws {
      guard try condition() else { fatalError("FAIL: \(name)") }
      passed += 1
    }
    func rejects(_ name: String, _ operation: () throws -> Void) {
      do { try operation(); fatalError("FAIL: \(name) was accepted") }
      catch { passed += 1 }
    }

    let hbuilder: [String: Any] = [
      "CFBundleExecutable": "HBuilder", "CFBundleIdentifier": "com.new.vendor.product",
    ]
    try check(GuestRuntimeProfile.resolve(appInfo: hbuilder) == .fullProcess,
              "unseen HBuilder bundle uses full bootstrap")
    try check(GuestRuntimeProfile.resolve(appInfo: ["CFBundleExecutable": "Runner"]) == .inProcess,
              "legacy converted Flutter keeps in-process bootstrap")
    try check(GuestRuntimeProfile.resolve(appInfo: [:], usesFlutterSidecar: true) == .fullProcess,
              "source Flutter sidecar keeps full bootstrap")
    let full = GuestRuntimeProfile(launchMode: "full-process")
    try check(GuestRuntimeProfile.resolve(appInfo: ["CFBundleExecutable": "Custom"], catalogProfile: full) == .fullProcess,
              "catalog can select supported bootstrap for an unseen executable")
    rejects("unsupported host version") {
      try GuestRuntimeProfile(minimumHostRuntime: 99).validateHostSupport()
    }
    rejects("unsupported capability") {
      try GuestRuntimeProfile(requiredCapabilities: ["new-native-engine"]).validateHostSupport()
    }
    rejects("unknown schema") { try GuestRuntimeProfile(schemaVersion: 2).validateHostSupport() }
    rejects("unknown mode") { try GuestRuntimeProfile(launchMode: "download-plugin").validateHostSupport() }
    rejects("cannot downgrade HBuilder bootstrap") {
      _ = try GuestRuntimeProfile.resolve(appInfo: hbuilder,
                                          catalogProfile: .init(launchMode: "in-process"))
    }
    rejects("catalog cannot override conflicting package requirement") {
      _ = try GuestRuntimeProfile.resolve(appInfo: [:], catalogProfile: full,
                                          packageProfile: .init(launchMode: "in-process"))
    }
    rejects("package cannot bypass unsupported requirements") {
      _ = try GuestRuntimeProfile.resolve(appInfo: [:], catalogProfile: full,
                                          packageProfile: .init(minimumHostRuntime: 99))
    }

    let fixture = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: fixture, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: fixture) }
    try PropertyListSerialization.data(fromPropertyList: hbuilder, format: .binary, options: 0)
      .write(to: fixture.appendingPathComponent("Info.plist"))
    try check(GuestRuntimeProfile.resolve(appBundleURL: fixture) == .fullProcess,
              "installed bundle without new manifest is detected")
    let manifest = fixture.appendingPathComponent(GuestRuntimeProfile.manifestFileName)
    try JSONEncoder().encode(GuestRuntimeProfile(minimumHostRuntime: 99)).write(to: manifest)
    rejects("installed manifest version is enforced") {
      _ = try GuestRuntimeProfile.resolve(appBundleURL: fixture)
    }
    try Data("invalid JSON".utf8).write(to: manifest)
    rejects("malformed manifest does not silently downgrade to auto") {
      _ = try GuestRuntimeProfile.resolve(appBundleURL: fixture)
    }
    print("GUEST_RUNTIME_PROFILE_OK checks=\(passed) host=\(GuestRuntimeProfile.hostRuntimeVersion)")
  }
}
