#include "library-builder.hpp"
#include "acmxvk-source-manifest.hpp"

#include <QAbstractButton>
#include <QApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QListWidget>
#include <QMessageBox>
#include <QTemporaryDir>
#include <QTimer>

namespace {
    bool write_file(const QString &path, const QByteArray &contents) {
        QFile file(path);
        return QDir().mkpath(QFileInfo(path).absolutePath()) && file.open(QIODevice::WriteOnly) && file.write(contents) == contents.size();
    }

    QString add_with_reply(LibraryBuilderDialog &builder, const QString &directory, QMessageBox::StandardButton reply) {
        QString warning;
        QTimer timer;
        QObject::connect(&timer, &QTimer::timeout, [&] {
            if (auto *box = qobject_cast<QMessageBox *>(QApplication::activeModalWidget())) {
                warning = box->text();
                if (auto *button = box->button(reply))
                    button->click();
                else
                    box->reject();
            }
        });
        timer.start(10);
        builder.addDirectory(directory);
        return warning;
    }
}

int main(int argc, char **argv) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QApplication app(argc, argv);
    QTemporaryDir temporary;
    if (!temporary.isValid())
        return 1;
    const QString first = temporary.path() + "/packs/Z";
    const QString second = temporary.path() + "/packs/A";
    const QString output = temporary.path() + "/output";
    if (!write_file(first + "/z.frag", "#define local_phase ext.custom_uniforms[0].x\n") ||
        !write_file(first + "/library.json", R"({"shaders":["z.frag"],"custom_uniforms":{
            "knob":{"slot":0,"minimum":-2,"maximum":4,"step":0.25,"value":1.5},"gain":{"slot":1,"value":0.8}}})") ||
        !write_file(second + "/compute/a.comp", "#define other ext.custom_uniforms[0].x\n") ||
        !write_file(second + "/library.json", R"({"shaders":["compute/a.comp"],"custom_uniforms":{
            "other":{"slot":0},"gain":{"slot":1,"value":0.3},"extra":{"slot":2,"value":0.6}}})"))
        return 2;

    LibraryBuilderDialog builder(acmx2::Backend::Acmxvk);
    auto *list = builder.findChild<QListWidget *>();
    builder.addDirectory(first);
    if (!list || list->count() != 1 || builder.mergedUniforms().uniforms.size() != 2)
        return 3;
    const QString warning = add_with_reply(builder, second, QMessageBox::Cancel);
    if (!warning.contains("other") || !warning.contains("gain") || list->count() != 1 || builder.mergedUniforms().uniforms.size() != 2)
        return 4;
    if (add_with_reply(builder, second, QMessageBox::Yes).isEmpty() || list->count() != 2)
        return 5;

    // A shader alias from the second pack cannot replace the first slot.
    // Sliders defined only in JSON must also survive manifest generation.
    acmx2::AcmxvkSourceManifestResult result;
    QString error;
    QList<acmx2::CustomUniformDefinition> saved;
    if (!acmx2::create_acmxvk_source_manifest(temporary.path() + "/packs", output + "/library.json", result, error, builder.mergedUniforms()) ||
        !acmx2::load_custom_uniforms(output, saved, error) || saved.size() != 3)
        return 6;
    const auto &knob = saved.at(0);
    if (knob.name != "knob" || knob.minimum != -2 || knob.maximum != 4 || knob.step != 0.25 || knob.value != 1.5 ||
        saved.at(1).name != "gain" || saved.at(1).value != 0.8 || saved.at(2).name != "extra" || saved.at(2).slot != 2)
        return 7;

    list->item(1)->setSelected(true); // z.frag sorts last even though it was imported first.
    QMetaObject::invokeMethod(&builder, "removeSelected");
    const auto remaining = builder.mergedUniforms().uniforms;
    if (remaining.size() != 3 || remaining.at(0).name != "other" || remaining.at(1).value != 0.3)
        return 8;
    list->selectAll();
    QMetaObject::invokeMethod(&builder, "removeSelected");
    if (!builder.mergedUniforms().uniforms.isEmpty())
        return 9;
    if (add_with_reply(builder, temporary.path() + "/packs", QMessageBox::Cancel).isEmpty() || list->count() != 0)
        return 10;

    // OpenGL binds by name, so unrelated controls sharing a slot can coexist.
    acmx2::CustomUniformMerge gl;
    const QList<acmx2::CustomUniformDefinition> implicit = {{"amount", 0, 2, 0.5, 1}};
    if (gl.add(implicit, acmx2::Backend::Acmx2) || gl.add(implicit, acmx2::Backend::Acmx2) ||
        !gl.add(remaining, acmx2::Backend::Acmx2) || !gl.conflicts.isEmpty())
        return 11;
    if (!acmx2::create_shader_manifest(output, acmx2::ShaderManifestFormat::Json, {"a.glsl"}, error, gl.uniforms) ||
        !acmx2::load_custom_uniforms(output, saved, error) || saved.size() != 4 || saved.at(0).name != "amount" ||
        saved.at(1).name != "other" || saved.at(1).slot != 1 || saved.at(3).value != 0.6)
        return 12;
    return 0;
}
