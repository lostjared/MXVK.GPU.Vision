#pragma once

#include "shader-manifest.hpp"
#include "timeline.hpp"
#include <QDir>
#include <QTreeWidget>

namespace acmxvk::timeline {
    class ShaderTree : public QTreeWidget {
      public:
        ShaderTree() {
            setHeaderHidden(true);
            setRootIsDecorated(false);
            setExpandsOnDoubleClick(false);
            setUniformRowHeights(true);
            setIndentation(16);
            setStyleSheet("QTreeWidget::item {height:18px; padding:0px 4px;}");
            setMinimumHeight(78);
            setAccessibleName("Shader libraries");
            setTextElideMode(Qt::ElideMiddle);
            connect(this, &QTreeWidget::itemClicked, this, [](QTreeWidgetItem *item) {
                if (!item->parent())
                    item->setExpanded(!item->isExpanded());
            });
            connect(this, &QTreeWidget::itemExpanded, this, [this](QTreeWidgetItem *item) { arrow(item); });
            connect(this, &QTreeWidget::itemCollapsed, this, [this](QTreeWidgetItem *item) { arrow(item); });
        }

        QStringList load(const Project &project, QString &error, const QString &preferred = {}) {
            clear();
            error.clear();
            QStringList passes;
            const auto libraries = project.shader_libraries();
            const QString active = libraries.isEmpty() || libraries.contains(preferred) ? preferred : libraries.firstKey();
            for (auto it = libraries.cbegin(); it != libraries.cend(); ++it) {
                const auto &prefix = it.key();
                const QString label = prefix.isEmpty() ? library_label(it.value()) : prefix.mid(1, prefix.size() - 2);
                auto *root = new QTreeWidgetItem(this);
                root->setData(0, Qt::UserRole, prefix);
                root->setToolTip(0, QDir::toNativeSeparators(it.value()));
                auto font = root->font(0);
                font.setBold(true);
                root->setFont(0, font);
                QStringList entries;
                QString issue;
                if (acmx2::load_shader_manifest(it.value(), entries, issue)) {
                    for (const auto &file : entries) {
                        if (!file.endsWith(".spv", Qt::CaseInsensitive))
                            continue;
                        passes.append(prefix + file);
                        auto *leaf = new QTreeWidgetItem(root, {file});
                        leaf->setData(0, Qt::UserRole, passes.last());
                        leaf->setToolTip(0, QDir::toNativeSeparators(QDir(it.value()).filePath(file)));
                    }
                }
                if (!root->childCount()) {
                    error = issue.isEmpty() ? "Build the source library with Playback > Build first." : issue;
                    root->setToolTip(0, error);
                }
                root->setData(0, Qt::UserRole + 1, label);
                root->setExpanded(prefix == active);
                arrow(root);
            }
            return passes;
        }

        QString selected_pass() const {
            const auto *item = currentItem();
            return item && item->parent() && !item->isHidden() && item->parent()->isExpanded() ? item->data(0, Qt::UserRole).toString() : QString();
        }

        int filter(const QString &query) {
            QTreeWidgetItem *first = nullptr, *best = nullptr;
            int count = 0;
            for (int i = 0; i < topLevelItemCount(); ++i) {
                auto *root = topLevelItem(i);
                const int before = count;
                for (int j = 0; j < root->childCount(); ++j) {
                    auto *leaf = root->child(j);
                    const bool match = query.isEmpty() || leaf->text(0).contains(query, Qt::CaseInsensitive);
                    leaf->setHidden(!match);
                    if (!match)
                        continue;
                    ++count;
                    if (!first && (root->isExpanded() || !query.isEmpty()))
                        first = leaf;
                    if (!best && !query.isEmpty() && leaf->text(0).compare(query, Qt::CaseInsensitive) == 0)
                        best = leaf;
                }
                root->setHidden(!query.isEmpty() && count == before);
                if (count != before && !query.isEmpty())
                    root->setExpanded(true);
            }
            setCurrentItem(best ? best : first);
            if (currentItem())
                scrollToItem(currentItem(), QAbstractItemView::PositionAtCenter);
            return count;
        }

      private:
        void arrow(QTreeWidgetItem *item) {
            const QString marker = item->isExpanded() ? QStringLiteral("\u25bc  ") : QStringLiteral("\u25b6  ");
            item->setText(0, marker + item->data(0, Qt::UserRole + 1).toString() + "  (" + QString::number(item->childCount()) + ")");
        }
    };
} // namespace acmxvk::timeline
