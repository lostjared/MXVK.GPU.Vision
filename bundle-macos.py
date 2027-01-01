#!/usr/bin/env python3
"""Package a macOS install of MXVK GPU Vision and sign it ad hoc."""

import argparse
import json
import os
import plistlib
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent
APP_ID = "io.github.lostjared.MXVK.GPU.Vision"
APP_NAME = "MXVK GPU Vision"
EXECUTABLE = "mxvk-gpu"
SYSTEM_PREFIXES = ("/usr/lib/", "/System/Library/")
DEPENDENCY_COMMANDS = {
    "LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB", "LC_REEXPORT_DYLIB",
    "LC_LOAD_UPWARD_DYLIB", "LC_LAZY_LOAD_DYLIB",
}


def run(*command, capture=False):
    return subprocess.run(command, check=True, text=True, stdout=subprocess.PIPE if capture else None).stdout


def required(path):
    if not path.is_file():
        raise ValueError(f"Required file is missing: {path}")
    return path


def brew_prefix(formula=None):
    return Path(run("brew", "--prefix", *([formula] if formula else []), capture=True).strip())


def tool(name, prefix):
    path = prefix / "bin" / name
    if path.is_file():
        return path
    found = shutil.which(name)
    if found:
        return Path(found)
    raise ValueError(f"Could not find {name} in {prefix / 'bin'} or PATH")


def copy_file(source, destination):
    source, destination = Path(source), Path(destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, destination)
    destination.chmod(stat.S_IMODE(source.stat().st_mode) | stat.S_IWUSR)


@dataclass(frozen=True)
class MachO:
    dependencies: tuple
    rpaths: tuple
    identifier: str | None
    minimum_os: tuple


@lru_cache(maxsize=None)
def inspect(binary):
    dependencies = []
    rpaths = []
    identifier = None
    minimum_os = (0,)
    for block in run("otool", "-arch", "all", "-l", binary, capture=True).split("Load command ")[1:]:
        command = re.search(r"^\s*cmd (LC_\w+)$", block, re.MULTILINE)
        if not command:
            continue
        kind = command[1]
        field = re.search(r"^\s*(?:name|path) (.+) \(offset \d+\)$", block, re.MULTILINE)
        if field and kind in DEPENDENCY_COMMANDS:
            dependencies.append(field[1])
        elif field and kind == "LC_RPATH":
            rpaths.append(field[1])
        elif field and kind == "LC_ID_DYLIB":
            if identifier and identifier != field[1]:
                raise ValueError(f"Conflicting install names across architectures: {binary}")
            identifier = field[1]
        elif kind in {"LC_BUILD_VERSION", "LC_VERSION_MIN_MACOSX"}:
            version = re.search(r"^\s*(?:minos|version) ([\d.]+)$", block, re.MULTILINE)
            if version:
                minimum_os = max(minimum_os, tuple(map(int, version[1].split("."))))
    return MachO(tuple(dict.fromkeys(dependencies)), tuple(dict.fromkeys(rpaths)), identifier, minimum_os)


def expand(path, loader, executable):
    if path.startswith("@loader_path/"):
        return loader.parent / path.removeprefix("@loader_path/")
    if path.startswith("@executable_path/"):
        return executable.parent / path.removeprefix("@executable_path/")
    return Path(path)


class BundleLibraries:
    def __init__(self, contents, prefix, search_paths, architectures):
        self.contents = contents
        self.frameworks = contents / "Frameworks"
        self.prefix = prefix
        self.search_paths = search_paths
        self.architectures = architectures
        self.binaries = {}
        self.minimum_os = (0,)

    def library_destination(self, source, identifier):
        framework = next((parent for parent in source.parents if parent.suffix == ".framework"), None)
        if framework:
            bundle = self.frameworks / framework.name
            relative = source.relative_to(framework)
            version = relative.parent
            resources = framework / version / "Resources"
            if not (bundle / version).exists():
                (bundle / version).mkdir(parents=True)
                shutil.copytree(resources, bundle / version / "Resources", copy_function=copy_file)
                (bundle / "Versions" / "Current").symlink_to(version.name)
                (bundle / source.name).symlink_to(Path("Versions/Current") / source.name)
                (bundle / "Resources").symlink_to("Versions/Current/Resources")
            return bundle / relative
        return self.frameworks / Path(identifier or source.name).name

    def add(self, source, destination=None, executable=None, inherited_rpaths=()):
        source = source.resolve(strict=True)
        info = inspect(source)
        if destination is None:
            destination = self.library_destination(source, info.identifier)
        previous = self.binaries.get(destination)
        if previous:
            if previous != source:
                raise ValueError(f"Two libraries would occupy {destination.name}: {previous} and {source}")
            return destination

        architectures = set(run("lipo", "-archs", source, capture=True).split())
        if not self.architectures <= architectures:
            raise ValueError(f"{source} is missing architectures: {', '.join(sorted(self.architectures - architectures))}")
        self.binaries[destination] = source
        self.minimum_os = max(self.minimum_os, info.minimum_os)
        copy_file(source, destination)
        executable = executable or source
        rpaths = tuple(expand(path, source, executable) for path in info.rpaths) + inherited_rpaths
        changes = []
        for name in info.dependencies:
            if name.startswith(SYSTEM_PREFIXES):
                continue
            if name.startswith("@rpath/"):
                tail = name.removeprefix("@rpath/")
                # Prefer the freshly installed project libraries on Macs that have another libmx.
                local = (self.prefix / "lib",) if source.is_relative_to(self.prefix) else ()
                candidates = [path / tail for path in (*local, *rpaths, *self.search_paths)]
            else:
                target = expand(name, source, executable)
                candidates = [target] if target.is_absolute() else [path / target for path in (source.parent, *self.search_paths)]
            dependency = next((path for path in candidates if path.is_file()), None)
            if dependency is None:
                raise ValueError(f"Cannot resolve {name} required by {source}")
            deployed = self.add(dependency, executable=executable, inherited_rpaths=rpaths)
            relative = "@loader_path/" + os.path.relpath(deployed, destination.parent)
            if relative != name:
                changes.extend(("-change", name, relative))

        for path in info.rpaths:
            changes.extend(("-delete_rpath", path))
        if info.identifier and destination.is_relative_to(self.frameworks):
            changes.extend(("-id", "@rpath/" + destination.relative_to(self.frameworks).as_posix()))
        if changes:
            run("install_name_tool", *changes, destination)
        return destination

    def verify_local_links(self):
        for binary in self.binaries:
            info = inspect(binary)
            if info.rpaths:
                raise ValueError(f"Unexpected runtime search path in {binary}: {info.rpaths}")
            for name in info.dependencies:
                if name.startswith(SYSTEM_PREFIXES):
                    continue
                target = expand(name, binary, binary).resolve()
                if not name.startswith("@loader_path/") or not target.is_relative_to(self.contents) or not target.is_file():
                    raise ValueError(f"Dependency {name} in {binary} points outside the bundle")

    def sign(self, app):
        flags = ("codesign", "--force", "--sign", "-", "--timestamp=none")
        for binary in self.binaries:
            if binary != self.contents / "MacOS" / EXECUTABLE and not any(
                parent.suffix == ".framework" for parent in binary.parents
            ):
                run(*flags, binary)
        for framework in sorted(self.frameworks.glob("*.framework")):
            run(*flags, framework)
        run(*flags, app)
        run("codesign", "--verify", "--deep", "--strict", app)


def make_icon(resources):
    source = required(ROOT / "flatpak" / f"{APP_ID}.png")
    run("sips", "-s", "format", "icns", source, "--out", resources / "Vision.icns", capture=True)


def write_info(contents, minimum_os):
    header = (ROOT / "MXVK.GPU.Vision/version_info.hpp").read_text()
    version = re.search(r'^#define ACMXVK_VERSION_INFO "([^"]+)"', header, re.MULTILINE)
    if not version:
        raise ValueError("Could not read the app version from version_info.hpp")
    plist = {
        "CFBundleExecutable": EXECUTABLE,
        "CFBundleIdentifier": APP_ID,
        "CFBundleName": APP_NAME,
        "CFBundleDisplayName": APP_NAME,
        "CFBundlePackageType": "APPL",
        "CFBundleIconFile": "Vision.icns",
        "CFBundleShortVersionString": version[1],
        "CFBundleVersion": version[1],
        "LSMinimumSystemVersion": ".".join(map(str, minimum_os)),
        "NSCameraUsageDescription": "MXVK GPU Vision uses the camera as a live video source.",
        "NSMicrophoneUsageDescription": "MXVK GPU Vision uses audio input for recording and reactive effects.",
        "NSHighResolutionCapable": True,
    }
    with (contents / "Info.plist").open("wb") as stream:
        plistlib.dump(plist, stream)


def build_app(app, prefix, qt_prefix, molten_prefix):
    contents = (app / "Contents").resolve()
    macos = contents / "MacOS"
    resources = contents / "Resources"
    plugins = contents / "PlugIns"
    resources.mkdir(parents=True)

    installed = prefix / "bin"
    launcher = required(installed / EXECUTABLE)
    qtpaths = tool("qtpaths", qt_prefix)
    qt_plugins = Path(run(qtpaths, "--query", "QT_INSTALL_PLUGINS", capture=True).strip())
    qt_libraries = Path(run(qtpaths, "--query", "QT_INSTALL_LIBS", capture=True).strip())
    brew = brew_prefix()
    architectures = set(run("lipo", "-archs", launcher, capture=True).split())
    libraries = BundleLibraries(contents, prefix, (qt_libraries, brew / "lib"), architectures)

    print("Copying executables, Qt plugins, and their linked libraries...", flush=True)
    for name in (EXECUTABLE, "mxvk-vision", "acmx2", "create_acmxvk_source_manifest", "audio_transfer"):
        libraries.add(required(installed / name), macos / name)
    if (installed / "midi-map").is_file():
        libraries.add(installed / "midi-map", macos / "midi-map")
    for name in ("ffmpeg", "ffprobe", "glslc"):
        libraries.add(tool(name, brew), macos / name)

    required(qt_plugins / "platforms/libqcocoa.dylib")
    for plugin in sorted(
        list((qt_plugins / "platforms").glob("libq*.dylib"))
        + list((qt_plugins / "styles").glob("*.dylib"))
        + list((qt_plugins / "imageformats").glob("*.dylib"))
        + list((qt_plugins / "iconengines").glob("*.dylib"))
        + [qt_plugins / group / filename for group, filename in (
            ("tls", "libqsecuretransportbackend.dylib"),
            ("networkinformation", "libqapplenetworkinformation.dylib"),
        ) if (qt_plugins / group / filename).is_file()]
    ):
        libraries.add(plugin, plugins / plugin.relative_to(qt_plugins), executable=launcher)
    (resources / "qt.conf").write_text("[Paths]\nPrefix = .\nPlugins = PlugIns\n", encoding="utf-8")

    # These libraries are also opened dynamically, so the link graph alone is insufficient.
    loader = libraries.add(required(brew_prefix("vulkan-loader") / "lib/libvulkan.1.dylib"))
    (libraries.frameworks / "libvulkan.dylib").symlink_to(loader.name)
    sdl = libraries.add(required(brew_prefix("sdl3") / "lib/libSDL3.0.dylib"))
    # Homebrew's SDL2 compatibility library opens SDL3 by this name at startup.
    (libraries.frameworks / "libSDL3.dylib").symlink_to(sdl.name)
    molten = libraries.add(required(molten_prefix / "lib/libMoltenVK.dylib"))
    manifest = required(molten_prefix / "etc/vulkan/icd.d/MoltenVK_icd.json")
    icd = resources / "vulkan/icd.d/MoltenVK_icd.json"
    icd.parent.mkdir(parents=True)
    data = json.loads(manifest.read_text())
    data["ICD"]["library_path"] = os.path.relpath(molten, icd.parent)
    icd.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

    for name in ("mxvk-vision", "acmx2", "mxvk"):
        source = prefix / "share" / name
        if not source.is_dir():
            raise ValueError(f"Required resource directory is missing: {source}")
        shutil.copytree(source, resources / name, copy_function=copy_file)
    shutil.copytree(ROOT / "licenses", resources / "licenses", copy_function=copy_file)
    shutil.copyfile(ROOT / "LICENSE", resources / "licenses/MXVK-GPU-Vision.txt")
    make_icon(resources)
    write_info(contents, libraries.minimum_os)
    libraries.verify_local_links()
    print("Signing the bundled code and verifying the app...", flush=True)
    run("xattr", "-cr", app)
    libraries.sign(app)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    default_prefix = os.environ.get("MXVK_VISION_MACOS_INSTALL_PREFIX") or os.environ.get(
        "ACMX_MACOS_INSTALL_PREFIX", ROOT / "build/macos-prefix"
    )
    parser.add_argument("--prefix", type=Path, default=Path(default_prefix), help="install prefix of the macOS build")
    parser.add_argument("--output", type=Path, default=ROOT / "build" / f"{APP_NAME}.app")
    parser.add_argument("--qt-prefix", type=Path, help="Qt installation prefix (default: Homebrew qt)")
    parser.add_argument("--moltenvk-prefix", type=Path, help="MoltenVK installation prefix (default: Homebrew molten-vk)")
    args = parser.parse_args()
    if sys.platform != "darwin":
        parser.error("this script runs on macOS")
    output = args.output.absolute()
    if output.suffix != ".app" or os.path.lexists(output):
        parser.error("--output must be an unused .app path")
    try:
        output.parent.mkdir(parents=True, exist_ok=True)
        # Sign before publishing so Finder cannot add metadata to the staged app.
        with tempfile.TemporaryDirectory(prefix="mxvk-bundle-", dir="/private/tmp") as temporary:
            staged = Path(temporary) / output.name
            build_app(staged, args.prefix.resolve(), args.qt_prefix or brew_prefix("qt"),
                      args.moltenvk_prefix or brew_prefix("molten-vk"))
            if staged.stat().st_dev == output.parent.stat().st_dev:
                staged.rename(output)
            else:
                with tempfile.TemporaryDirectory(prefix=".mxvk-bundle-", dir=output.parent) as destination:
                    copy = Path(destination) / output.name
                    run("ditto", "--norsrc", "--noextattr", staged, copy)
                    copy.rename(output)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"error: {error}\n")
    print(f"Created {output}")


if __name__ == "__main__":
    main()
