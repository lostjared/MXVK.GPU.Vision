#pragma once

#include "version_info.hpp"
#include <QApplication>
#include <QDir>
#include <QStandardPaths>

inline void initializeVision(QApplication &app) {
    app.setApplicationDisplayName("MXVK GPU Vision");
    app.setApplicationVersion(VERSION_INFO);
    app.setDesktopFileName("io.github.lostjared.MXVK.GPU.Vision");

    // Continue using existing timeline presets and local packs on upgrades.
    // Fresh installs get Qt's mxvk-gui data directory.
    const auto previous = QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation))
                              .filePath("acmx2_interface");
    if (QDir(previous).exists() && !QDir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)).exists())
        app.setApplicationName("acmx2_interface");
}
