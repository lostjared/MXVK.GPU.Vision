#pragma once

#include <QDockWidget>
#include <QMainWindow>
#include <QMouseEvent>
#include <QResizeEvent>

namespace acmxvk::timeline {
    class TimelinePanelWidths final : public QObject {
      public:
        void apply(QMainWindow *workspace, const QList<QDockWidget *> &panels) {
            row = panels.mid(0, 3);
            workspace->installEventFilter(this);
            sizeRow(workspace);
        }

        bool restore(QMainWindow *workspace, const QByteArray &state, int version) {
            if (!workspace->restoreState(state, version))
                return false;
            workspace->removeEventFilter(this);
            return true;
        }

      private:
        QList<QDockWidget *> row;

        void sizeRow(QMainWindow *workspace) const {
            // Media 13.5%, monitor 70%, inspector 16.5%. Use weights above
            // the dock minimums so Qt can fit the row even on narrow screens.
            workspace->resizeDocks(row, {540, 2800, 660}, Qt::Horizontal);
        }

        bool eventFilter(QObject *object, QEvent *event) override {
            auto *workspace = static_cast<QMainWindow *>(object);
            if (event->type() == QEvent::MouseButtonPress) {
                // Let Qt keep the user's proportions after a separator drag.
                const auto *mouse = static_cast<QMouseEvent *>(event);
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
                const QPoint pos = mouse->position().toPoint();
#else
                const QPoint pos = mouse->pos();
#endif
                if (!workspace->childAt(pos) && pos.y() < row.front()->geometry().bottom())
                    workspace->removeEventFilter(this);
            } else if (event->type() == QEvent::Resize) {
                const auto *resize = static_cast<QResizeEvent *>(event);
                if (resize->oldSize().width() == resize->size().width())
                    return false;
                int previous = -1;
                for (auto *dock : row) {
                    if (dock->x() <= previous || dock->isFloating() || dock->isHidden() || workspace->dockWidgetArea(dock) != Qt::TopDockWidgetArea ||
                        !workspace->tabifiedDockWidgets(dock).isEmpty()) {
                        workspace->removeEventFilter(this);
                        return false;
                    }
                    previous = dock->x();
                }
                // Maximizing a small editor would otherwise magnify the
                // inspector's minimum width along with the other two panels.
                sizeRow(workspace);
            }
            return false;
        }
    };
} // namespace acmxvk::timeline
