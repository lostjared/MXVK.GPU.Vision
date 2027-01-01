#pragma once

#include <QCoreApplication>
#include <QFileInfo>
#include <QString>

inline QString visionExecutable(const QString &command) {
    const QString sibling = QCoreApplication::applicationDirPath() + "/" + command;
    return QFileInfo(sibling).isExecutable() ? sibling : command;
}

// Resolve old defaults without changing the shared ACMX2 preferences.
inline QString visionConfiguredExecutable(const QString &saved) {
    const QFileInfo file(saved);
    if ((file.fileName() == "acmxvk" || file.fileName() == "acmxvk.exe") &&
        (file.isRelative() || !file.isExecutable())) {
#ifdef _WIN32
        return visionExecutable("mxvk-vision.exe");
#else
        return visionExecutable("mxvk-vision");
#endif
    }
    return saved;
}
