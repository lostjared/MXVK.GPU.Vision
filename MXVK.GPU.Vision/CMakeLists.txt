cmake_minimum_required(VERSION 3.20)

# Keep native Apple Silicon builds on arm64 unless the caller explicitly asks
# for another architecture or a universal binary.
if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin"
   AND CMAKE_HOST_SYSTEM_PROCESSOR MATCHES "^(arm64|aarch64)$"
   AND NOT DEFINED CMAKE_OSX_ARCHITECTURES)
    set(CMAKE_OSX_ARCHITECTURES arm64 CACHE STRING "macOS target architectures")
endif()

project(MXVK.GPU.Vision VERSION 3.0.0
    DESCRIPTION "MXVK GPU Vision real-time Vulkan image and video processing"
    HOMEPAGE_URL "https://github.com/lostjared/MXVK.GPU.Vision"
    LANGUAGES CXX)
if(WIN32)
    enable_language(RC)
endif()

if(APPLE)
    enable_language(OBJCXX)
    set(CMAKE_OBJCXX_STANDARD 20)
    set(CMAKE_OBJCXX_STANDARD_REQUIRED ON)
    set(CMAKE_OBJCXX_EXTENSIONS OFF)
endif()

include(GNUInstallDirs)
include(CTest)

option(VALIDATION "Enable Vulkan validation layers" OFF)
option(AUDIO "Enable RtAudio input and audio-reactive shader metrics" OFF)
option(MIDI "Enable RtMidi input support" OFF)
option(WEBP "Enable lossless WebP snapshots" OFF)
option(TIFF "Enable lossless TIFF snapshots" OFF)
option(WITH_CUDA "Enable acidcam-gpu CUDA filters" OFF)
option(WITH_OPENCV_DNN "Enable OpenCV DNN effects" OFF)
option(WITH_DEEP_DREAM "Enable CUDA LibTorch Deep Dream support" OFF)
option(WITH_STABLE_DIFFUSION
    "Enable stable-diffusion.cpp img2img video processing" OFF)
option(ACMXVK_USE_MOLTENVK "Enable MoltenVK portability support on Apple platforms" ${APPLE})

if(WITH_CUDA AND NOT APPLE)
    # MXVK GPU Vision links the CUDA separable-compilation static library exported by
    # acidcam-gpu. Enable the CUDA language so CMake can run the device-link
    # step for the final executable on MSVC and other native toolchains.
    enable_language(CUDA)
    set(CMAKE_CUDA_STANDARD 20)
    set(CMAKE_CUDA_STANDARD_REQUIRED ON)
endif()

set(ACMXVK_MXWRITE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../MXWrite" CACHE PATH
    "MXWrite source directory containing the MXVK GPU Vision encoder API"
)
option(ACMXVK_USE_BUNDLED_MXWRITE
    "Build the repository MXWrite source instead of using an installed package"
    ON
)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

# The installed MXVK export currently expects its dependency targets to have
# already been loaded by the consuming project.
if(NOT APPLE)
    find_package(CUDAToolkit QUIET)
endif()
find_package(Threads REQUIRED)
# Windows/vcpkg ships FFmpeg as a CMake find-module, while pkg-config is not
# normally available in a Visual Studio developer environment.  Keep the
# pkg-config path for Unix package managers, but use native CMake targets on
# Windows so optional features can be configured there as well.
if(WIN32)
    find_package(FFMPEG REQUIRED)
    find_package(PkgConfig REQUIRED)
    # FindFFMPEG is vcpkg's native entry point and makes its bundled pkgconf
    # executable available.  Give MXVK GPU Vision a private target so MXWrite's own
    # FFMPEG lookup cannot overwrite the component list (notably
    # libswresample, used by AUDIO).
    pkg_check_modules(ACMXVK_FFMPEG REQUIRED IMPORTED_TARGET
        libavcodec>=58.0.0
        libavformat>=58.0.0
        libavutil>=56.0.0
        libswscale>=5.0.0
        libswresample>=3.0.0
    )
    set(ACMXVK_FFMPEG_TARGET PkgConfig::ACMXVK_FFMPEG)
else()
    find_package(PkgConfig REQUIRED)
    pkg_check_modules(FFMPEG REQUIRED IMPORTED_TARGET
        libavcodec>=58.0.0
        libavformat>=58.0.0
        libavutil>=56.0.0
        libswscale>=5.0.0
        libswresample>=3.0.0
    )
    pkg_check_modules(AVCODEC REQUIRED IMPORTED_TARGET libavcodec>=58.0.0)
    pkg_check_modules(AVFORMAT REQUIRED IMPORTED_TARGET libavformat>=58.0.0)
    pkg_check_modules(AVUTIL REQUIRED IMPORTED_TARGET libavutil>=56.0.0)
    pkg_check_modules(SWSCALE REQUIRED IMPORTED_TARGET libswscale>=5.0.0)
    pkg_check_modules(SWRESAMPLE REQUIRED IMPORTED_TARGET libswresample>=3.0.0)
    set(ACMXVK_FFMPEG_TARGET PkgConfig::FFMPEG)
endif()
pkg_check_modules(ACMXVK_JSONCPP REQUIRED IMPORTED_TARGET jsoncpp)

if(ACMXVK_USE_BUNDLED_MXWRITE)
    if(NOT EXISTS "${ACMXVK_MXWRITE_SOURCE_DIR}/CMakeLists.txt")
        message(FATAL_ERROR
            "ACMXVK_USE_BUNDLED_MXWRITE is ON, but a compatible MXWrite source "
            "was not found. Set ACMXVK_MXWRITE_SOURCE_DIR to the MXVK/MXWrite "
            "directory, or set ACMXVK_USE_BUNDLED_MXWRITE=OFF."
        )
    endif()
    file(READ "${ACMXVK_MXWRITE_SOURCE_DIR}/mxwrite.hpp"
        ACMXVK_MXWRITE_HEADER_CONTENT
    )
    if(NOT ACMXVK_MXWRITE_HEADER_CONTENT MATCHES "get_bytes_written"
       OR NOT ACMXVK_MXWRITE_HEADER_CONTENT MATCHES "video_encoder_options"
       OR NOT ACMXVK_MXWRITE_HEADER_CONTENT MATCHES
           "write_hdr_rgba16_at_pts")
        message(FATAL_ERROR
            "${ACMXVK_MXWRITE_SOURCE_DIR}/mxwrite.hpp is older than the API "
            "required by MXVK GPU Vision HDR increment 5. Use the MXWrite source from "
            "the current MXVK."
        )
    endif()
    message(STATUS "Using MXWrite source: ${ACMXVK_MXWRITE_SOURCE_DIR}")
    add_subdirectory(
        "${ACMXVK_MXWRITE_SOURCE_DIR}"
        "${CMAKE_CURRENT_BINARY_DIR}/mxwrite"
        EXCLUDE_FROM_ALL
    )
    if(NOT TARGET mxwrite)
        message(FATAL_ERROR "The repository MXWrite source did not create target mxwrite")
    endif()
    if(NOT TARGET MXWrite::mxwrite)
        add_library(MXWrite::mxwrite ALIAS mxwrite)
    endif()
else()
    find_package(MXWrite CONFIG REQUIRED)
endif()
find_package(SDL3 CONFIG REQUIRED)
find_package(SDL3_ttf CONFIG REQUIRED)
find_package(Vulkan 1.4 REQUIRED)
find_package(PNG REQUIRED)
find_package(ZLIB REQUIRED)
find_package(glm CONFIG REQUIRED)
if(WITH_OPENCV_DNN)
    find_package(OpenCV REQUIRED COMPONENTS
        core
        imgproc
        imgcodecs
        highgui
        videoio
        dnn
    )
elseif(APPLE)
    find_package(OpenCV REQUIRED COMPONENTS core imgproc imgcodecs highgui videoio)
else()
    find_package(OpenCV REQUIRED)
endif()

if(WEBP)
    if(WIN32)
        find_package(WebP CONFIG REQUIRED)
        set(ACMXVK_WEBP_TARGET WebP::webp)
    else()
        pkg_check_modules(ACMXVK_WEBP REQUIRED IMPORTED_TARGET libwebp)
        set(ACMXVK_WEBP_TARGET PkgConfig::ACMXVK_WEBP)
    endif()
endif()
if(TIFF)
    if(WIN32)
        find_package(TIFF REQUIRED)
        set(ACMXVK_TIFF_TARGET TIFF::TIFF)
    else()
        pkg_check_modules(ACMXVK_TIFF REQUIRED IMPORTED_TARGET libtiff-4)
        set(ACMXVK_TIFF_TARGET PkgConfig::ACMXVK_TIFF)
    endif()
endif()

find_package(mxvk 0.34.1 CONFIG REQUIRED)
find_program(GLSLC_EXECUTABLE glslc REQUIRED)

get_target_property(ACMXVK_MXVK_INCLUDE_DIRECTORIES
    mxvk::mxvk INTERFACE_INCLUDE_DIRECTORIES)
set(ACMXVK_MXVK_HDR_INPUT_API OFF)
foreach(ACMXVK_MXVK_INCLUDE_DIRECTORY IN LISTS
        ACMXVK_MXVK_INCLUDE_DIRECTORIES)
    set(ACMXVK_MXVK_SPRITE_HEADER
        "${ACMXVK_MXVK_INCLUDE_DIRECTORY}/mxvk/mxvk_sprite.hpp")
    set(ACMXVK_MXVK_CAPTURE_HEADER
        "${ACMXVK_MXVK_INCLUDE_DIRECTORY}/mxvk/mxvk_ff_capture.hpp")
    set(ACMXVK_MXVK_WINDOW_HEADER
        "${ACMXVK_MXVK_INCLUDE_DIRECTORY}/mxvk/mxvk.hpp")
    set(ACMXVK_MXVK_MODEL_HEADER
        "${ACMXVK_MXVK_INCLUDE_DIRECTORY}/mxvk/mxvk_abstract_model.hpp")
    if(EXISTS "${ACMXVK_MXVK_SPRITE_HEADER}"
       AND EXISTS "${ACMXVK_MXVK_CAPTURE_HEADER}"
       AND EXISTS "${ACMXVK_MXVK_WINDOW_HEADER}"
       AND EXISTS "${ACMXVK_MXVK_MODEL_HEADER}")
        file(READ "${ACMXVK_MXVK_SPRITE_HEADER}"
            ACMXVK_MXVK_SPRITE_HEADER_CONTENT)
        file(READ "${ACMXVK_MXVK_CAPTURE_HEADER}"
            ACMXVK_MXVK_CAPTURE_HEADER_CONTENT)
        file(READ "${ACMXVK_MXVK_WINDOW_HEADER}"
            ACMXVK_MXVK_WINDOW_HEADER_CONTENT)
        file(READ "${ACMXVK_MXVK_MODEL_HEADER}"
            ACMXVK_MXVK_MODEL_HEADER_CONTENT)
        if(ACMXVK_MXVK_SPRITE_HEADER_CONTENT MATCHES
               "createEmptySpriteRgba16"
           AND ACMXVK_MXVK_SPRITE_HEADER_CONTENT MATCHES
               "enableHistoryTextureRgba16Float"
           AND ACMXVK_MXVK_CAPTURE_HEADER_CONTENT MATCHES "readRgba16"
           AND ACMXVK_MXVK_WINDOW_HEADER_CONTENT MATCHES
               "setHdrRenderIntermediatesEnabled"
           AND ACMXVK_MXVK_WINDOW_HEADER_CONTENT MATCHES
               "setFrameReadbackRgba16Enabled"
           AND ACMXVK_MXVK_WINDOW_HEADER_CONTENT MATCHES
               "setPostProcessingPresentFragmentShader"
           AND ACMXVK_MXVK_MODEL_HEADER_CONTENT MATCHES
               "setColorAttachmentFormat")
            set(ACMXVK_MXVK_HDR_INPUT_API ON)
            break()
        endif()
    endif()
endforeach()
if(NOT ACMXVK_MXVK_HDR_INPUT_API)
    message(FATAL_ERROR
        "The selected MXVK package predates MXVK GPU Vision HDR increment 6. Rebuild "
        "and reinstall the current MXVK source tree, then configure MXVK GPU Vision "
        "again.")
endif()

get_target_property(ACMXVK_MXVK_LIBRARIES mxvk::mxvk INTERFACE_LINK_LIBRARIES)

set(ACMXVK_MXVK_CUDA_AVAILABLE OFF)
if(NOT APPLE AND ACMXVK_MXVK_LIBRARIES MATCHES "CUDA::")
    set(ACMXVK_MXVK_CUDA_AVAILABLE ON)
    set(ACMXVK_OPENCV_COMPONENTS
        core
        imgproc
        imgcodecs
        highgui
        videoio
        cudaarithm
    )
    if(WITH_OPENCV_DNN)
        list(APPEND ACMXVK_OPENCV_COMPONENTS dnn)
    endif()
    find_package(OpenCV REQUIRED COMPONENTS
        ${ACMXVK_OPENCV_COMPONENTS}
    )
endif()

if(APPLE AND ACMXVK_MXVK_LIBRARIES MATCHES "MoltenVK")
    message(FATAL_ERROR
        "The installed MXVK package links MoltenVK directly. Rebuild and "
        "reinstall the current MXVK so SDL and volk both use Vulkan::Vulkan."
    )
endif()

if(ACMXVK_MXVK_LIBRARIES MATCHES "SDL3_mixer::")
    find_package(SDL3_mixer CONFIG REQUIRED)
endif()

if(ACMXVK_MXVK_LIBRARIES MATCHES "JPEG::")
    find_package(JPEG REQUIRED)
endif()

if(ACMXVK_MXVK_LIBRARIES MATCHES "CUDA::")
    if(APPLE)
        message(FATAL_ERROR
            "The installed MXVK package was built with CUDA. Rebuild MXVK "
            "without CUDA before using it with MoltenVK."
        )
    else()
        find_package(CUDAToolkit REQUIRED)
    endif()
endif()

if(WITH_CUDA)
    if(APPLE)
        message(FATAL_ERROR
            "WITH_CUDA is not available with MoltenVK. Configure MXVK GPU Vision with "
            "-DWITH_CUDA=OFF on Apple platforms."
        )
    endif()
    if(NOT ACMXVK_MXVK_LIBRARIES MATCHES "CUDA::")
        message(FATAL_ERROR
            "WITH_CUDA requires an MXVK installation built with CUDA support."
        )
    endif()
    find_package(CUDAToolkit REQUIRED)
    find_package(acidcam-gpu CONFIG REQUIRED)
endif()

if(WITH_DEEP_DREAM)
    find_package(CUDAToolkit REQUIRED)
    find_package(Torch CONFIG REQUIRED)
    find_package(OpenCV REQUIRED COMPONENTS
        core
        imgproc
        imgcodecs
        highgui
        videoio
        cudaarithm
        cudawarping
    )
    if(NOT CAFFE2_USE_CUDA)
        message(FATAL_ERROR
            "WITH_DEEP_DREAM requires a CUDA-enabled LibTorch installation."
        )
    endif()
endif()

if(WITH_STABLE_DIFFUSION)
    pkg_check_modules(ACMXVK_CURL REQUIRED IMPORTED_TARGET libcurl)

    if(WIN32)
        # vcpkg exposes libcurl.lib through pkg-config, while the runtime DLL
        # is installed in the sibling bin directory. Keep the DLL explicit so
        # it is installed even when applocal deployment does not stage it next
        # to the build executable.
        set(_acmxvk_curl_runtime_dirs)
        foreach(_acmxvk_curl_library_dir IN LISTS ACMXVK_CURL_LIBRARY_DIRS)
            list(APPEND _acmxvk_curl_runtime_dirs
                "${_acmxvk_curl_library_dir}"
                "${_acmxvk_curl_library_dir}/../bin"
                "${_acmxvk_curl_library_dir}/../debug/bin"
            )
        endforeach()
        find_file(ACMXVK_CURL_RUNTIME_DLL
            NAMES libcurl.dll
            PATHS ${_acmxvk_curl_runtime_dirs}
            NO_DEFAULT_PATH
        )
        if(NOT ACMXVK_CURL_RUNTIME_DLL)
            message(WARNING
                "Stable Diffusion is enabled, but libcurl.dll was not found "
                "from the libcurl pkg-config library directories.")
        endif()
    endif()
endif()

set(ACMXVK_SHADER_OUTPUT_DIR "${CMAKE_CURRENT_BINARY_DIR}/shaders")
set(ACMXVK_TEST_SHADER_MANIFEST
    "${ACMXVK_SHADER_OUTPUT_DIR}/library.json"
)
set(ACMXVK_SPRITE_VERTEX_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/sprite.vert.spv"
)
set(ACMXVK_ECHO_CACHE_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/echo_cache.frag.spv"
)
set(ACMXVK_FLIP_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/flip.frag.spv"
)
set(ACMXVK_PASSTHROUGH_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/passthrough.frag.spv"
)
set(ACMXVK_PHOTOSENSITIVITY_MITIGATION_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/photosensitivity_mitigation.comp.spv"
)
set(ACMXVK_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/photosensitivity_mitigation_hdr.comp.spv"
)
set(ACMXVK_STABLE_DIFFUSION_UPSCALE_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/sd_upscale.comp.spv"
)
set(ACMXVK_HUMAN_COMPOSITE_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/human_composite.frag.spv"
)
set(ACMXVK_MODEL_VERTEX_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/model.vert.spv"
)
set(ACMXVK_MODEL_FRAGMENT_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/model.frag.spv"
)
set(ACMXVK_CUSTOM_UNIFORM_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/custom_uniform.frag.spv"
)
set(ACMXVK_MIDI_SLIDER_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/midi_slider.frag.spv"
)
set(ACMXVK_AUDIO_REACTIVE_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/audio_reactive.frag.spv"
)
set(ACMXVK_AUDIO_SPECTRUM_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/audio_spectrum.frag.spv"
)
set(ACMXVK_COMPUTE_TEST_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/compute_test.comp.spv"
)
set(ACMXVK_HDR_COMPUTE_TEST_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/compute_test_hdr.comp.spv"
)
set(ACMXVK_HDR_TRANSFER_SHADERS)
set(ACMXVK_HDR_TRANSFER_NAMES pq_decode pq_encode hlg_decode hlg_encode)
set(ACMXVK_HDR_TRANSFER_DEFINES
    ACMXVK_HDR_PQ_DECODE ACMXVK_HDR_PQ_ENCODE
    ACMXVK_HDR_HLG_DECODE ACMXVK_HDR_HLG_ENCODE)
foreach(ACMXVK_HDR_TRANSFER_INDEX RANGE 0 3)
    list(GET ACMXVK_HDR_TRANSFER_NAMES ${ACMXVK_HDR_TRANSFER_INDEX}
        ACMXVK_HDR_TRANSFER_NAME)
    list(GET ACMXVK_HDR_TRANSFER_DEFINES ${ACMXVK_HDR_TRANSFER_INDEX}
        ACMXVK_HDR_TRANSFER_DEFINE)
    set(ACMXVK_HDR_TRANSFER_OUTPUT
        "${ACMXVK_SHADER_OUTPUT_DIR}/hdr_${ACMXVK_HDR_TRANSFER_NAME}.frag.spv")
    add_custom_command(
        OUTPUT "${ACMXVK_HDR_TRANSFER_OUTPUT}"
        COMMAND "${CMAKE_COMMAND}" -E make_directory
                "${ACMXVK_SHADER_OUTPUT_DIR}"
        COMMAND "${GLSLC_EXECUTABLE}"
                -D${ACMXVK_HDR_TRANSFER_DEFINE}=1
                "${CMAKE_CURRENT_SOURCE_DIR}/shaders/hdr_transfer.frag"
                -o "${ACMXVK_HDR_TRANSFER_OUTPUT}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/hdr_transfer.frag"
        COMMENT "Compiling MXVK GPU Vision HDR ${ACMXVK_HDR_TRANSFER_NAME} shader"
        VERBATIM
    )
    list(APPEND ACMXVK_HDR_TRANSFER_SHADERS
        "${ACMXVK_HDR_TRANSFER_OUTPUT}")
endforeach()
set(ACMXVK_HDR_PREVIEW_SHADERS)
foreach(ACMXVK_HDR_PREVIEW_NAME pq hlg)
    string(TOUPPER "${ACMXVK_HDR_PREVIEW_NAME}"
        ACMXVK_HDR_PREVIEW_DEFINE_SUFFIX)
    set(ACMXVK_HDR_PREVIEW_OUTPUT
        "${ACMXVK_SHADER_OUTPUT_DIR}/hdr_preview_${ACMXVK_HDR_PREVIEW_NAME}.frag.spv")
    add_custom_command(
        OUTPUT "${ACMXVK_HDR_PREVIEW_OUTPUT}"
        COMMAND "${CMAKE_COMMAND}" -E make_directory
                "${ACMXVK_SHADER_OUTPUT_DIR}"
        COMMAND "${GLSLC_EXECUTABLE}"
                -DACMXVK_HDR_PREVIEW_${ACMXVK_HDR_PREVIEW_DEFINE_SUFFIX}=1
                "${CMAKE_CURRENT_SOURCE_DIR}/shaders/hdr_preview.frag"
                -o "${ACMXVK_HDR_PREVIEW_OUTPUT}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/hdr_preview.frag"
        COMMENT "Compiling MXVK GPU Vision ${ACMXVK_HDR_PREVIEW_NAME} HDR preview shader"
        VERBATIM
    )
    list(APPEND ACMXVK_HDR_PREVIEW_SHADERS
        "${ACMXVK_HDR_PREVIEW_OUTPUT}")
endforeach()
set(ACMXVK_MANDALA_FRACTAL_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/mandala_fractal.comp.spv"
)
set(ACMXVK_AUDIO_HISTORY_SHADER
    "${ACMXVK_SHADER_OUTPUT_DIR}/audio_history.frag.spv"
)
set(ACMXVK_CROSSFADE_SOURCE_DIR
    "${CMAKE_CURRENT_SOURCE_DIR}/shaders/xfade"
)
set(ACMXVK_CROSSFADE_OUTPUT_DIR
    "${ACMXVK_SHADER_OUTPUT_DIR}/xfade"
)
file(GLOB ACMXVK_CROSSFADE_SHADER_SOURCES CONFIGURE_DEPENDS
    "${ACMXVK_CROSSFADE_SOURCE_DIR}/xfade_*.glsl"
)
set(ACMXVK_CROSSFADE_SHADERS)
foreach(ACMXVK_CROSSFADE_SOURCE IN LISTS ACMXVK_CROSSFADE_SHADER_SOURCES)
    get_filename_component(ACMXVK_CROSSFADE_NAME
        "${ACMXVK_CROSSFADE_SOURCE}" NAME_WE
    )
    set(ACMXVK_CROSSFADE_OUTPUT
        "${ACMXVK_CROSSFADE_OUTPUT_DIR}/${ACMXVK_CROSSFADE_NAME}.frag.spv"
    )
    add_custom_command(
        OUTPUT "${ACMXVK_CROSSFADE_OUTPUT}"
        COMMAND "${CMAKE_COMMAND}" -E make_directory
                "${ACMXVK_CROSSFADE_OUTPUT_DIR}"
        COMMAND "${GLSLC_EXECUTABLE}" -fshader-stage=fragment
                "${ACMXVK_CROSSFADE_SOURCE}"
                -o "${ACMXVK_CROSSFADE_OUTPUT}"
        DEPENDS "${ACMXVK_CROSSFADE_SOURCE}"
        COMMENT "Compiling MXVK GPU Vision crossfade ${ACMXVK_CROSSFADE_NAME}"
        VERBATIM
    )
    list(APPEND ACMXVK_CROSSFADE_SHADERS "${ACMXVK_CROSSFADE_OUTPUT}")
endforeach()
set(ACMXVK_OVERLAY_FONT
    "${CMAKE_CURRENT_SOURCE_DIR}/../ACMX2/data/font.ttf"
    CACHE FILEPATH "TrueType font used by MXVK GPU Vision overlays"
)
if(NOT EXISTS "${ACMXVK_OVERLAY_FONT}")
    message(FATAL_ERROR
        "MXVK GPU Vision overlay font was not found at ${ACMXVK_OVERLAY_FONT}. "
        "Set ACMXVK_OVERLAY_FONT to a readable TrueType font."
    )
endif()
set(ACMXVK_BUILD_RESOURCE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
set(ACMXVK_BUILD_OVERLAY_FONT
    "${ACMXVK_BUILD_RESOURCE_DIRECTORY}/data/font.ttf"
)
configure_file(
    "${ACMXVK_OVERLAY_FONT}"
    "${ACMXVK_BUILD_OVERLAY_FONT}"
    COPYONLY
)

add_custom_command(
    OUTPUT "${ACMXVK_COMPUTE_TEST_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/compute_test.comp"
            -o "${ACMXVK_COMPUTE_TEST_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/compute_test.comp"
    COMMENT "Compiling MXVK GPU Vision compute-pass test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_HDR_COMPUTE_TEST_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}" -DACMXVK_HDR_COMPUTE=1
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/compute_test.comp"
            -o "${ACMXVK_HDR_COMPUTE_TEST_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/compute_test.comp"
    COMMENT "Compiling MXVK GPU Vision RGBA16F compute-pass test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_MANDALA_FRACTAL_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/mandala_fractal.comp"
            -o "${ACMXVK_MANDALA_FRACTAL_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/mandala_fractal.comp"
    COMMENT "Compiling MXVK GPU Vision slider-controlled mandala fractal shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_SPRITE_VERTEX_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/sprite.vert"
            -o "${ACMXVK_SPRITE_VERTEX_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/sprite.vert"
    COMMENT "Compiling MXVK GPU Vision sprite vertex shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_ECHO_CACHE_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/echo_cache.frag"
            -o "${ACMXVK_ECHO_CACHE_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/echo_cache.frag"
    COMMENT "Compiling MXVK GPU Vision history-cache test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_FLIP_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/flip.frag"
            -o "${ACMXVK_FLIP_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/flip.frag"
    COMMENT "Compiling MXVK GPU Vision final-output flip shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_PASSTHROUGH_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/passthrough.frag"
            -o "${ACMXVK_PASSTHROUGH_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/passthrough.frag"
    COMMENT "Compiling MXVK GPU Vision shader-bypass pass"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/photosensitivity_mitigation.comp"
            -o "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/photosensitivity_mitigation.comp"
    COMMENT "Compiling MXVK GPU Vision photosensitivity mitigation shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}" -DACMXVK_HDR_COMPUTE=1
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/photosensitivity_mitigation.comp"
            -o "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/photosensitivity_mitigation.comp"
    COMMENT "Compiling MXVK GPU Vision HDR photosensitivity mitigation shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_STABLE_DIFFUSION_UPSCALE_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/sd_upscale.comp"
            -o "${ACMXVK_STABLE_DIFFUSION_UPSCALE_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/sd_upscale.comp"
    COMMENT "Compiling MXVK GPU Vision Stable Diffusion upscale compute shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_HUMAN_COMPOSITE_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/human_composite.frag"
            -o "${ACMXVK_HUMAN_COMPOSITE_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/human_composite.frag"
    COMMENT "Compiling MXVK GPU Vision human foreground composite shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_MODEL_VERTEX_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/model.vert"
            -o "${ACMXVK_MODEL_VERTEX_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/model.vert"
    COMMENT "Compiling MXVK GPU Vision 3D model vertex shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_MODEL_FRAGMENT_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/model.frag"
            -o "${ACMXVK_MODEL_FRAGMENT_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/model.frag"
    COMMENT "Compiling MXVK GPU Vision 3D model fragment shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_CUSTOM_UNIFORM_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/custom_uniform.frag"
            -o "${ACMXVK_CUSTOM_UNIFORM_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/custom_uniform.frag"
    COMMENT "Compiling MXVK GPU Vision custom-uniform test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT
        "${ACMXVK_MIDI_SLIDER_SHADER}"
        "${ACMXVK_TEST_SHADER_MANIFEST}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/midi_slider.frag"
            -o "${ACMXVK_MIDI_SLIDER_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E copy_if_different
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/library.json"
            "${ACMXVK_TEST_SHADER_MANIFEST}"
    DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/shaders/midi_slider.frag"
        "${CMAKE_CURRENT_SOURCE_DIR}/shaders/library.json"
    COMMENT "Compiling MXVK GPU Vision MIDI slider test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_AUDIO_REACTIVE_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/audio_reactive.frag"
            -o "${ACMXVK_AUDIO_REACTIVE_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/audio_reactive.frag"
    COMMENT "Compiling MXVK GPU Vision audio-reactive test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_AUDIO_SPECTRUM_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/audio_spectrum.frag"
            -o "${ACMXVK_AUDIO_SPECTRUM_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/audio_spectrum.frag"
    COMMENT "Compiling MXVK GPU Vision FFT spectrum test shader"
    VERBATIM
)

add_custom_command(
    OUTPUT "${ACMXVK_AUDIO_HISTORY_SHADER}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
    COMMAND "${GLSLC_EXECUTABLE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/shaders/audio_history.frag"
            -o "${ACMXVK_AUDIO_HISTORY_SHADER}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/audio_history.frag"
    COMMENT "Compiling MXVK GPU Vision FFT history test shader"
    VERBATIM
)

set(ACMXVK_MANDALA_EXAMPLE_SHADERS)
foreach(name IN ITEMS mandala_lotus mandala_crystal)
    set(output "${ACMXVK_SHADER_OUTPUT_DIR}/${name}.comp.spv")
    add_custom_command(
        OUTPUT "${output}"
        COMMAND "${CMAKE_COMMAND}" -E make_directory "${ACMXVK_SHADER_OUTPUT_DIR}"
        COMMAND "${GLSLC_EXECUTABLE}"
                "${CMAKE_CURRENT_SOURCE_DIR}/shaders/${name}.comp" -o "${output}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shaders/${name}.comp"
        COMMENT "Compiling MXVK GPU Vision ${name} compute shader"
        VERBATIM
    )
    list(APPEND ACMXVK_MANDALA_EXAMPLE_SHADERS "${output}")
endforeach()

add_custom_target(mxvk-vision-shaders DEPENDS
    ${ACMXVK_MANDALA_EXAMPLE_SHADERS}
    "${ACMXVK_SPRITE_VERTEX_SHADER}"
    "${ACMXVK_ECHO_CACHE_SHADER}"
    "${ACMXVK_FLIP_SHADER}"
    "${ACMXVK_PASSTHROUGH_SHADER}"
    "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_SHADER}"
    "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER}"
    "${ACMXVK_STABLE_DIFFUSION_UPSCALE_SHADER}"
    "${ACMXVK_HUMAN_COMPOSITE_SHADER}"
    "${ACMXVK_MODEL_VERTEX_SHADER}"
    "${ACMXVK_MODEL_FRAGMENT_SHADER}"
    "${ACMXVK_CUSTOM_UNIFORM_SHADER}"
    "${ACMXVK_MIDI_SLIDER_SHADER}"
    "${ACMXVK_TEST_SHADER_MANIFEST}"
    "${ACMXVK_AUDIO_REACTIVE_SHADER}"
    "${ACMXVK_AUDIO_SPECTRUM_SHADER}"
    "${ACMXVK_COMPUTE_TEST_SHADER}"
    "${ACMXVK_HDR_COMPUTE_TEST_SHADER}"
    ${ACMXVK_HDR_TRANSFER_SHADERS}
    ${ACMXVK_HDR_PREVIEW_SHADERS}
    "${ACMXVK_MANDALA_FRACTAL_SHADER}"
    "${ACMXVK_AUDIO_HISTORY_SHADER}"
    ${ACMXVK_CROSSFADE_SHADERS}
)

add_executable(mxvk-vision
    main.cpp
    version_info.hpp
    main_window.cpp
    main_window.hpp
    app/interface_client.cpp
    app/interface_client.hpp
    app/camera_probe.hpp
    app/effect_pack.cpp
    app/effect_pack.hpp
    app/effect_pack_build.cpp
    app/effect_pack_build.hpp
    app/media_helpers.cpp
    app/media_helpers.hpp
    app/media_utils.cpp
    app/media_utils.hpp
    app/options.cpp
    app/options.hpp
    app/output_paths.cpp
    app/output_paths.hpp
    app/playlist.cpp
    app/playlist.hpp
    app/resource_paths.cpp
    app/resource_paths.hpp
    app/shader_library.cpp
    app/shader_library.hpp
    app/shader_compiler.cpp
    app/shader_compiler.hpp
    app/snapshot_writer.cpp
    app/snapshot_writer.hpp
    input_validation.cpp
    input_validation.hpp
)
if(WIN32)
    target_sources(mxvk-vision PRIVATE
        assets/win-icon.rc
        assets/win-icon.ico
    )
    target_compile_definitions(mxvk-vision PRIVATE
        NOMINMAX
        WIN32_LEAN_AND_MEAN
    )
    # main.cpp provides the standard `main` entry point.  Marking this target
    # as a GUI executable makes MSVC look for WinMain instead and causes the
    # link to fail with LNK2019.  Keep the console subsystem so command-line
    # probes and shader-library commands work as intended.
    set_target_properties(mxvk-vision PROPERTIES WIN32_EXECUTABLE FALSE)
    if(MINGW)
        target_link_options(mxvk-vision PRIVATE -mwindows)
    endif()
endif()

if(APPLE)
    target_sources(mxvk-vision PRIVATE app/camera_probe_macos.mm)
    find_library(ACMXVK_AVFOUNDATION_FRAMEWORK AVFoundation REQUIRED)
    find_library(ACMXVK_COREMEDIA_FRAMEWORK CoreMedia REQUIRED)
    find_library(ACMXVK_FOUNDATION_FRAMEWORK Foundation REQUIRED)
    target_link_libraries(mxvk-vision PRIVATE
        "${ACMXVK_AVFOUNDATION_FRAMEWORK}"
        "${ACMXVK_COREMEDIA_FRAMEWORK}"
        "${ACMXVK_FOUNDATION_FRAMEWORK}"
    )
elseif(WIN32)
    target_sources(mxvk-vision PRIVATE app/camera_probe_windows.cpp)
    target_link_libraries(mxvk-vision PRIVATE ole32 oleaut32 strmiids)
else()
    target_sources(mxvk-vision PRIVATE app/camera_probe.cpp)
endif()
add_dependencies(mxvk-vision mxvk-vision-shaders)
target_include_directories(mxvk-vision PRIVATE ${OpenCV_INCLUDE_DIRS})
target_link_libraries(mxvk-vision PRIVATE
    mxvk::mxvk
    MXWrite::mxwrite
    Threads::Threads
    ${ACMXVK_FFMPEG_TARGET}
    ${OpenCV_LIBS}
    PkgConfig::ACMXVK_JSONCPP
)
if(MSVC)
    target_compile_options(mxvk-vision PRIVATE /W4 /permissive-)
else()
    target_compile_options(mxvk-vision PRIVATE -Wall -Wextra -Wpedantic)
endif()
if(APPLE AND ACMXVK_USE_MOLTENVK)
    target_compile_definitions(mxvk-vision PRIVATE
        MXVK_USE_MOLTENVK
        VK_ENABLE_BETA_EXTENSIONS
    )
endif()
if(AUDIO)
    # Prefer the package target so a multi-configuration package manager such
    # as vcpkg selects matching Debug/Release binaries automatically. Linux
    # distributions commonly install only rtaudio.pc, so retain a pkg-config
    # fallback for those installations.
    find_package(RtAudio CONFIG QUIET)
    if(TARGET RtAudio::rtaudio)
        set(ACMXVK_RTAUDIO_TARGET RtAudio::rtaudio)
    elseif(TARGET RtAudio::RtAudio)
        set(ACMXVK_RTAUDIO_TARGET RtAudio::RtAudio)
    else()
        pkg_check_modules(ACMXVK_RTAUDIO REQUIRED IMPORTED_TARGET rtaudio)
        set(ACMXVK_RTAUDIO_TARGET PkgConfig::ACMXVK_RTAUDIO)
    endif()
    target_sources(mxvk-vision PRIVATE audio.cpp audio.hpp file_audio.cpp file_audio.hpp)
    target_link_libraries(mxvk-vision PRIVATE
        ${ACMXVK_RTAUDIO_TARGET}
        ${ACMXVK_FFMPEG_TARGET}
    )
    target_compile_definitions(mxvk-vision PRIVATE AUDIO_ENABLED)
endif()
if(MIDI)
    # Prefer the package target so a multi-configuration package manager such
    # as vcpkg selects matching Debug/Release binaries automatically. Linux
    # distributions commonly install only rtmidi.pc, so retain a pkg-config
    # fallback for those installations.
    find_package(rtmidi CONFIG QUIET)
    if(TARGET RtMidi::rtmidi)
        set(ACMXVK_RTMIDI_TARGET RtMidi::rtmidi)
    elseif(TARGET RtMidi::RtMidi)
        set(ACMXVK_RTMIDI_TARGET RtMidi::RtMidi)
    elseif(TARGET rtmidi::rtmidi)
        set(ACMXVK_RTMIDI_TARGET rtmidi::rtmidi)
    else()
        pkg_check_modules(ACMXVK_RTMIDI REQUIRED IMPORTED_TARGET rtmidi)
        set(ACMXVK_RTMIDI_TARGET PkgConfig::ACMXVK_RTMIDI)
    endif()
    target_sources(mxvk-vision PRIVATE midi.cpp midi.hpp)
    target_link_libraries(mxvk-vision PRIVATE ${ACMXVK_RTMIDI_TARGET})
    if(WIN32)
        # RtMidi's Windows MM backend calls the WinMM API directly.
        target_link_libraries(mxvk-vision PRIVATE winmm)
    endif()
    target_compile_definitions(mxvk-vision PRIVATE MIDI_ENABLED)
endif()
if(WEBP)
    target_link_libraries(mxvk-vision PRIVATE ${ACMXVK_WEBP_TARGET})
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_WEBP)
    message(STATUS
        "WebP snapshot support: ENABLED (libwebp ${ACMXVK_WEBP_VERSION})"
    )
else()
    message(STATUS "WebP snapshot support: DISABLED")
endif()
if(TIFF)
    target_link_libraries(mxvk-vision PRIVATE ${ACMXVK_TIFF_TARGET})
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_TIFF)
    message(STATUS
        "TIFF snapshot support: ENABLED (libtiff ${ACMXVK_TIFF_VERSION})"
    )
else()
    message(STATUS "TIFF snapshot support: DISABLED")
endif()
if(WITH_OPENCV_DNN)
    target_sources(mxvk-vision PRIVATE edge_dnn.cpp edge_dnn.hpp)
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_DNN)
    message(STATUS "OpenCV DNN effects: ENABLED (independent of acidcam-gpu)")
    if(NOT WITH_CUDA)
        message(STATUS "acidcam-gpu filters: DISABLED; libacidcam-gpu will not be linked")
    endif()
else()
    message(STATUS "OpenCV DNN effects: DISABLED")
endif()
if(WITH_DEEP_DREAM)
    target_sources(mxvk-vision PRIVATE
        deep_dream.cpp
        deep_dream.hpp
        deep_dream_model.cpp
        deep_dream_model.hpp
    )
    target_link_libraries(mxvk-vision PRIVATE
        torch
        CUDA::cudart
        opencv_cudaarithm
        opencv_cudawarping
    )
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_DEEP_DREAM)
    message(STATUS "Deep Dream: ENABLED (CUDA LibTorch ${Torch_VERSION})")
else()
    message(STATUS "Deep Dream: DISABLED")
endif()
if(WITH_STABLE_DIFFUSION)
    target_sources(mxvk-vision PRIVATE
        stable_diffusion.cpp
        stable_diffusion.hpp
    )
    target_link_libraries(mxvk-vision PRIVATE
        PkgConfig::ACMXVK_CURL
    )
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_STABLE_DIFFUSION)
    message(STATUS
        "Stable Diffusion video: ENABLED (sd-server client)")
else()
    message(STATUS "Stable Diffusion video: DISABLED")
endif()
if(ACMXVK_MXVK_CUDA_AVAILABLE)
    target_link_libraries(mxvk-vision PRIVATE opencv_cudaarithm)
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_MXVK_CUDA)
endif()
if(WITH_CUDA)
    target_sources(mxvk-vision PRIVATE gpu_filters.cpp gpu_filters.hpp)
    target_link_libraries(mxvk-vision PRIVATE
        acidcam-gpu::acidcam-gpu
        CUDA::cudart
    )
    set_property(TARGET mxvk-vision PROPERTY CUDA_RESOLVE_DEVICE_SYMBOLS ON)
    target_compile_definitions(mxvk-vision PRIVATE ACMXVK_WITH_CUDA)
endif()
if(VALIDATION)
    target_compile_definitions(mxvk-vision PRIVATE ENABLE_VALIDATION)
endif()
target_compile_definitions(mxvk-vision PRIVATE
    ACMXVK_BUILD_SPRITE_VERTEX_SHADER="${ACMXVK_SPRITE_VERTEX_SHADER}"
    ACMXVK_INSTALL_SPRITE_VERTEX_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/sprite.vert.spv"
    ACMXVK_BUILD_ECHO_CACHE_SHADER="${ACMXVK_ECHO_CACHE_SHADER}"
    ACMXVK_INSTALL_ECHO_CACHE_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/echo_cache.frag.spv"
    ACMXVK_BUILD_FLIP_SHADER="${ACMXVK_FLIP_SHADER}"
    ACMXVK_INSTALL_FLIP_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/flip.frag.spv"
    ACMXVK_BUILD_PASSTHROUGH_SHADER="${ACMXVK_PASSTHROUGH_SHADER}"
    ACMXVK_INSTALL_PASSTHROUGH_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/passthrough.frag.spv"
    ACMXVK_BUILD_PHOTOSENSITIVITY_MITIGATION_SHADER="${ACMXVK_PHOTOSENSITIVITY_MITIGATION_SHADER}"
    ACMXVK_INSTALL_PHOTOSENSITIVITY_MITIGATION_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/photosensitivity_mitigation.comp.spv"
    ACMXVK_BUILD_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER="${ACMXVK_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER}"
    ACMXVK_INSTALL_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/photosensitivity_mitigation_hdr.comp.spv"
    ACMXVK_BUILD_STABLE_DIFFUSION_UPSCALE_SHADER="${ACMXVK_STABLE_DIFFUSION_UPSCALE_SHADER}"
    ACMXVK_INSTALL_STABLE_DIFFUSION_UPSCALE_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/sd_upscale.comp.spv"
    ACMXVK_BUILD_HDR_TRANSFER_DIRECTORY="${ACMXVK_SHADER_OUTPUT_DIR}"
    ACMXVK_INSTALL_HDR_TRANSFER_DIRECTORY="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders"
    ACMXVK_BUILD_HUMAN_COMPOSITE_SHADER="${ACMXVK_HUMAN_COMPOSITE_SHADER}"
    ACMXVK_INSTALL_HUMAN_COMPOSITE_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/human_composite.frag.spv"
    ACMXVK_BUILD_MODEL_VERTEX_SHADER="${ACMXVK_MODEL_VERTEX_SHADER}"
    ACMXVK_INSTALL_MODEL_VERTEX_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/model.vert.spv"
    ACMXVK_BUILD_MODEL_FRAGMENT_SHADER="${ACMXVK_MODEL_FRAGMENT_SHADER}"
    ACMXVK_INSTALL_MODEL_FRAGMENT_SHADER="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/model.frag.spv"
    ACMXVK_BUILD_DEFAULT_MODEL="${CMAKE_CURRENT_SOURCE_DIR}/models/cube.obj"
    ACMXVK_INSTALL_DEFAULT_MODEL="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/models/cube.obj"
    ACMXVK_BUILD_RESOURCE_DIRECTORY="${ACMXVK_BUILD_RESOURCE_DIRECTORY}"
    ACMXVK_INSTALL_RESOURCE_DIRECTORY="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision"
    ACMXVK_BUILD_OVERLAY_FONT="${ACMXVK_BUILD_OVERLAY_FONT}"
    ACMXVK_INSTALL_OVERLAY_FONT="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/data/font.ttf"
    ACMXVK_BUILD_CROSSFADE_DIRECTORY="${ACMXVK_CROSSFADE_OUTPUT_DIR}"
    ACMXVK_INSTALL_CROSSFADE_DIRECTORY="${CMAKE_INSTALL_FULL_DATADIR}/mxvk-vision/shaders/xfade"
)

if(BUILD_TESTING)
    option(MXVK_VISION_TEST_RENDERING "Run rendering tests that require a Vulkan device and FFmpeg tools" OFF)
    if(MXVK_VISION_TEST_RENDERING)
        find_program(FFMPEG_EXECUTABLE ffmpeg REQUIRED)
        find_program(FFPROBE_EXECUTABLE ffprobe REQUIRED)
        add_test(NAME vision_portrait_preview
            COMMAND "${CMAKE_COMMAND}"
                -DRENDERER=$<TARGET_FILE:mxvk-vision>
                -DSHADER=${ACMXVK_PASSTHROUGH_SHADER}
                -DFFMPEG=${FFMPEG_EXECUTABLE}
                -DFFPROBE=${FFPROBE_EXECUTABLE}
                -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/verify_portrait_preview.cmake"
        )
        set_tests_properties(vision_portrait_preview PROPERTIES TIMEOUT 90)
    endif()

    add_test(NAME vision_version COMMAND mxvk-vision --version)
    set_tests_properties(vision_version PROPERTIES PASS_REGULAR_EXPRESSION "MXVK GPU Vision v${PROJECT_VERSION} [(]mxvk-vision[)]")
    add_test(NAME vision_help COMMAND mxvk-vision --help)
    set_tests_properties(vision_help PROPERTIES PASS_REGULAR_EXPRESSION "mxvk-vision --use-project")
    add_test(NAME vision_headless_3d COMMAND mxvk-vision --headless --enable-3d)
    add_test(NAME vision_silent_model COMMAND mxvk-vision --model cube.obj --silent)
    add_test(NAME vision_headless_model_scale COMMAND mxvk-vision --headless --model-scale 1)
    set_tests_properties(vision_headless_3d vision_silent_model vision_headless_model_scale
        PROPERTIES PASS_REGULAR_EXPRESSION "3D rendering requires a window")

    function(acmxvk_enable_test_warnings target_name)
        if(MSVC)
            target_compile_options(${target_name} PRIVATE /W4 /permissive-)
        else()
            target_compile_options(${target_name} PRIVATE -Wall -Wextra -Wpedantic)
        endif()
    endfunction()

    if(WIN32)
        add_executable(acmxvk_interface_client_windows_tests
            interface_client_windows_tests.cpp
            app/interface_client.cpp
            app/interface_client.hpp
            interface_control.hpp
        )
        acmxvk_enable_test_warnings(acmxvk_interface_client_windows_tests)
        add_test(NAME acmxvk_interface_client_windows
            COMMAND acmxvk_interface_client_windows_tests
        )
    endif()
    add_executable(acmxvk_input_validation_tests
        input_validation_tests.cpp
        input_validation.cpp
        input_validation.hpp
    )
    acmxvk_enable_test_warnings(acmxvk_input_validation_tests)
    add_test(NAME acmxvk_input_validation
        COMMAND acmxvk_input_validation_tests
    )
    add_executable(acmxvk_resource_paths_tests
        resource_paths_tests.cpp
        app/resource_paths.cpp
        app/resource_paths.hpp
        app/options.hpp
    )
    acmxvk_enable_test_warnings(acmxvk_resource_paths_tests)
    add_test(NAME acmxvk_resource_paths
        COMMAND acmxvk_resource_paths_tests
    )
    add_executable(acmxvk_playlist_tests
        playlist_tests.cpp
        app/playlist.cpp
        app/playlist.hpp
        app/options.hpp
        input_validation.cpp
        input_validation.hpp
    )
    acmxvk_enable_test_warnings(acmxvk_playlist_tests)
    add_test(NAME acmxvk_playlist
        COMMAND acmxvk_playlist_tests
    )
    add_executable(acmxvk_output_paths_tests
        output_paths_tests.cpp
        app/output_paths.cpp
        app/output_paths.hpp
        app/snapshot_writer.hpp
        app/options.hpp
    )
    acmxvk_enable_test_warnings(acmxvk_output_paths_tests)
    add_test(NAME acmxvk_output_paths
        COMMAND acmxvk_output_paths_tests
    )
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../ACMX2/shader_selection_shm.hpp")
        add_executable(acmxvk_interface_protocol_tests
            interface_protocol_tests.cpp
            interface_control.hpp
            ../ACMX2/shader_selection_shm.hpp
        )
        acmxvk_enable_test_warnings(acmxvk_interface_protocol_tests)
        add_test(NAME acmxvk_interface_protocol
            COMMAND acmxvk_interface_protocol_tests
        )
    endif()
    add_executable(acmxvk_effect_pack_tests
        effect_pack_tests.cpp
        app/effect_pack.cpp
        app/effect_pack.hpp
        input_validation.cpp
        input_validation.hpp
    )
    target_compile_definitions(acmxvk_effect_pack_tests PRIVATE
        ACMXVK_EFFECT_PACK_FIXTURE_DIRECTORY="${CMAKE_CURRENT_SOURCE_DIR}/tests/effect_packs"
    )
    target_link_libraries(acmxvk_effect_pack_tests PRIVATE
        PkgConfig::ACMXVK_JSONCPP
    )
    acmxvk_enable_test_warnings(acmxvk_effect_pack_tests)
    add_test(NAME acmxvk_effect_pack
        COMMAND acmxvk_effect_pack_tests
    )
    add_executable(acmxvk_effect_pack_build_tests
        effect_pack_build_tests.cpp
        app/effect_pack.cpp
        app/effect_pack.hpp
        app/effect_pack_build.cpp
        app/effect_pack_build.hpp
        app/shader_compiler.cpp
        app/shader_compiler.hpp
        input_validation.cpp
        input_validation.hpp
    )
    target_compile_definitions(acmxvk_effect_pack_build_tests PRIVATE
        ACMXVK_EFFECT_PACK_FIXTURE_DIRECTORY="${CMAKE_CURRENT_SOURCE_DIR}/tests/effect_packs"
        ACMXVK_EXAMPLE_EFFECT_PACK_DIRECTORY="${CMAKE_CURRENT_SOURCE_DIR}/effect-packs"
        ACMXVK_TEST_GLSLC_EXECUTABLE="${GLSLC_EXECUTABLE}"
    )
    target_link_libraries(acmxvk_effect_pack_build_tests PRIVATE
        mxvk::mxvk
        Threads::Threads
        PkgConfig::ACMXVK_JSONCPP
    )
    acmxvk_enable_test_warnings(acmxvk_effect_pack_build_tests)
    add_test(NAME acmxvk_effect_pack_build
        COMMAND acmxvk_effect_pack_build_tests
    )
    set_tests_properties(acmxvk_effect_pack_build PROPERTIES SKIP_RETURN_CODE 77)
    add_test(NAME acmxvk_deep_dream_probe
        COMMAND mxvk-vision --check-deep-dream
    )
    add_test(NAME acmxvk_stable_diffusion_probe
        COMMAND mxvk-vision --check-stable-diffusion
    )
    add_test(NAME acmxvk_shader_library_build
        COMMAND mxvk-vision
            --build "${CMAKE_CURRENT_SOURCE_DIR}/tests/shader_library/library.json"
            --builddir "${CMAKE_CURRENT_BINARY_DIR}/shader-library-build-test"
            --parallel 2
            --glslc "${GLSLC_EXECUTABLE}"
    )
    add_test(NAME acmxvk_shader_library_fix
        COMMAND "${CMAKE_COMMAND}"
            -DACMXVK_EXECUTABLE=$<TARGET_FILE:mxvk-vision>
            -DGLSLC_EXECUTABLE=${GLSLC_EXECUTABLE}
            -DSOURCE_DIRECTORY=${CMAKE_CURRENT_SOURCE_DIR}/tests/shader_library_fix
            -DOUTPUT_DIRECTORY=${CMAKE_CURRENT_BINARY_DIR}/shader-library-fix-test
            -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/verify_shader_library_fix.cmake"
    )
endif()

install(TARGETS mxvk-vision RUNTIME DESTINATION bin)

if(WIN32)
    # vcpkg's applocal deployment runs after the executable is linked and
    # stages its third-party runtime DLLs beside the build executable. Copy
    # that staging area into the install tree at install time. Resolving the
    # full Windows dependency graph here would incorrectly treat Windows
    # API-set DLLs and externally installed CUDA DLLs as installable files.
    install(CODE
        "file(GLOB _acmxvk_runtime_dlls LIST_DIRECTORIES false
            \"${CMAKE_CURRENT_BINARY_DIR}/*.dll\"
            \"${CMAKE_CURRENT_BINARY_DIR}/*.DLL\")
         if(_acmxvk_runtime_dlls)
             file(INSTALL DESTINATION \"\${CMAKE_INSTALL_PREFIX}/bin\"
                  TYPE FILE FILES \${_acmxvk_runtime_dlls})
         endif()"
    )
    if(WITH_STABLE_DIFFUSION AND ACMXVK_CURL_RUNTIME_DLL)
        install(FILES "${ACMXVK_CURL_RUNTIME_DLL}" DESTINATION bin)
    endif()
endif()
install(FILES
        ${ACMXVK_MANDALA_EXAMPLE_SHADERS}
        "${ACMXVK_SPRITE_VERTEX_SHADER}"
        "${ACMXVK_ECHO_CACHE_SHADER}"
        "${ACMXVK_FLIP_SHADER}"
        "${ACMXVK_PASSTHROUGH_SHADER}"
        "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_SHADER}"
        "${ACMXVK_PHOTOSENSITIVITY_MITIGATION_HDR_SHADER}"
        "${ACMXVK_STABLE_DIFFUSION_UPSCALE_SHADER}"
        "${ACMXVK_HUMAN_COMPOSITE_SHADER}"
        "${ACMXVK_MODEL_VERTEX_SHADER}"
        "${ACMXVK_MODEL_FRAGMENT_SHADER}"
        "${ACMXVK_CUSTOM_UNIFORM_SHADER}"
        "${ACMXVK_MIDI_SLIDER_SHADER}"
        "${ACMXVK_AUDIO_REACTIVE_SHADER}"
        "${ACMXVK_AUDIO_SPECTRUM_SHADER}"
        "${ACMXVK_COMPUTE_TEST_SHADER}"
        "${ACMXVK_HDR_COMPUTE_TEST_SHADER}"
        ${ACMXVK_HDR_TRANSFER_SHADERS}
        ${ACMXVK_HDR_PREVIEW_SHADERS}
        "${ACMXVK_MANDALA_FRACTAL_SHADER}"
        "${ACMXVK_AUDIO_HISTORY_SHADER}"
        "${ACMXVK_TEST_SHADER_MANIFEST}"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/shaders")
install(FILES ${ACMXVK_CROSSFADE_SHADERS}
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/shaders/xfade")
install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/playlists/"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/playlists")
install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/midi-examples/"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/midi-examples")
install(DIRECTORY DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/effect-packs")
install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/effect-packs/"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/effect-packs"
        OPTIONAL
        PATTERN ".acmxvk-build" EXCLUDE
        PATTERN ".editor-preview" EXCLUDE
        PATTERN "*.acmxvk-tmp-*" EXCLUDE)
install(DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/models/"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/models")
if(WITH_DEEP_DREAM)
    install(PROGRAMS
        "${CMAKE_CURRENT_SOURCE_DIR}/scripts/export_deep_dream_model.py"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/scripts")
endif()
install(FILES "${ACMXVK_OVERLAY_FONT}"
        DESTINATION "${CMAKE_INSTALL_DATADIR}/mxvk-vision/data"
        RENAME font.ttf)

if(NOT TARGET uninstall)
    configure_file(
        "${CMAKE_CURRENT_SOURCE_DIR}/cmake_uninstall.cmake.in"
        "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake"
        @ONLY
    )
    add_custom_target(uninstall
        COMMAND "${CMAKE_COMMAND}" -P "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake"
        COMMENT "Uninstalling MXVK GPU Vision"
    )
endif()
