#!/usr/bin/env python3
"""Inspect a converted NIVM IPA and emit server registration metadata.

This does not convert an original IPA or prove runtime compatibility. It emits
requirements for existing host capabilities; validate the package on a device
before enabling its catalog record.
"""

import argparse
import hashlib
import json
import plistlib
import stat
import zipfile
from pathlib import Path, PurePosixPath


CAPABILITIES = {
    "nivm-v1", "in-process-bootstrap", "full-process-bootstrap",
    "scene-lifecycle-v1", "hbuilder-bootstrap-v1", "flutter-sidecar-v1",
}


def stream_hash(stream):
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def file_hash(path):
    with path.open("rb") as stream:
        return stream_hash(stream)


def inspect(ipa, launch_mode="auto"):
    if ipa.stat().st_size > 500 * 1024 * 1024:
        raise ValueError("IPA exceeds the host's 500 MB limit")
    with zipfile.ZipFile(ipa) as archive:
        entries = archive.infolist()
        for entry in entries:
            path = PurePosixPath(entry.filename)
            if (not path.parts or path.parts[0] != "Payload" or path.is_absolute()
                    or ".." in path.parts or stat.S_ISLNK(entry.external_attr >> 16)):
                raise ValueError(f"Unsupported archive path: {entry.filename}")
        if len({entry.filename for entry in entries}) != len(entries):
            raise ValueError("Duplicate archive paths are not supported")
        if sum(entry.file_size for entry in entries) > 900 * 1024 * 1024:
            raise ValueError("Extracted IPA exceeds the host's 900 MB limit")
        roots = {PurePosixPath(entry.filename).parts[1] for entry in entries
                 if len(PurePosixPath(entry.filename).parts) > 1
                 and PurePosixPath(entry.filename).parts[1].endswith(".app")}
        if len(roots) != 1:
            raise ValueError("Expected exactly one Payload/*.app")
        root = f"Payload/{next(iter(roots))}/"
        info = plistlib.loads(archive.read(root + "Info.plist"))
        for key in ("CFBundleIdentifier", "CFBundleExecutable", "CFBundleShortVersionString", "CFBundleVersion"):
            if not isinstance(info.get(key), str) or not info[key]:
                raise ValueError(f"Missing {key}")
        archive.getinfo(root + info["CFBundleExecutable"])
        with archive.open(root + "rocketship.nivm") as stream:
            if stream.read(4) != b"NIVM":
                raise ValueError("rocketship.nivm has an invalid header")
        with archive.open(root + "rocketship.nivm") as stream:
            nivm_hash = stream_hash(stream)

        package_profile = None
        if root + "appbox-runtime.json" in archive.namelist():
            entry = archive.getinfo(root + "appbox-runtime.json")
            if entry.file_size > 65_536:
                raise ValueError("Runtime profile exceeds 64 KB")
            package_profile = json.loads(archive.read(entry))
            if not isinstance(package_profile, dict) or type(package_profile.get("schemaVersion")) is not int or package_profile["schemaVersion"] != 1:
                raise ValueError("Unsupported runtime profile schema")
            required = package_profile.get("requiredCapabilities")
            if not isinstance(required, list) or not all(isinstance(item, str) for item in required):
                raise ValueError("Invalid requiredCapabilities")
            unknown = set(required) - CAPABILITIES
            if unknown:
                raise ValueError(f"Unsupported capabilities: {sorted(unknown)}")
            minimum = package_profile.get("minimumHostRuntime")
            if type(minimum) is not int or not 1 <= minimum <= 2:
                raise ValueError("Package requires another host runtime version")
            package_mode = package_profile.get("launchMode")
            if package_mode not in ("auto", "in-process", "full-process"):
                raise ValueError("Unsupported package launch mode")
            if package_mode != "auto":
                if launch_mode != "auto" and launch_mode != package_mode:
                    raise ValueError("Catalog and package launch modes conflict")
                launch_mode = package_mode

        hbuilder = info["CFBundleExecutable"] == "HBuilder"
        if hbuilder and launch_mode == "in-process":
            raise ValueError("HBuilder requires full-process bootstrap")
        if launch_mode == "auto":
            launch_mode = "full-process" if hbuilder else "in-process"
        required = {"nivm-v1", "scene-lifecycle-v1", f"{launch_mode}-bootstrap"}
        if hbuilder:
            required.add("hbuilder-bootstrap-v1")
        if package_profile:
            required.update(package_profile["requiredCapabilities"])
        return {
            "name": info.get("CFBundleDisplayName") or info.get("CFBundleName") or ipa.stem,
            "type": "ipa",
            "bundleId": info["CFBundleIdentifier"],
            "version": info["CFBundleShortVersionString"],
            "build": info["CFBundleVersion"],
            "downloadSha256": file_hash(ipa),
            "nivmSha256": nivm_hash,
            "runtimeProfile": {
                "schemaVersion": 1,
                "minimumHostRuntime": 2,
                "launchMode": launch_mode,
                "requiredCapabilities": sorted(required),
            },
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("--launch-mode", choices=("auto", "in-process", "full-process"), default="auto")
    parser.add_argument("--package-url")
    parser.add_argument("--nivm-url")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    try:
        result = inspect(args.ipa, args.launch_mode)
    except (OSError, ValueError, KeyError, zipfile.BadZipFile, plistlib.InvalidFileException) as error:
        parser.exit(1, f"RUNTIME_INSPECTION_FAILED: {error}\n")
    if args.package_url:
        result["downloadUrl"] = args.package_url
    if args.nivm_url:
        result["nivmUrl"] = args.nivm_url
    output = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(output, encoding="utf-8")
    else:
        print(output, end="")


if __name__ == "__main__":
    main()
