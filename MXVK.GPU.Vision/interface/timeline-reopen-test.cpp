#include "timeline-workspace.hpp"
#include <QApplication>
#include <QLabel>
#include <QMenu>
#include <QTemporaryDir>

using acmxvk::timeline::TimelineWorkspace;

int main(int argc, char **argv) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QApplication app(argc, argv);
    QTemporaryDir dir;
    if (!dir.isValid())
        return 1;
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, dir.path());

    // Recreate the workspace for each open. The initial, narrow editor forces
    // minimum widths before the maximized window reaches its final size.
    for (int session = 0; session < 5; ++session) {
        TimelineWorkspace host(new QWidget, new QWidget, new QWidget, new QWidget);
        auto *media = host.findChild<QDockWidget *>("timelineMedia");
        auto *monitor = host.findChild<QDockWidget *>("timelineMonitor");
        auto *inspector = host.findChild<QDockWidget *>("timelineInspector");
        if (!media || !monitor || !inspector)
            return 2;
        media->widget()->setMinimumWidth(202);
        monitor->widget()->setMinimumWidth(355);
        inspector->widget()->setMinimumWidth(365);
        QLabel status;
        auto *menu = host.create_menu(&status);
        const auto trigger = [menu](const QString &name) {
            for (auto *action : menu->actions()) {
                if (action->text() == name) {
                    action->trigger();
                    return true;
                }
            }
            return false;
        };
        host.resize(1320, 750);
        host.show();
        app.processEvents();
        host.resize(3818, 1800);
        app.processEvents();

        const bool saved = session == 2 || session == 3;
        const int left = saved ? 595 : 514;
        const int right = saved ? 554 : 628;
        if (qAbs(media->width() - left) > 4 || qAbs(inspector->width() - right) > 4) {
            qWarning("Session %d: unexpected widths %d / %d", session, media->width(), inspector->width());
            return 3;
        }
        if (session == 1) {
            host.resizeDocks({media, monitor, inspector}, {595, 2657, 554}, Qt::Horizontal);
            app.processEvents();
            if (!trigger("Save layout"))
                return 4;
            // Closing with different widths must not replace the saved preset.
            host.resizeDocks({media, monitor, inspector}, {1070, 1836, 900}, Qt::Horizontal);
            app.processEvents();
        }
        if (session == 3 && !trigger("Reset to default"))
            return 5;
        host.save_session();
    }
    return 0;
}
