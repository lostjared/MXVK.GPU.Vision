#ifndef ACMXVK_SOURCE_MANIFEST_HPP
#define ACMXVK_SOURCE_MANIFEST_HPP

#include "shader-manifest.hpp"
#include <QString>
#include <QStringList>

namespace acmx2 {
    struct AcmxvkSourceManifestResult {
        int fragmentCount = 0;
        int computeCount = 0;
        int customUniformCount = 0;
        QString outputPath;
    };

    /**
     * Scan an ACMXVK source tree and atomically generate its library.json.
     *
     * Fragment shaders are discovered recursively outside directories named
     * `compute`; compute shaders are discovered beneath a `compute` directory.
     * Imported slots and settings take precedence over generated defaults
     * and existing output metadata.
     */
    bool create_acmxvk_source_manifest(const QString &rootDirectory, const QString &outputPath, AcmxvkSourceManifestResult &result, QString &error, const CustomUniformMerge &imported = {});

    /**
     * Generate a source manifest from an explicit subset of files below root.
     * This preserves intentional manifest removals while adding a new shader.
     */
    bool create_acmxvk_source_manifest_for_shaders(const QString &rootDirectory, const QStringList &shaderFiles, const QString &outputPath, AcmxvkSourceManifestResult &result, QString &error);
} // namespace acmx2

#endif
