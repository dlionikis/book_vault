"""Build and locally export the BookVault production scheme on macOS."""
import argparse
from datetime import datetime
import hashlib
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile


IOS = Path(__file__).resolve().parents[1] / "ios"
OUTPUT = IOS / "build" / "adhoc"
LATEST_ARCHIVE = OUTPUT / "latest.xcarchive"
LATEST_IPA = OUTPUT / "BookVault.ipa"


def publish_link(link, target):
    # Replace only after success. Each caller builds and exports in its own directory.
    with tempfile.TemporaryDirectory(dir=OUTPUT) as temp:
        pending = Path(temp) / link.name
        pending.symlink_to(os.path.relpath(target, link.parent))
        pending.replace(link)


def output_directory():
    return Path(tempfile.mkdtemp(prefix=datetime.now().strftime("%Y-%m-%d_%H-%M-%S-"), dir=OUTPUT))


def build(action):
    profile = os.environ.get("IOS_ADHOC_PROFILE", "ad-hoc-2026-12-01")
    args = [
        "xcodebuild", action, "-project", IOS / "BookVault.xcodeproj",
        "-scheme", "BookVault-Production", "-configuration", "Release",
        "-destination", "generic/platform=iOS",
        "CODE_SIGN_STYLE=Manual",
        "CODE_SIGN_IDENTITY=Apple Distribution",
        f"PROVISIONING_PROFILE_SPECIFIER={profile}",
    ]
    directory = output_directory()
    if action == "build":
        subprocess.run([*args, f"CONFIGURATION_BUILD_DIR={directory}"], check=True)
        print(f"Signed app: {directory / 'BookVault.app'}")
        return
    archive = directory / "BookVault.xcarchive"
    subprocess.run([*args, "-archivePath", archive], check=True)
    publish_link(LATEST_ARCHIVE, archive)
    print(f"Archive: {archive}", flush=True)
    return archive


def export(archive):
    archive = archive.resolve()
    if not (archive / "Info.plist").is_file():
        sys.exit(f"Archive missing at {archive}. Run npm run ios:archive or supply an .xcarchive path.")
    properties = plistlib.loads((archive / "Info.plist").read_bytes())["ApplicationProperties"]
    app = archive / "Products" / properties["ApplicationPath"]
    profile = plistlib.loads(subprocess.check_output([
        "security", "cms", "-D", "-i", app / "embedded.mobileprovision",
    ]))
    with tempfile.TemporaryDirectory() as temp:
        # A renewed certificate can have the same display name. Xcode accepts the
        # leaf certificate fingerprint to select the exact identity for export.
        subprocess.run(["codesign", "-d", "--extract-certificates", app], cwd=temp, check=True)
        certificate = (Path(temp) / "codesign0").read_bytes()
        if certificate not in profile["DeveloperCertificates"]:
            sys.exit("The archive's signing certificate is missing from its embedded profile.")
        options = Path(temp) / "ExportOptions.plist"
        options.write_bytes(plistlib.dumps({
            "method": "release-testing",
            "destination": "export",
            "signingStyle": "manual",
            "teamID": properties["Team"],
            "signingCertificate": hashlib.sha1(certificate).hexdigest().upper(),
            "provisioningProfiles": {properties["CFBundleIdentifier"]: profile["UUID"]},
        }))
        directory = output_directory()
        subprocess.run([
            "xcodebuild", "-exportArchive", "-archivePath", archive,
            "-exportOptionsPlist", options, "-exportPath", directory,
        ], check=True)
    ipa = directory / "BookVault.ipa"
    if not ipa.is_file():
        sys.exit(f"Missing exported IPA at {ipa}")
    publish_link(LATEST_IPA, ipa)
    print(f"Signed IPA: {ipa}\nLatest export: {LATEST_IPA}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("build")
    commands.add_parser("archive")
    commands.add_parser("distribute")
    commands.add_parser("export").add_argument("archive", nargs="?", type=Path, default=LATEST_ARCHIVE)
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    if args.action == "export":
        export(args.archive)
    elif args.action == "distribute":
        export(build("archive"))
    else:
        build(args.action)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
