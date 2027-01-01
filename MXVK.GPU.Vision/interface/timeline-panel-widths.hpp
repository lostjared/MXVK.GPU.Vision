#pragma once

#include <QDockWidget>
#include <QMainWindow>
#include <QMouseEvent>
#include <QResizeEvent>
#include <QSettings>

namespace acmxvk::timeline {
    class TimelinePanelWidths final : public QObject {
      public:
        TimelinePanelWidths(QMainWindow *host, const QList<QDockWidget *> &panels, QSettings &store)
            : workspace(host), docks(panels), settings(store) {}

        void applyDefaults() {
            // Reset stops opening the saved preset without deleting it.
            settings.setValue("openSaved", false);
            follow(defaultWidths());
        }

        void save(const QString &key, int version) {
            const bool explicitSave = key == "saved";
            settings.setValue(key, workspace->saveState(version));
            if (explicitSave) {
                settings.setValue("openSaved", true);
                settings.setValue("geometry", workspace->window()->saveGeometry());
            }

            // Keep the original ratios when a narrow window temporarily forces
            // the inspector to its minimum width. A manual save captures what is visible.
            QVariantList sizes;
            if (standardRow()) {
                for (int i = 0; i < 3; ++i)
                    sizes.append(explicitSave || widths.isEmpty() ? docks[i]->width() : widths[i]);
            }
            settings.setValue(key + "Widths", sizes);
            if (explicitSave && !legacyState.isEmpty())
                stop();
        }

        bool restore(const QString &key, const QByteArray &state, int version) {
            if (!workspace->restoreState(state, version))
                return false;
            stop();
            if (!standardRow())
                return true;

            // Qt's state also contains pixel sizes. Restoring them before the
            // maximized window settles can make the inspector take half the row.
            QList<int> sizes;
            for (const auto &value : settings.value(key + "Widths").toList()) {
                const int size = value.toInt();
                if (size > 0 && size <= QWIDGETSIZE_MAX)
                    sizes.append(size);
            }
            if (sizes.size() == 3)
                follow(sizes);
            else if (key == "last")
                follow(defaultWidths()); // Older automatic sessions have no ratios.
            else {
                // Old saves only contain pixel sizes. Reapply them as the
                // editor grows through intermediate sizes on its way to maximized.
                legacyState = state;
                legacyVersion = version;
                workspace->installEventFilter(this);
            }
            return true;
        }

      private:
        QMainWindow *workspace;
        const QList<QDockWidget *> &docks;
        QSettings &settings;
        QList<int> widths;
        QByteArray legacyState;
        int legacyVersion = 0;

        static QList<int> defaultWidths() { return {540, 2800, 660}; } // 13.5%, 70%, 16.5%

        bool standardRow() const {
            int previous = -1;
            for (auto *dock : docks.mid(0, 3)) {
                if (dock->x() <= previous || dock->isFloating() || dock->isHidden() ||
                    workspace->dockWidgetArea(dock) != Qt::TopDockWidgetArea || !workspace->tabifiedDockWidgets(dock).isEmpty())
                    return false;
                previous = dock->x();
            }
            return true;
        }

        void follow(const QList<int> &sizes) {
            legacyState.clear();
            widths = sizes;
            workspace->installEventFilter(this);
            workspace->resizeDocks(docks.mid(0, 3), widths, Qt::Horizontal);
        }

        void stop() {
            workspace->removeEventFilter(this);
            widths.clear();
            legacyState.clear();
        }

        bool eventFilter(QObject *, QEvent *event) override {
            if (event->type() == QEvent::MouseButtonPress) {
                // Let Qt keep the user's proportions after a separator drag.
                const auto *mouse = static_cast<QMouseEvent *>(event);
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
                const QPoint pos = mouse->position().toPoint();
#else
                const QPoint pos = mouse->pos();
#endif
                if (!workspace->childAt(pos) && (!legacyState.isEmpty() || pos.y() < docks.front()->geometry().bottom()))
                    stop();
            } else if (event->type() == QEvent::Resize) {
                const auto *resize = static_cast<QResizeEvent *>(event);
                if (resize->oldSize().width() == resize->size().width())
                    return false;
                if (!standardRow()) {
                    stop();
                } else if (!legacyState.isEmpty()) {
                    if (resize->size().width() > resize->oldSize().width())
                        workspace->restoreState(legacyState, legacyVersion);
                } else {
                    workspace->resizeDocks(docks.mid(0, 3), widths, Qt::Horizontal);
                }
            }
            return false;
        }
    };
} // namespace acmxvk::timeline
