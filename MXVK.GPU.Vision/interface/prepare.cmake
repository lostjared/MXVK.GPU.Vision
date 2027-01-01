# CMake and Pcons share the same launcher sources. Only generate into the
# build tree, never into the legacy checkout. Keep serialized IDs, settings
# keys, shader caches, and the shared-memory protocol unchanged.
cmake_minimum_required(VERSION 3.20)
set(legacy "${CMAKE_CURRENT_LIST_DIR}/../../ACMX2")
set(app_id "io.github.lostjared.MXVK.GPU.Vision")
if(NOT STAGE)
    message(FATAL_ERROR "Specify the GUI build directory with -DSTAGE=...")
endif()
file(REAL_PATH "${legacy}" legacy_path)
cmake_path(ABSOLUTE_PATH STAGE NORMALIZE OUTPUT_VARIABLE stage_path)
cmake_path(IS_PREFIX legacy_path "${stage_path}" NORMALIZE in_legacy)
if(in_legacy)
    message(FATAL_ERROR "Choose a staging directory outside ACMX2")
endif()
file(MAKE_DIRECTORY "${stage_path}")
file(REAL_PATH "${stage_path}" stage_path)
cmake_path(IS_PREFIX legacy_path "${stage_path}" NORMALIZE in_legacy)
if(in_legacy)
    message(FATAL_ERROR "The staging directory resolves inside ACMX2")
endif()
set(out "${STAGE}/interface")
include("${CMAKE_CURRENT_LIST_DIR}/timeline-style.cmake")
configure_file("${CMAKE_CURRENT_LIST_DIR}/vision_backend.hpp" "${out}/vision_backend.hpp" COPYONLY)
configure_file("${legacy}/shader_selection_shm.hpp" "${STAGE}/shader_selection_shm.hpp" COPYONLY)
foreach(ext desktop png)
    configure_file("${CMAKE_CURRENT_LIST_DIR}/../../flatpak/${app_id}.${ext}"
                   "${out}/${app_id}.${ext}" COPYONLY)
endforeach()
configure_file("${out}/${app_id}.png" "${out}/win-icon.png" COPYONLY)
foreach(ext rc ico)
    set(icon "${CMAKE_CURRENT_LIST_DIR}/../assets/win-icon.${ext}")
    configure_file("${icon}" "${out}/win-icon.${ext}" COPYONLY)
    configure_file("${icon}" "${out}/midi-map/win-icon.${ext}" COPYONLY)
endforeach()
configure_file("${CMAKE_CURRENT_LIST_DIR}/../version_info.hpp" "${out}/vision_version.hpp" COPYONLY)
configure_file("${CMAKE_CURRENT_LIST_DIR}/timeline-panel-widths.hpp" "${out}/timeline-panel-widths.hpp" COPYONLY)
configure_file("${CMAKE_CURRENT_LIST_DIR}/vision.hpp" "${out}/vision.hpp" COPYONLY)

# Track edits to the original sources and resource files on the next build.
set(track)
if(NOT CMAKE_SCRIPT_MODE_FILE)
    set(track CONFIGURE_DEPENDS)
endif()
file(GLOB inputs ${track} RELATIVE "${legacy}/interface"
    "${legacy}/interface/*.cpp" "${legacy}/interface/*.hpp"
    "${legacy}/interface/tests/*.cpp" "${legacy}/interface/tests/*.hpp"
    "${legacy}/interface/icons/timeline/*.png"
    "${legacy}/interface/midi-map/*.cpp" "${legacy}/interface/midi-map/*.hpp")
list(APPEND inputs CMakeLists.txt pcons-build.py cmake_uninstall.cmake.in
    qresource.qrc
    midi-map/CMakeLists.txt midi-map/cmake_uninstall.cmake.in)
foreach(path IN LISTS inputs)
    set(src "${legacy}/interface/${path}")
    if(NOT path MATCHES "\\.(cpp|hpp|py)$|^CMakeLists.txt$")
        configure_file("${src}" "${out}/${path}" COPYONLY)
        continue()
    endif()
    if(NOT CMAKE_SCRIPT_MODE_FILE)
        set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${src}")
    endif()
    file(READ "${src}" text)
    # Inherit the live application theme. A dialog-local copy takes precedence
    # over later changes made with Apply, even when the dialog is reopened.
    if(path MATCHES "[.]cpp$")
        string(REGEX REPLACE "\n +acmx2::applyCustomStyleIfEnabled\\((this|&[a-zA-Z_]+)\\);" "" text "${text}")
        if(path STREQUAL "settings.cpp")
            string(REPLACE "    setStyleSheet(qApp->styleSheet());\n" "" text "${text}")
        endif()
    endif()
    if(path MATCHES "^timeline-.*[.]cpp$")
        vision_style_timeline("${path}")
    endif()
    if(path STREQUAL "CMakeLists.txt" OR path STREQUAL "pcons-build.py")
        string(REPLACE "ACMX2 Qt 6 interface" "MXVK GPU Vision Qt 6 interface" text "${text}")
        string(REPLACE "/opt/acmx" "/opt/mxvk-vision" text "${text}")
        string(REPLACE "acmx2_interface" "mxvk-gpu" text "${text}")
        if(path STREQUAL "CMakeLists.txt" AND NOT CMAKE_SCRIPT_MODE_FILE)
            configure_file("${CMAKE_CURRENT_LIST_DIR}/timeline-reopen-test.cpp" "${out}/tests/timeline-reopen-test.cpp" COPYONLY)
            string(APPEND text [[

if(BUILD_TESTING)
    add_executable(vision_timeline_reopen_test tests/timeline-reopen-test.cpp timeline-workspace.cpp)
    target_include_directories(vision_timeline_reopen_test PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
    target_link_libraries(vision_timeline_reopen_test PRIVATE Qt${QT_VERSION_MAJOR}::Widgets)
    add_test(NAME vision_timeline_reopen COMMAND vision_timeline_reopen_test)
endif()
]])
            foreach(part MAJOR MINOR PATCH)
                string(REGEX REPLACE "set\\(LAUNCHER_${part}_VERSION [0-9]+\\)"
                    "set(LAUNCHER_${part}_VERSION ${PROJECT_VERSION_${part}})" text "${text}")
            endforeach()
        endif()
        string(REPLACE "acmx2-interface.desktop" "${app_id}.desktop" text "${text}")
        string(REPLACE [[${CMAKE_CURRENT_SOURCE_DIR}/../data/win-icon.png DESTINATION share/acmx2 RENAME acmx2.png]]
            "${app_id}.png DESTINATION share/icons/hicolor/512x512/apps" text "${text}")
        string(REPLACE [=["share/acmx2", [project_dir.parent / "data" / "win-icon.png"]]=]
            "\"share/icons/hicolor/512x512/apps\", [\"${app_id}.png\"]" text "${text}")
    else()
        # Match display words only. In particular leave ACMXVK_* constants alone.
        string(REGEX REPLACE "(^|[^a-zA-Z0-9_])ACMX(VK)?([^a-zA-Z0-9_]|$)" "\\1MXVK GPU Vision\\3" text "${text}")
        string(REPLACE "acmxvk: " "mxvk-vision: " text "${text}")
        string(REPLACE [["acmxvk:"]] [["mxvk-vision:"]] text "${text}")
        foreach(dir share Resources Helpers)
            string(REPLACE "/${dir}/acmxvk" "/${dir}/mxvk-vision" text "${text}")
        endforeach()
        string(REPLACE "ACMX2 MIDI Map" "MXVK GPU Vision MIDI Map" text "${text}")
        if(path STREQUAL "main.cpp")
            string(REPLACE [[qputenv("QT_QPA_PLATFORM", "xcb");]] [[if (!qEnvironmentVariableIsSet("FLATPAK_ID") && !qEnvironmentVariableIsSet("QT_QPA_PLATFORM"))
        qputenv("QT_QPA_PLATFORM", "xcb");]] text "${text}")
            string(REPLACE "#include <QApplication>" "#include \"vision.hpp\"" text "${text}")
            string(REPLACE "QApplication app(argc, argv);" "QApplication app(argc, argv);\n    initializeVision(app);" text "${text}")
        elseif(path STREQUAL "backend.hpp")
            string(REPLACE "#include <QString>" "#include \"vision_backend.hpp\"" text "${text}")
            string(REPLACE [[QStringLiteral("acmxvk.exe")]] [[visionExecutable("mxvk-vision.exe")]] text "${text}")
            string(REPLACE [[QStringLiteral("acmxvk") : QStringLiteral("acmx2");
#endif]] [[visionExecutable("mxvk-vision") : QStringLiteral("acmx2");
#endif]] text "${text}")
        elseif(path STREQUAL "timeline-transitions.cpp")
            # Matroska can report different rates for clips on the same timeline.
            # Both xfade filters check the nominal rate. Set it after seeking and
            # assigning one frame per timeline tick to keep the exact cut points.
            string(REPLACE [[chain += QString(",settb=1/%1,setpts=N").arg(fps);]]
                [[chain += QString(",settb=1/%1,setpts=N,fps=%1").arg(fps);]] text "${text}")
            if(NOT text MATCHES "setpts=N,fps=%1")
                message(FATAL_ERROR "Could not configure timeline transition input rates")
            endif()
        elseif(path STREQUAL "tests/timeline-test.cpp")
            string(REPLACE [[if (!args.contains((gpu ? "xfade_vulkan=transition="]]
                [[if (args.count("settb=1/30,setpts=N,fps=30") != 2)
                return false;
            if (!args.contains((gpu ? "xfade_vulkan=transition="]] text "${text}")
        elseif(path STREQUAL "timeline-workspace.hpp")
            string(REPLACE "#include <QMainWindow>" "#include \"timeline-panel-widths.hpp\"" text "${text}")
            string(REPLACE "bool first_show = true;" "TimelinePanelWidths panelWidths{this, panels, settings};\n        bool first_show = true;" text "${text}")
        elseif(path STREQUAL "timeline-workspace.cpp")
            string(REPLACE "resizeDocks({panels[0], panels[1], panels[2]}, {230, 600, 410}, Qt::Horizontal);"
                "panelWidths.applyDefaults();" text "${text}")
            string(REPLACE [[if (!restore_layout("last"))]]
                [[if (!(settings.value("openSaved", true).toBool() && restore_layout("saved")) && !restore_layout("last"))]] text "${text}")
            string(REPLACE "restoreState(data, layout_version)"
                "panelWidths.restore(key, data, layout_version)" text "${text}")
            foreach(key saved last)
                string(REPLACE "settings.setValue(\"${key}\", saveState(layout_version));"
                    "panelWidths.save(\"${key}\", layout_version);" text "${text}")
            endforeach()
        elseif(path STREQUAL "version_info.hpp")
            string(REGEX REPLACE [[#define VERSION_INFO "[^"]+"]]
                [[#include "vision_version.hpp"
#define VERSION_INFO "v" ACMXVK_VERSION_INFO]] text "${text}")
            string(REPLACE "ACMX2" "MXVK GPU Vision" text "${text}")
        elseif(path STREQUAL "main_window.cpp")
            # Older settings can pair a browsed preset name with different QSS.
            # Keep the saved text authoritative and commit the name only on Apply/Save.
            string(REPLACE [[presetCombo->addItem(preset.first);]]
                [[presetCombo->addItem(preset.first, preset.second);]] text "${text}")
            string(REPLACE [[presetCombo->setCurrentIndex(presetIndex);]]
                [[presetCombo->setCurrentIndex(presetCombo->itemData(presetIndex).toString() == customStyleSheet ? presetIndex : 0);]] text "${text}")
            string(REPLACE [[connect(presetCombo, &QComboBox::currentTextChanged, &dialog, [editor, &presetStyles, &appSettings](const QString &name) {
        for (const auto &preset : presetStyles) {
            if (preset.first == name) {
                editor->setPlainText(preset.second);
                appSettings.setValue("customStylePreset", name);
                break;
            }
        }
    });]]
                [[connect(presetCombo, &QComboBox::currentTextChanged, &dialog, [presetCombo, editor]() {
        editor->setPlainText(presetCombo->currentData().toString());
    });
    connect(editor, &QPlainTextEdit::textChanged, &dialog, [presetCombo, editor]() {
        if (presetCombo->currentIndex() > 0 && editor->toPlainText() != presetCombo->currentData().toString()) {
            const QSignalBlocker blocker(presetCombo);
            presetCombo->setCurrentIndex(0);
        }
    });]] text "${text}")
            string(REPLACE [[customStyleSheet = editor->toPlainText();]]
                [[customStyleSheet = editor->toPlainText();
        presetCombo->setItemData(0, customStyleSheet);]] text "${text}")
            if(NOT text MATCHES "presetCombo->currentData" OR NOT text MATCHES "presetCombo->setItemData")
                message(FATAL_ERROR "Could not configure the Vision custom style editor")
            endif()

            # Change suggested filenames only. The JSON format remains acmx-project.
            string(REPLACE [[tr("acmx-project")]] [[tr("mxvk-vision-project")]] text "${text}")
            string(REPLACE [[projectName = QStringLiteral("acmx-project")]] [[projectName = QStringLiteral("mxvk-vision-project")]] text "${text}")
            string(REPLACE "acmx-project-export" "mxvk-vision-project-export" text "${text}")
            string(REPLACE "ACMX2 - Interface" "MXVK GPU Vision" text "${text}")
            string(REPLACE "About ACMX2" "About MXVK GPU Vision" text "${text}")
            string(REGEX REPLACE [[\(C\) [0-9]+ %2 Software]]
                [[(C) " MXVK_VISION_COPYRIGHT_YEAR " %2 Software]] text "${text}")
            string(REPLACE "ACMX2 interface..." "MXVK GPU Vision..." text "${text}")
            string(REPLACE [[%1</b><br>]] [[%1</b><br>Real-time GPU-accelerated image and video processing with Vulkan.<br><a href=\"https://github.com/lostjared/MXVK.GPU.Vision\">Project on GitHub</a><br>]] text "${text}")
            string(REPLACE [["interface/backend", "acmx2"]] [["interface/backend", "acmxvk"]] text "${text}")
            string(REPLACE [[tr("%1 - Interface").arg(name) : tr("%1 - Interface - %2").arg(name, project_name)]] [[name : tr("%1 - %2").arg(project_name, name)]] text "${text}")
            string(REPLACE [[const QString name = acmx2::backend_name(active_backend);]] [[const QString name = active_backend == acmx2::Backend::Acmxvk ? tr("MXVK GPU Vision") : tr("ACMX2 OpenGL");]] text "${text}")
        endif()
    endif()
    if(path STREQUAL "main_window.cpp" OR path STREQUAL "prop.cpp")
        string(REGEX REPLACE "((appSettings|settings)\\.value\\(acmx2::backend_settings_key\\(active_backend, \"executable\"\\), [^\n;]+\\.toString\\(\\))"
            "visionConfiguredExecutable(\\1)" text "${text}")
    endif()
    if(path STREQUAL "main_window.cpp")
        string(REPLACE [[#ifdef BUILD_BUNDLE
        const QString bundleResources = QDir::cleanPath(applicationDir + "/../Resources/mxvk-vision");
        if (QFileInfo(bundleResources).isDir())
            return bundleResources;
#endif]] [[        const QString bundleResources = QDir::cleanPath(applicationDir + "/../Resources/mxvk-vision");
        if (QFileInfo(bundleResources).isDir())
            return bundleResources;]] text "${text}")
        string(REPLACE [[        const QString installedPath = QDir::cleanPath(dirPath + "/../share/acmx2");]]
            [[        const QString bundleResources = QDir::cleanPath(dirPath + "/../Resources/acmx2");
        if (QFileInfo(bundleResources + "/data/win-icon.png").isFile())
            return bundleResources;
        const QString installedPath = QDir::cleanPath(dirPath + "/../share/acmx2");]] text "${text}")
    endif()
    # Fail at configure time if the upstream launcher changes its entry points.
    if(path STREQUAL "backend.hpp" AND NOT text MATCHES "visionExecutable")
        message(FATAL_ERROR "Could not configure the mxvk-vision backend")
    elseif(path STREQUAL "main_window.cpp" AND NOT text MATCHES "About MXVK GPU Vision")
        message(FATAL_ERROR "Could not configure the MXVK GPU Vision About dialog")
    endif()
    file(CONFIGURE OUTPUT "${out}/${path}" CONTENT "${text}" @ONLY)
endforeach()
