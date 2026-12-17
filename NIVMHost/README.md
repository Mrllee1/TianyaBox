# 爱锦 · TianyaBox AI A + application-space B

The visible application name is `爱锦`. The repository remains `TianyaBox`; its
mascot and primary icon use the reference-inspired red-and-white koi with aqua eyes and a flower hat in
`Design/Branding/Aijin`. Regenerate asset sizes with
`xcrun swift scripts/generate_aijin_brand_assets.swift` and validate with
`scripts/validate_app_icons.sh`. The host product is now AijinAI; the Bundle ID is
`com.aijin.ai`, with signing team `WFJKWPCH2R`. This is a new iOS application
identity: data and Keychain sessions from `com.tianya.tempmail` do not migrate
automatically. The old test installation is not removed by building the new ID.

## A/B surfaces

- A is the native SwiftUI AI character product in `QingqingA`: discovery, role
  details, email/device login, model selection, chat, creation, memories, gifts,
  membership, simulator scenes, and the verified H5 theater adapter.
- The retired mailbox implementation and its unused artwork have been removed.
- B retains its encrypted application catalog, downloads, verified installation,
  NIVM/QEMU runtime and floating guest return.
- Existing routing remains compatible: `aijin://ai` selects AI A;
  `aijin://box`, `open`, `install`, and `native` select B. The selected surface
  persists across launch; guest relaunch callbacks preserve it.

## AI service configuration

The public service base is configurable through `QingqingAPIBaseURL` or the private
configuration staged into the app before signing. Full protocol configuration is
local-only at `../.private/qingqing-service.json`; the build script stages it with
`stage_qingqing_configuration.py`. Signing and response-cipher values must not be
committed. A clone without private configuration supports public browsing only.

The adapter uses a new per-installation 32-hex identifier, a Keychain session, the
service request-signing protocol and its optional AES response envelope. Email
verification starts by establishing this installation's device session. No Android
hardware identifiers or captured user sessions are reused. HTTPS certificate
validation remains enabled. No real payment is part of the verification procedure.

Protocol contract checks:

```sh
xcrun swiftc -parse-as-library QingqingA/QingqingModels.swift QingqingA/QingqingAPI.swift Tests/QingqingContractCheck.swift -o Build/QA/qingqing/contract-check
Build/QA/qingqing/contract-check
```

Live test outcomes and remaining acceptance limits are recorded in
`../docs/audits/qingqing-a-20261108/REPORT.md`.

## User flow

### Capability-based package registration

Host runtime version 2 supports `runtimeProfile` in admin API app records, mapped
to `rp` in the client catalog. This describes existing host capabilities; it does
not download new native runtime code. Omitting the profile keeps existing catalog
records compatible. HBuilder is detected through `CFBundleExecutable=HBuilder`
for every bundle ID and always uses its full-process bootstrap.

```json
{
  "schemaVersion": 1,
  "minimumHostRuntime": 2,
  "launchMode": "auto",
  "requiredCapabilities": ["nivm-v1", "hbuilder-bootstrap-v1", "scene-lifecycle-v1"]
}
```

Supported launch modes are `auto`, `in-process`, and `full-process`. Supported
requirements are `nivm-v1`, `in-process-bootstrap`, `full-process-bootstrap`,
`scene-lifecycle-v1`, `hbuilder-bootstrap-v1`, and `flutter-sidecar-v1`. The last
capability describes the existing source-built Flutter sidecar pipeline, which
still validates its pinned bundle ID and engine; it does not make arbitrary
Flutter engines or native plugins compatible.

The same JSON may be embedded as `Payload/<app>.app/appbox-runtime.json` before
computing the final IPA SHA-256. The catalog and package requirements are both
enforced; conflicting explicit launch modes, invalid manifests, unsupported
capabilities and newer minimum host versions fail before launch. An explicit
in-process configuration cannot override HBuilder's full-process requirement.

Inspect an already converted package and generate its hashes and registration
requirements without modifying the IPA:

```sh
python3 Tools/inspect_guest_runtime.py /path/to/converted.ipa \
  --package-url https://example.com/converted.ipa \
  --nivm-url https://example.com/rocketship.nivm \
  --output /tmp/app-registration.json
```

This produces an admin API payload fragment. Supply its category, group and icon
when creating the app, or `PUT /admin/apps/<id>` to update `runtimeProfile` on an
existing IPA record. `runtimeProfile: null` clears an override. The admin form has
no runtime-profile editor yet. The inspection command checks package structure
and requirements; conversion and successful real-device verification are still
required before publishing. A host update introducing runtime version 2 must be
installed once before these new profiles can be delivered.

The client sends `X-AppBox-Host-Runtime` and `X-AppBox-Host-Capabilities` on catalog
requests. Legacy clients retain unprofiled applications; applications with new
profiles are withheld from clients that cannot enforce them. Deep-link resolution
accepts the equivalent `host_runtime` and `host_capabilities` body properties and
returns HTTP 426 with `HOST_RUNTIME_UPGRADE_REQUIRED` when requirements are unmet.

Run the resolver checks without a connected phone:

```sh
swiftc Runner/GuestRuntimeProfile.swift Tests/GuestRuntimeProfileCheck.swift -o /tmp/runtime-check
/tmp/runtime-check
```

1. The activated B face restores its last verified catalog from Application Support so a
   return/relaunch can render immediately, then refreshes the encrypted catalog
   from `AijinCatalogBaseURL` in the background.
2. The launcher renders server categories as five-column cards with real app
   icons and per-app `安装` / `启动` state.
3. `安装` downloads the converted IPA, verifies its SHA-256, bundle ID,
   version, build, `rocketship.nivm`/Flutter sidecar, and NIVM SHA-256.
4. The validated application is kept under Aijin's Documents container.
5. `启动` enters the selected NIVM/QEMU guest in the current Aijin process;
   the user does not need to reopen Aijin manually.
6. The guest window keeps a draggable PlayBox-style floating control. Tap it
   once to open PlayBox's full-screen pass-through menu and its separate
   `返回沙盒` action, then tap that action to relaunch the Aijin launcher
   automatically.

Every visible tile, including the source-built `pornhub_client`/天涯 package,
comes from the encrypted server catalog. A `.nivm.zip` URL selects the
source-built Flutter sidecar package format; converted applications use the
generic IPA-with-embedded-`rocketship.nivm` format. There is no hard-coded
launcher tile or server `runtime` selector.

The production catalog at `https://3601.help` currently contains five verified
entries in two groups:

- 看片: 天涯、成人抖音、成人抖音 3188.tv
- 直播: DYZB 官签、DYZB TF

## PlayBox-aligned launcher UI

- The launcher uses five-column app grids, compact rounded icon tiles, and
  separate group-card colors instead of one shared blue background.
- Installed packages show `启动`; packages absent from the local sandbox show
  `安装`. Downloaded applications also appear in a dedicated `已安装` card at
  the top of the catalog, matching PlayBox's icon-grid presentation; tapping an
  installed icon starts it directly.
- During installation, the selected tile shows the current stage or percentage,
  unrelated tiles are temporarily disabled, and a compact progress card shows
  the full download/verification message.
- During startup, the selected app is shown in a modal launch card with the
  PlayBox-aligned title, blue phase progress, green shield status, and a dimmed
  catalog backdrop. The overlay is rendered before entering the blocking NIVM
  bootstrap, preventing a visually blank or unresponsive transition.
- On the first run without a catalog cache, the launcher shows a dedicated
  loading card instead of an empty page. Network failure exposes an inline
  retry action, and pull-to-refresh is available after the launcher appears.
- The guest floating control is installed for the source-built Flutter runtime,
  normal in-process NIVM guests, and the special native-window guest path. It
  can be dragged vertically and snaps to the nearest screen edge.
- The floating control loads the original icon, highlighted icon, return icon,
  and localized title from `PBPlayerKit.framework/Floating.bundle`; a built-in
  Aijin symbol remains as the runtime fallback. Its expanded return action uses
  a compact black translucent card so it does not visually compete with guest
  content.

Real-device QA artifacts for this implementation are under
`Build/DeviceQA/playbox-ui-alignment/`, including the final launcher, loading
state, and Flutter guest screenshots. The revised PlayBox floating-menu proof
is under `Build/DeviceQA/playbox-floating-v2/`: `guest-floating-collapsed.png`,
`guest-floating-menu.png`, and `launcher-after-return.png` cover the collapsed
state, expanded return action, and automatic launcher recovery respectively.
The cache/startup revision is captured under
`Build/DeviceQA/playbox-launch-progress-cache/`: `launcher-cached.png`,
`launch-progress.png`, and `launcher-after-return.png` verify immediate catalog
restoration, the phase overlay, and recovery after the floating return action.
The A/B implementation is captured under `Build/DeviceQA/appbox-ab-surfaces/`:
`privacy-screen.png` and `box-screen.png` are real-device renders of the two
surfaces.

## Prerequisites

- Xcode and CocoaPods
- a connected, trusted iPhone included in the development profile
- `pornhub_client` at `../../pornhub/pornhub_client` for CocoaPods generation
- the verified converted artifacts under `NIVMHost/Artifacts/Guests`
- an installed `/Applications/PlayBox.app`; the build stages the required
  private runtime frameworks from that local application

The runtime frameworks are intentionally not committed to this repository.

## Build, install, and launch

```bash
cd /Users/king/Documents/GitHub/TianyaBox/NIVMHost
pod install
export AIJIN_SIGNING_IDENTITY="<local-development-certificate-SHA1>"
export AIJIN_DEVICE_PROFILE="/absolute/path/to/development.mobileprovision"
./scripts/build_and_install.sh 003F06EE-CAF3-553A-8035-CDD0276F9ED1
```

The device script uses the verified frameworks in `Build/Runtime/Frameworks`
(or `AIJIN_RUNTIME_FRAMEWORKS`), signs with the supplied development profile,
and preserves the installed app identity and existing AI account / B-side guest data.
The runtime preparation path prepares the exact SHA-256 verified Flutter debug interpreter from the local SDK
and stages the eight startup plugins from the verified Tianya 357 IPA.
`AIJIN_FLUTTER_FRAMEWORK_SOURCE` can select that exact SDK framework location.

Successful completion prints `TIANYABOX_HOST_OK`, installs
`com.aijin.ai`, and launches it on the selected device.

## App Store IPA

Use the App Store build script instead of wrapping a device-specific build by
hand:

```bash
cd /Users/king/Documents/GitHub/TianyaBox/NIVMHost
./scripts/build_appstore_ipa.sh
```

The script creates a `generic/platform=iOS` archive, embeds and validates the
host resources, stages and signs the NIVM runtime, preserves the required standalone 167x167 iPad Pro icon and its
`Info.plist` references, exports with App Store Connect signing, and then
verifies the ZIP, host/extension entitlements, nested code signatures, source
icon sets, and exported app icon bundle. A successful run ends with
`APPSTORE_IPA_OK` and prints the final
IPA path, byte size, and SHA-256.

The verified team is `WFJKWPCH2R`; the current App Store Connect record is
`6832195363`. Manual distribution builds use `AIJIN_PROFILE_SPECIFIER`,
`AIJIN_DISTRIBUTION_PROFILE`, and `AIJIN_SIGNING_IDENTITY`. The matching private
certificate/profile files are kept outside Git in `../.private/apple-distribution`.
Set `AIJIN_RUNTIME_FRAMEWORKS` to an already verified complete runtime directory
and `AIJIN_STRIP_RUNTIME=0` to retain that runtime's code. The script stages the
private AI service configuration before signing and scopes Keychain access to
the host's own application identifier.

Current full-function submission drafts are in `AppStore/Aijin-1.0`; old mailbox
materials are archived in `../docs/archive/tempmail-appstore-1.0`. Successful
technical export does not establish App Review eligibility. The complete AI and
native application-space build 1.0.0 (2) has been uploaded, processed as VALID,
and selected in the version draft. Download pricing is free. The version remains
in Prepare for Submission. The latest user instruction authorizes the assistant
to submit for review; the actual Add for Review attempt is blocked by missing
content rights, age-rating answers, and published app privacy responses.
See `../docs/audits/aijin-appstore-20261108/REPORT.md`.

Build 2 updates only the A-side publisher privacy-policy link via
`AijinPrivacyPolicyURL`; the service-agreement route stays unchanged. The public
policy page is saved in App Store Connect. B-side source, service configuration,
and runtime code/resources match build 1. Third-party privacy details, content
rights, and the complete age rating still need verification before submission.

The final bundle validation also rejects the non-public `-[NSBundle _cfBundle]`
selector and requires non-empty Contacts, Speech Recognition, and Calendar
purpose strings. Guest identity redirection creates its Core Foundation bundle
with the public `CFBundleCreate` API instead of calling the private selector.

The verified custom `ios_debug_unopt` Flutter engine remains the distribution
default because the smaller pure release engine currently crashes the
source-built Flutter guest during VM initialization. Debug and local symbols
are stripped from the staged copy, leaving the original engine build untouched.

The alternate surface is selected only through the registered URL scheme:

```bash
# Select the AI companion surface.
xcrun devicectl device process launch --device <device-identifier> \
  --terminate-existing --payload-url aijin://ai com.aijin.ai

# Select the app-center surface.
xcrun devicectl device process launch --device <device-identifier> \
  --terminate-existing --payload-url aijin://box com.aijin.ai
```

The selected surface is persisted so a guest relaunch can return to the same
surface. Opening `aijin://ai` switches back to the AI companion surface.

Production catalog and encrypted-image settings can be supplied without
editing source:

```bash
AIJIN_CATALOG_BASE_URL=https://3601.help \
AIJIN_CLIENT_AES_KEY='<base64-32-byte-key>' \
AIJIN_ASSET_AES_KEY='<base64-or-hex-key>' \
AIJIN_ASSET_AES_IV='<base64-or-hex-iv>' \
./scripts/build_and_install.sh <device-identifier>
```

If the image key and IV are empty, both client and backend use the documented
SHA-256 fallback material. Never commit production secrets.

## Adding another application

Convert and validate the exact IPA first. Then create the entry in Aijin
Admin with all of the following fields:

- display name, icon, category, and group
- converted IPA URL and exact SHA-256
- bundle ID, version, and build from the converted package
- authoritative NIVM URL and exact SHA-256

No launcher code or new tile is required for a normal server-provided app.
Package-specific runtime compatibility work may still be necessary when a new
native framework, syscall, entitlement assumption, or guest ABI is encountered.

## Distribution boundary

The target uses QEMU/TCI, NIVM guest artifacts, patched private runtime
frameworks, and behavior reconstructed from PlayBox. It is suitable for the
current controlled-device research workflow, but it should not be represented
as App-Store-safe or expected to pass App Review in this form.
