#pragma once

#include "version_info.hpp"
#include <QApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>

inline void initializeVision(QApplication &app) {
    app.setApplicationDisplayName("MXVK GPU Vision");
    app.setApplicationVersion(VERSION_INFO);
    app.setDesktopFileName("io.github.lostjared.MXVK.GPU.Vision");

#ifdef Q_OS_MACOS
    const auto executables = QCoreApplication::applicationDirPath();
    const auto icd = QDir(executables).absoluteFilePath("../Resources/vulkan/icd.d/MoltenVK_icd.json");
    if (QFileInfo(icd).isFile()) {
        const auto path = qgetenv("PATH");
        qputenv("PATH", QFile::encodeName(executables) + (path.isEmpty() ? QByteArray() : ":" + path));
        if (qEnvironmentVariableIsEmpty("VK_DRIVER_FILES") && qEnvironmentVariableIsEmpty("VK_ICD_FILENAMES"))
            qputenv("VK_DRIVER_FILES", QFile::encodeName(QDir::cleanPath(icd)));
    }
#endif

    // Continue using existing timeline presets and local packs on upgrades.
    app.setApplicationName("mxvk-gui");
    const auto previous = QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation))
                              .filePath("acmx2_interface");
    if (QDir(previous).exists() && !QDir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)).exists())
        app.setApplicationName("acmx2_interface");
}
