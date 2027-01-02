#ifndef LIBRARY_BUILDER_HPP
#define LIBRARY_BUILDER_HPP

/**
 * @file library-builder.hpp
 * @brief Dialog for assembling portable shader libraries.
 */

#include "shader-manifest.hpp"
#include <QDialog>
#include <QSet>
#include <QStringList>

class QCheckBox;
class QLabel;
class QListWidget;
class QPushButton;

/**
 * @brief Builds an ordered library from fragment and compute shader files.
 */
class LibraryBuilderDialog : public QDialog {
    Q_OBJECT

  public:
    explicit LibraryBuilderDialog(acmx2::Backend backend, QWidget *parent = nullptr);
    /// @brief Return the backend whose source format this dialog exports.
    acmx2::Backend selectedBackend() const;
    /// @brief Import a shader folder using the current subfolder option.
    void addDirectory(const QString &directory);
    /// @brief Snapshot the slider layout for export in folder import order.
    acmx2::CustomUniformMerge mergedUniforms() const;

  signals:
    /// @brief Emitted after a complete library has been exported successfully.
    void libraryExported(const QString &directory);

  private slots:
    void addFiles();
    void addFolder();
    void openLibrary();
    void removeSelected();
    void clearShaders();
    void exportLibrary();
    void updateControls();

  private:
    struct UniformPack {
        QString directory;
        QSet<QString> sources;
        QList<acmx2::CustomUniformDefinition> uniforms;
    };
    bool importUniforms(const QString &directory, const QStringList &files, bool replace);
    bool addShader(const QString &filePath, bool showErrors = true);
    int addShaderFiles(const QStringList &filePaths);
    QString shaderFilter() const;
    QStringList selectedSourcePaths() const;

    QList<UniformPack> uniformPacks;
    QListWidget *shaderList = nullptr;
    QLabel *summaryLabel = nullptr;
    QCheckBox *recursiveCheck = nullptr;
    QPushButton *removeButton = nullptr;
    QPushButton *exportButton = nullptr;
    bool exportInProgress = false;
    acmx2::Backend backend;
};

#endif
