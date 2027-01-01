# Extend the bundled application theme for controls specific to the editor.
# Custom styles replace the whole application stylesheet, including these rules.
set(base_style "${legacy}/interface/stylesheet.qss")
set(timeline_style "${CMAKE_CURRENT_LIST_DIR}/timeline.qss")
if(NOT CMAKE_SCRIPT_MODE_FILE)
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${base_style}" "${timeline_style}")
endif()
file(READ "${base_style}" base_qss)
file(READ "${timeline_style}" timeline_qss)
file(CONFIGURE OUTPUT "${out}/stylesheet.qss" CONTENT "${base_qss}\n${timeline_qss}" @ONLY)

function(vision_style_timeline source)
    # Local Qt styles override even more specific application rules. Drop the
    # old color-bearing literal styles in the staged timeline and its dialogs.
    # Leave dynamic curve colors, headings and layout-only rules intact.
    string(REGEX REPLACE "\n +([a-zA-Z_]+(->|[.]))?setStyleSheet\\(\"[^\"]*[: ]#[^\"]*\"([ \n\t]*\"[^\"]*\")*\\);" "" text "${text}")

    string(REPLACE [[notice->setStyleSheet(issue.isEmpty() ? "color:#aebfd4;" : "color:#ffc070;");]]
        [[notice->setStyleSheet(issue.isEmpty() ? "" : "font-weight:bold;");]] text "${text}")
    string(REPLACE [[notice->setStyleSheet(changed ? "color:#afc2d9;" : "color:#ffbf74;");]]
        [[notice->setStyleSheet(changed ? "" : "font-weight:bold;");]] text "${text}")

    if(source STREQUAL "timeline-editor.cpp")
        string(REPLACE "project.library = library;"
            [[setObjectName("visionTimeline");
            setStyleSheet("QPushButton {min-width:0; padding-left:4px; padding-right:4px;}"
                          "QListWidget#media::item {height:50px;}");
            project.library = library;]] text "${text}")
        string(REPLACE [[keys->bind("Export", "Render timeline"]]
            [[export_video->setObjectName("btnPrimary");
            keys->bind("Export", "Render timeline"]] text "${text}")
        # Keep the video surround black even when a custom theme replaces the application stylesheet.
        string(REPLACE [[monitor->setWordWrap(true);]]
            [[monitor->setObjectName("timelinePreview");
            monitor->setStyleSheet("QLabel#timelinePreview {background:#000000; color:#e6e6e6;}");
            monitor->setWordWrap(true);]] text "${text}")
        string(REPLACE [[scroll->viewport()->setStyleSheet("background:#141820;");]]
            [[scroll->setObjectName("timelineScroll");]] text "${text}")
        string(REPLACE [[chain->setStyleSheet("QListWidget {font-size:12px;} QListWidget::item {padding:2px 5px;}");]]
            [[chain->setStyleSheet("QListWidget::item {padding:2px 5px;}");]] text "${text}")
        string(REPLACE [[QPushButton {background:#245681; border-color:#5d92c9;}]]
            [[QPushButton {text-decoration:underline;}]] text "${text}")

        # The tracks and ruler are painted by hand. Read their neutral colors
        # from the themed dialog, keeping the clip and marker colors distinct.
        string(REPLACE [[p.fillRect(rect(), QColor("#12161d"));]]
            [[p.fillRect(rect(), window()->palette().window());]] text "${text}")
        string(REPLACE [[p.fillRect(ruler->rect(), QColor("#12161d"));]]
            [[p.fillRect(ruler->rect(), window()->palette().window());]] text "${text}")
        foreach(color adb9c6 58687a b2c0d1)
            string(REPLACE "p.setPen(QColor(\"#${color}\"));" "p.setPen(window()->palette().windowText().color());" text "${text}")
        endforeach()
    elseif(source STREQUAL "timeline-workspace.cpp")
        string(REPLACE "setWindowFlags(Qt::Widget);" [[setWindowFlags(Qt::Widget);
        setStyleSheet("QMainWindow::separator {width:6px; height:6px;}");]] text "${text}")
    elseif(source STREQUAL "timeline-automation.cpp")
        string(REPLACE [[painter.fillRect(event->rect(), QColor("#111722"));]]
            [[painter.fillRect(event->rect(), window()->palette().window());]] text "${text}")
    endif()
    if(source STREQUAL "timeline-editor.cpp" AND NOT text MATCHES "visionTimeline")
        message(FATAL_ERROR "Could not apply the application theme to the timeline editor")
    endif()
    set(text "${text}" PARENT_SCOPE)
endfunction()
