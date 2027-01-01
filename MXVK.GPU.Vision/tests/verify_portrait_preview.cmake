# Match the timeline's FFV1 intermediate for a 1656x2278 still. The preview
# width of 392 leaves a partial SIMD block at the end of each RGBA row.
cmake_minimum_required(VERSION 3.20)
set(work "${CMAKE_CURRENT_BINARY_DIR}/portrait-preview-test")
file(MAKE_DIRECTORY "${work}")

foreach(size IN ITEMS 392x540 1656x2278)
    set(input "${work}/input-${size}.mkv")
    set(output "${work}/processed-${size}.mkv")
    file(REMOVE "${output}")
    execute_process(
        COMMAND "${FFMPEG}" -v error -y -f lavfi -i "testsrc2=size=${size}:rate=30"
                -frames:v 8 -pix_fmt yuv420p -c:v ffv1 "${input}"
        COMMAND_ERROR_IS_FATAL ANY
    )
    execute_process(
        COMMAND "${RENDERER}" --headless --constant-frame-rate --no-drop --mute-output
                --fps 30 --disable-counter -i "${input}" -o "${output}"
                --encode-codec ffv1 --fragment "${SHADER}"
        COMMAND_ERROR_IS_FATAL ANY
    )
    execute_process(
        COMMAND "${FFPROBE}" -v error -select_streams v:0 -count_frames
                -show_entries stream=width,height,nb_read_frames -of csv=p=0:s=x "${output}"
        OUTPUT_VARIABLE actual OUTPUT_STRIP_TRAILING_WHITESPACE
        COMMAND_ERROR_IS_FATAL ANY
    )
    if(NOT actual STREQUAL "${size}x8")
        message(FATAL_ERROR "Expected 8 frames at ${size}, got ${actual}")
    endif()
    file(REMOVE "${input}" "${output}")
endforeach()
