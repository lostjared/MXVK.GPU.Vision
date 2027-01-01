# MXVK GPU Vision Flatpak

This manifest builds the current ACMX2 OpenGL and MXVK GPU Vision Vulkan backends without
CUDA. It includes the shared Qt interface, RtAudio support, MIDI support, the
`midi-map` utility, the `create_acmxvk_source_manifest` utility, and the
Vulkan-enabled `sd-server` executable from stable-diffusion.cpp. Select the
backend from the interface's Backend menu.

ACMX2 runtime assets are installed below `/app/share/acmx2`, including the
complete interface data set and tracked playlists. The separately maintained
ACMX2 shader collection is pinned and installed below
`/app/share/acmx2/shaders` as the default OpenGL library. MXVK GPU Vision resources,
test shaders, playlists, MIDI examples, models, and fonts are installed below
`/app/share/mxvk-vision`. Editable MXVK GPU Vision source libraries can be stored in the home
directory and built to SPIR-V from the interface with the packaged `glslc`.
Stable Diffusion models, LoRAs, and ESRGAN models are not included. Select
user-provided model files from the Stable Diffusion settings dialog; the
interface automatically uses the bundled `/app/bin/sd-server` executable.

The x86_64 package builds OpenCV 4.12.0 with Intel IPP 2022.1.0 and the OpenCV
IPP integration wrappers. OpenCV selects supported CPU paths at runtime,
including SSE4, AVX, AVX2/FMA, and AVX-512. This improves CPU image-processing
performance without changing the package into a CUDA build.

Build the bundle from the [main branch](https://github.com/lostjared/MXVK.GPU.Vision). The new Flatpak ID has its own settings and data directories. Keep the previous installation until you have exported your projects and copied any local presets.

The OpenCV module explicitly enables `WITH_IPP` and grants network access only
to that module's build sandbox because OpenCV downloads its pinned IPP archive
during configuration. A clean build therefore needs access to GitHub and
`raw.githubusercontent.com` in addition to Flathub.

All builder state, temporary files, the OSTree repository, and the final bundle
stay below this `flatpak/` directory.

```bash
chmod +x flatpak/build-flatpak.sh
./flatpak/build-flatpak.sh
```

Install and run the resulting bundle with:

```bash
flatpak install --user flatpak/MXVK.GPU.Vision.flatpak
flatpak run io.github.lostjared.MXVK.GPU.Vision
```

The command-line programs can also be invoked directly:

```bash
flatpak run --command=acmx2 io.github.lostjared.MXVK.GPU.Vision --help
flatpak run --command=mxvk-vision io.github.lostjared.MXVK.GPU.Vision --help
flatpak run --command=create_acmxvk_source_manifest \
    io.github.lostjared.MXVK.GPU.Vision --help
flatpak run --command=midi-map io.github.lostjared.MXVK.GPU.Vision
flatpak run --command=sd-server io.github.lostjared.MXVK.GPU.Vision --help
```

The Flatpak exposes the host GPU through the standard Flatpak graphics-driver
extensions. CUDA remains disabled for portability; MXVK GPU Vision uses the Vulkan
driver made available by the runtime. The bundled sd-server uses that same
Vulkan path. It is distributed under the MIT License; its license text is
installed at `/app/share/licenses/mxvk-vision/stable-diffusion.cpp-MIT.txt`.
