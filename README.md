# MXVK GPU Vision

[![License: BSD 2-Clause](https://img.shields.io/badge/License-BSD_2--Clause-orange.svg)](LICENSE)
[![Language: C++20](https://img.shields.io/badge/Language-C%2B%2B20-blue.svg)](https://isocpp.org/)
[![Backends: OpenGL + Vulkan](https://img.shields.io/badge/Backends-OpenGL%20%2B%20Vulkan-8a2be2.svg)](#rendering-backends)

**MXVK GPU Vision** is an open-source, real-time, GPU-accelerated visual
processing application powered by Vulkan. Transform a still image, a video
file, or a live camera feed with creative effects. Combine programmable
fragment and compute shaders, adjust their parameters live, and export
the result as video or an image sequence.

Use **`mxvk-gpu`** to edit shaders, arrange a timeline, and control effects
with audio or MIDI. Use **`mxvk-vision`** for playback, batch processing, and
headless rendering. Extend the application with GLSL shaders, custom uniforms,
and [portable effect packs](MXVK.GPU.Vision/EFFECT_PACK_FORMAT.md).

[![MXVK GPU Vision timeline with a sunset in the source monitor, four clips, audio waveforms, and an effect strength curve](screenshots/timeline.png)](screenshots/timeline.png)

[Screenshots](#screenshots) ·
[Source repository](https://github.com/lostjared/MXVK.GPU.Vision) ·
[Build instructions](#build-overview) ·
[Command-line guide](MXVK.GPU.Vision/README.md) ·
[Controls](MXVK.GPU.Vision/Controls.md)

## Photosensitivity Mitigation

MXVK GPU Vision includes an optional built-in **Photosensitivity Mitigation** stage for visually intense shader chains.

The mitigation shader runs as the final compute pass after the user's selected effects. It is designed to reduce some characteristics that may make highly animated or psychedelic visuals uncomfortable for photosensitive viewers while preserving as much of the original artwork as possible.

The pass can selectively reduce:

- extreme brightness and bright highlights
- large luminance differences introduced by effects
- excessive local contrast
- dense, high-frequency visual patterns
- strongly saturated red regions
- some of the harsher visual intensity produced by complex effect chains

Rather than simply dimming or desaturating the entire image, the shader compares the processed result with the current unmodified source frame and applies stronger mitigation where the effect chain has introduced unusually intense changes.

### Optional Final Processing

Photosensitivity Mitigation is completely optional.

With mitigation disabled, MXVK GPU Vision uses the normal shader pipeline without modification:

```text
Input
  -> User Effect Chain
  -> Output
```

With mitigation enabled:

```text
Input
  -> User Effect Chain
  -> Photosensitivity Mitigation
  -> Output
```

The mitigation pass always runs after the final user-selected effect, so existing shaders and effect chains do not need to be modified.

### Adjustable Strength

The mitigation strength can be adjusted from `0.0` to `1.0`.

```text
0.0   No mitigation
0.45  Recommended starting point
1.0   Strongest mitigation
```

A value around `0.45` provides a useful starting point for many visually intense effects while still preserving color, detail, and motion.

The setting is persisted by the Qt interface and can be changed while MXVK GPU Vision is running.

With the MXVK GPU Vision backend selected, use **Playback > Photosensitivity Mitigation**
to toggle the pass and **Playback > Photosensitivity Mitigation Strength...** to
set its strength. For a terminal or headless run, add
`--photosensitivity-mitigation` and optionally
`--photosensitivity-mitigation-strength 0.45`. The strength option accepts a
value from `0` to `1` and does not enable the pass by itself.

### Headless Rendering

Photosensitivity Mitigation is also available through the MXVK GPU Vision command-line/headless rendering path.

This makes it possible to use the same final processing stage for:

- interactive playback
- recorded output
- PNG rendering
- headless rendering
- scripted or automated batch processing

The feature is therefore not dependent on the Qt interface.

### SDR and HDR Support

Both SDR and HDR shader variants are included.

The built-in mitigation shader supports:

- `rgba8` SDR output
- `rgba16f` HDR output

The appropriate shader is compiled, installed, and loaded through the existing MXVK GPU Vision built-in shader system.

### Original Frame Reference

The mitigation stage receives both:

```text
samp          = processed output from the user's effect chain
originalFrame = current unmodified source frame
```

`originalFrame` is the clean source image for the current frame. It is not a previous-frame history buffer.

This allows the mitigation shader to estimate how much additional brightness, contrast, color intensity, and pattern complexity were introduced by the selected effects.

### Sharing Intense Visuals

For videos containing intense flashing, rapidly changing patterns, strong contrast, or other potentially uncomfortable visual effects, I also recommend using a visible photosensitivity warning before playback.

For MXVK GPU Vision encoded video, enable **Prepend 4-second photosensitivity warning**
in the Qt **Settings** dialog's output section, or add
`--photosensitivity-warning` to a command that also uses `--output`. The
recording starts with a black card containing white warning text for four
seconds, followed by a half-second fade into the processed video. The
four-second card is added to encoded video, not PNG output. Its duration is
added to the recording; source, file, or live audio is delayed to follow it.

Authors can mark a Vulkan shader library or effect pack with
`"intense_flashing": true` in `library.json` or `effect.json`. This metadata
describes the content; it does not turn on the warning card or mitigation.

Photosensitivity Mitigation is intended as an additional tool for artists who want to reduce visual intensity before publishing their work.

> **Important:** Photosensitivity Mitigation reduces some potentially problematic visual characteristics, but it does not guarantee that an image or video is safe for every photosensitive viewer. It should be treated as a mitigation tool, not a safety certification.

## Current status

MXVK GPU Vision is usable on Linux, macOS, and Windows, with feature availability depending
on the selected backend and build options. The portable shader paths do not
require NVIDIA hardware. CUDA filters, CUDA/Vulkan interop, and Deep Dream are
optional features for supported NVIDIA configurations.

The shared interface and Vulkan engine are at **3.0.0** and
ACMX2 is at **2.101.1**. MXVK GPU Vision's six-stage HDR port and all ten planned Effect
Pack implementation increments are complete. Effect Packs include pack-local
shader builds, live activation, saved controls, audio/MIDI mappings, optional
Deep Dream settings, and project import/export. The remaining Effect Pack work
is validation on native macOS and Windows builds and manual GPU, audio, MIDI,
and cross-machine transfer checks; see the [progress log](Effects.md#current-status).

- **ACMX2** is the mature OpenGL/libmx2 backend. It supports runtime GLSL,
  OpenGL fragment and compute chains, shader caching where the driver permits
  it, HDR video, headless processing, audio/MIDI, OpenCV DNN effects, and the
  optional acidcam-gpu CUDA filter library.
- **MXVK GPU Vision** is the modern Vulkan/MXVK backend. It supports mixed fragment and
  compute SPIR-V chains, incremental shader-library builds, live recompilation,
  HDR processing, surface-free headless rendering, Vulkan playlists and
  transitions, Windows named shared memory, and optional CUDA interop.
- **Deep Dream** is implemented in MXVK GPU Vision through CUDA LibTorch, with VGG16 and
  Inception V3 feature models, temporal feedback, octaves, random animation,
  channel targeting, and live interface control.
- **Stable Diffusion video** is an optional MXVK GPU Vision integration with a compatible
  [`stable-diffusion.cpp`](https://github.com/lostjared/stable-diffusion.cpp)
  `sd-server` from the project's maintained fork. It keeps the model loaded for
  img2img processing, supports preview and constant-frame-rate recording, and
  can use multiple weighted LoRA adapters. It also supports Vulkan compute
  upscale, server-side ESRGAN during image-to-image processing, or standalone
  ESRGAN upscale-only preprocessing before the shader chain, with a configurable
  neural working resolution.

OpenGL GLSL libraries for ACMX2 use a different uniform and descriptor ABI from
Vulkan source libraries compiled to SPIR-V. The interface keeps each backend's
executable, library, recent paths, and compatible controls separate.

## Rendering backends

| Backend | Graphics stack | Shader workflow | Best fit |
| --- | --- | --- | --- |
| [ACMX2](ACMX2/README.md) | OpenGL / libmx2 / SDL2 | Runtime GLSL fragment and compute shaders | Existing ACMX2 libraries, broad GPU compatibility, mature OpenGL workflows |
| [MXVK GPU Vision](MXVK.GPU.Vision/README.md) | Vulkan / MXVK / SDL3 | Source manifests compiled incrementally to SPIR-V | Modern fragment/compute pipelines, HDR, advanced headless work, Deep Dream, and Stable Diffusion |

Both engines share the same creative workflow through `mxvk-gpu`. Select
the renderer from the interface's **Backend** menu before choosing a library or
running a session.

## Major features

- Camera, video-file, and still-image inputs with configurable input and output
  resolution
- Fragment/compute multipass chains, named playlists, crossfades, shader
  randomization, and random autopilot
- MXVK GPU Vision [Effect Packs](MXVK.GPU.Vision/EFFECT_PACK_FORMAT.md): shareable curated shader
  setups with friendly controls, optional Dream settings, and live activation
- [MXVK GPU Vision projects](ACMX2/interface/README.md#acmxvk-projects): save and export
  portable `.acmxproj` folders with media, shader resources, and effect packs
- Built-in shader editor with diagnostics, live preview/reload, Find in Files,
  snippets, and custom-uniform controls
- Texture history, FFT and spectrum history, audio-reactive time, live or
  source-file audio, recording, and MIDI mapping
- Software and hardware FFmpeg encoding through the repository-local
  [MXWrite](MXWrite/README.md), including CRF/CQ or bitrate control, constant
  frame rate, editing-compatible PTS fill, source-audio muxing, and HDR Main10
- PNG, WebP, TIFF, and raw snapshots according to enabled dependencies
- Optional OpenCV DNN, acidcam-gpu CUDA filters, Deep Dream, and Stable
  Diffusion processing
- Qt settings that persist independently where backend behavior differs

See each backend README for its complete option list, requirements, platform
notes, shader ABI, examples, and current limitations.

## Screenshots

The timeline above combines four clips with crossfades. The turquoise curve
below the audio track controls how strongly each clip's effects come through.
Select any screenshot to open it at full size.

| Shader previews | Effect mask |
| --- | --- |
| [![Six shader previews including the original sunset, a cyanotype, and two mandalas](screenshots/shader-browser.png)](screenshots/shader-browser.png) | [![A feathered elliptical mask around the setting sun](screenshots/effect-mask.png)](screenshots/effect-mask.png) |
| Compare six passes on the same source frame before adding one to the chain. | Draw a mask around the sun and feather its edges to blend the effect into the sky. |

| Shader library | GLSL editor |
| --- | --- |
| [![Main window listing fragment and compute shaders with their build status](screenshots/shader-library.png)](screenshots/shader-library.png) | [![Mandala Lotus compute shader with syntax highlighting and four custom uniform sliders](screenshots/shader-editor.png)](screenshots/shader-editor.png) |
| Check which shaders are up to date and which features the current build supports. | Edit the [Mandala Lotus shader](MXVK.GPU.Vision/shaders/mandala_lotus.comp) and adjust its symmetry, scale, speed, and color. |

These captures use a demo library that combines [bundled shaders](MXVK.GPU.Vision/shaders/)
with custom effects. See [Optional acceleration and AI](#optional-acceleration-and-ai)
for the GPU filter and Deep Dream controls.

## Repository layout

| Path | Purpose |
| --- | --- |
| `ACMX2/` | OpenGL engine, its backend documentation, runtime assets, shader packs, and models |
| `MXVK.GPU.Vision/` | Vulkan engine, SPIR-V build workflow, AI integrations, and Vulkan backend documentation |
| `MXVK.GPU.Vision/interface/` | Build mxvk-gpu and the MIDI-map utility from the legacy Qt sources in `ACMX2/interface/` |
| `acidcam-gpu/` | Optional CUDA filter library and command-line filter utility |
| `MXWrite/` | Repository-local FFmpeg video writer used by both engines |
| `models/` and `MXVK.GPU.Vision/shaders/` | Shared model configurations and example GLSL assets |
| [`screenshots/`](screenshots/) | Full-resolution screenshots of the MXVK GPU Vision interface |
| `flatpak/` | Linux Flatpak manifest, patches, and packaging scripts |
| `build-script/`, `scripts/`, and `podman/` | Dependency, build, export, and container helpers |

Generated build trees, `.acmxvk-build` shader outputs, compiler databases,
logs, packaged binaries, and model downloads should remain outside commits.

## Build overview

Clone [MXVK.GPU.Vision](https://github.com/lostjared/MXVK.GPU.Vision)
and install the [dependencies](DEPENDENCIES.md), including
[MXVK](https://github.com/lostjared/MXVK), Qt and FFmpeg. See the
[Vulkan build guide](MXVK.GPU.Vision/README.md#build) for platform options.
For Windows, see the PowerShell instructions below.

```bash
git clone https://github.com/lostjared/MXVK.GPU.Vision.git
cd MXVK.GPU.Vision
prefix="$PWD/build/install"
cmake -S MXVK.GPU.Vision -B build/mxvk-vision -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix"
cmake --build build/mxvk-vision --parallel
cmake --install build/mxvk-vision
cmake -S MXVK.GPU.Vision/interface -B build/interface -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix"
cmake --build build/interface --parallel
cmake --install build/interface
"$prefix/bin/mxvk-vision" --help
"$prefix/bin/mxvk-gpu"
```

The two executables share a prefix so the launcher can find the renderer
and its resources in `share/mxvk-vision`. Add `-DBUILD_MIDI_MAP=ON` to the
interface configuration to build the Qt 6 and RtMidi companion. The optional
[ACMX2 engine](ACMX2/README.md#building) provides OpenGL compatibility.

### macOS app bundle

Build the project with Homebrew and Xcode command-line tools, then package the
installed files with Python 3.10 or newer:

```bash
./build-project-macos-cmake.sh
python3 bundle-macos.py
open 'build/MXVK GPU Vision.app'
```

The app launches `mxvk-gpu` and includes the `mxvk-vision` CLI, the ACMX2
backend, Qt, MoltenVK, FFmpeg, `glslc`, and the installed resources. The
packager signs the app ad hoc with `codesign --sign -`. Use `--prefix` for a
custom install directory and `--output` to choose a different `.app` path.

### Upgrading

The launcher reads existing Qt preferences, including the selected backend.
New sessions default to Vulkan. If you moved a shader library or installed
the renderer elsewhere, update its path in Properties. Existing
`.acmxproj` projects, presets, MIDI maps, timeline files, and shader caches
retain their original formats. Keep the backend ID `"acmxvk"` in Vulkan
manifests. Use `MXVK_VISION_PATH` for a custom resource root and
`MXVK_VISION_SHADER_PATH` for a compiled shader library. Existing `ACMXVK_PATH` and
`ACMXVK_SHADER_PATH` values remain available as fallbacks.

### Headless MXVK GPU Vision rendering

MXVK GPU Vision can render an input video without opening an SDL window. Supply an
encoded output and use `--headless` (or its `--silent` alias):

```bash
./build/mxvk-vision/mxvk-vision \
    --headless --input input.mp4 --output rendered.mp4 \
    --shaders /path/to/spv-library --shader-file effect.frag.spv \
    --constant-frame-rate --no-drop
```

For a looping batch render, add an explicit duration. This gives the job a
defined completion point and lets MXVK GPU Vision report an accurate percentage and
estimated remaining render time across every source loop:

```bash
./build/mxvk-vision/mxvk-vision \
    --headless --input short-clip.mp4 --output repeated.mp4 \
    --shaders /path/to/spv-library --shader-file effect.frag.spv \
    --repeat --duration 60 --constant-frame-rate --no-drop
```

Headless mode intentionally ignores `--interface-shm`; the Qt interface cannot
replace shader, playback, or render settings while an offline render is in
progress. See the [MXVK GPU Vision headless guide](MXVK.GPU.Vision/README.md#headless-terminal-processing)
for source-audio, HDR, Deep Dream, and Stable Diffusion combinations.

### MXWrite Python module

MXWrite’s optional nanobind module can be installed directly from this checkout
after FFmpeg development packages and a C++ toolchain are available:

```bash
python3 -m pip install ./MXWrite
python3 -c "import mxwrite_ext; print(len(mxwrite_ext.available_video_encoders()))"
```

The package builds the local CMake project with scikit-build-core and installs
NumPy for host RGBA frame input. Run
`MXWrite/examples/python_example.py` after installation for a self-checking
encode example, including an `--explicit-pts` timestamp mode.

### Complete project helpers

`build-project-pcons.py` builds libmx2, MXVK, ACMX2, MXVK GPU Vision, and the Qt
interface into a local prefix without installing system packages. Dependencies
must already be available through `PATH` and `pkg-config`.

```bash
python3 build-project-pcons.py --jobs 4
```

The script clones missing libmx2 and MXVK checkouts beside this repository and
prints the final `PATH` export. Use `--help` to select existing dependency
sources, a build directory, an install prefix, or optional components. The
Pcons also supports MXVK GPU Vision Stable Diffusion with `--stable-diffusion`, and
Linux CUDA LibTorch Deep Dream with `--deep-dream`. Use `--help` for the
`--torch-prefix` and `--cuda-prefix` overrides; the MXVK GPU Vision Pcons section lists
the required packages and runtime dependencies.

On macOS, `build-project-macos-cmake.sh` installs the required Homebrew
dependencies, builds libmx2 and MXVK, configures MXVK GPU Vision with MoltenVK, then
builds both engines and the interface into a local prefix:

```bash
./build-project-macos-cmake.sh
```

`build-project-macos-pcons.py` is available for the corresponding Pcons build.

### Windows with MSVC and vcpkg

Run [build-project-windows.ps1](build-project-windows.ps1) from an **x64
Visual Studio Developer PowerShell**. It configures and builds both engines,
the Qt launcher, and MIDI Map in Release mode with Ninja. It stages the
executables, vcpkg runtime DLLs, Qt plugins, and data under
`build\windows\install`. Audio, MIDI, WebP, and TIFF are enabled.

1. Install the MSVC C++ tools, Windows SDK, CMake 3.24 or newer, Ninja,
   and Vulkan SDK 1.4 with `glslc` on `PATH`.
2. Use a classic vcpkg tree with the `x64-windows` triplet. The main ports
   are `ffmpeg`, `pkgconf`, `opencv4`, `glm`, `jsoncpp`, `libpng`, `zlib`,
   `sdl2`, `sdl2-image`, `sdl2-ttf`, `sdl2-mixer`, `sdl3`, `sdl3-ttf`,
   `sdl3-mixer`, `rtaudio`, `rtmidi`, `libwebp`, `tiff`, and
   `qtbase[windeployqt]`. For `-Dnn`, include `opencv4[dnn]` and `yaml-cpp`.
3. Install [libmx2](https://github.com/lostjared/libmx2) with OpenGL and
   [MXVK](https://github.com/lostjared/MXVK) with the
   [required HDR APIs](MXVK.GPU.Vision/README.md#build) into the same dependency
   prefix using that toolchain. The engines build this repository's MXWrite.

```powershell
.\build-project-windows.ps1 -VcpkgRoot C:\vcpkg -DependencyPrefix "$HOME\mxvk-install"
.\build\windows\install\bin\mxvk-gpu.exe
```

For CUDA filters, install the NVIDIA CUDA Toolkit, use CUDA-enabled MXVK
and OpenCV with the `contrib` and `cuda` features, and add `-Cuda`. Keep
the CUDA runtime and any cuDNN DLLs required by your OpenCV build on `PATH`.
With `-Cuda`, the script builds the local acidcam-gpu library first. It targets the detected
GPU unless you supply `-CudaArchitectures`. For example, to build with CUDA
and OpenCV DNN using the default dependency prefix above, run

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\build-project-windows.ps1 -VcpkgRoot C:\vcpkg -Cuda -Dnn
```

For **MXVK GPU Vision Deep Dream**, add `-DeepDream` to the build command. This needs
CUDA-enabled LibTorch and OpenCV with `cudaarithm` and `cudawarping`. The
script looks for LibTorch in vcpkg's `installed\x64-windows-libtorch-release`
and then `installed\x64-windows`. Use `-TorchPrefix` to specify a different
vcpkg triplet directory containing `share\torch\TorchConfig.cmake` and
`bin\torch_cuda.dll`. Keep the CUDA toolkit runtime directories on `PATH`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\build-project-windows.ps1 -VcpkgRoot C:\vcpkg -Cuda -Dnn -DeepDream
.\build\windows\install\bin\mxvk-vision.exe --check-deep-dream
```

The probe reports CUDA device and autograd support. Add `--dream-model`
followed by a trusted [exported VGG16 or Inception V3 model](MXVK.GPU.Vision/README.md#deep-dream-support)
to test gradient ascent. In the launcher, select **Backend > MXVK GPU Vision** and
**Session > Deep Dream Settings** to choose the model. Deep Dream uses
CUDA independently of the optional `-Cuda` filters and `-Dnn` effects.

Use a fresh `-BuildRoot` when switching toolchains or dependency prefixes.
For individual backend builds, see the [ACMX2 MSYS2 guide](ACMX2/README.md#windows-msys2-ucrt64)
and [MXVK GPU Vision MSVC guide](MXVK.GPU.Vision/README.md#windows-msvc-and-vcpkg).

## Optional acceleration and AI

The normal OpenGL and Vulkan shader workflows work without CUDA. Enable only
the components needed by the target system:

| Component | Build option | Main requirements |
| --- | --- | --- |
| acidcam-gpu filters | `-DWITH_CUDA=ON` | NVIDIA CUDA Toolkit and CUDA-enabled OpenCV |
| OpenCV DNN effects | `-DWITH_OPENCV_DNN=ON` | OpenCV DNN; ACMX2 additionally requires yaml-cpp |
| Deep Dream (MXVK GPU Vision) | `-DWITH_DEEP_DREAM=ON` | NVIDIA CUDA, CUDA-enabled LibTorch, and OpenCV CUDA modules |
| Stable Diffusion (MXVK GPU Vision) | `-DWITH_STABLE_DIFFUSION=ON` | libcurl and a compatible local `sd-server`; jsoncpp is an MXVK GPU Vision core dependency |
| Audio / MIDI | `-DAUDIO=ON`, `-DMIDI=ON` | RtAudio / RtMidi and the backend's media dependencies |

| GPU filters | Deep Dream |
| --- | --- |
| [![Five GPU filters in processing order from ContrastBoost to BloomGlow](screenshots/gpu-filters.png)](screenshots/gpu-filters.png) | [![Deep Dream settings for the Inception V3 Mixed_6c layer with three octaves and temporal feedback](screenshots/deep-dream.png)](screenshots/deep-dream.png) |
| Reorder filters and set how many frames the chain keeps in memory. | Choose a model layer and control how much of the previous frame carries over. |

For ACMX2, installing the CUDA Toolkit alone does not make a stock OpenCV build
CUDA-capable. Use a CUDA-enabled OpenCV build or configure `WITH_CUDA=OFF`.
MXVK GPU Vision's Deep Dream option is independent of the acidcam-gpu filter option.
MXVK GPU Vision can also inherit CUDA requirements from its installed MXVK package
with `WITH_CUDA=OFF`; use a non-CUDA MXVK build for a fully portable setup.
See the [dependency catalog](DEPENDENCIES.md) for backend-specific packages
and compile-time defaults.

## Downloads and documentation

- [Source and downloads](https://github.com/lostjared/MXVK.GPU.Vision/releases)
- [Linux Flatpak build](flatpak/README.md)
- [Windows build](build-project-windows.ps1)
- [Default Vulkan shader library](https://github.com/lostjared/shaders)
- [ACMX2 backend guide](ACMX2/README.md)
- [MXVK GPU Vision backend guide](MXVK.GPU.Vision/README.md)
- [Qt interface guide](ACMX2/interface/README.md)
- [MXWrite guide](MXWrite/README.md)

Regenerate the legacy ACMX2 Doxygen documentation with:

```bash
cd ACMX2
./build-docs.sh
```

## License

MXVK GPU Vision uses the [BSD 2-Clause License](LICENSE). The [Qt interface and midi-map](ACMX2/interface/LICENSE)
use GPLv3. The [MIT model license](models/README.md#license) covers only the
Git-tracked `.onnx` files in the [manifest](licenses/project/models.sha256).
See [licenses and notices](licenses/README.md) for dependencies, fonts, shader
packs, and SDK terms.
