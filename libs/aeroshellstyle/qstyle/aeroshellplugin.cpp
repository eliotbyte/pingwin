// SPDX-License-Identifier: LGPL-2.1-or-later

#include <QStylePlugin>

#include "aeroshellproxystyle.h"

using namespace Qt::StringLiterals;

namespace
{

class AeroshellPlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "aeroshell.json")

public:
    QStyle *create(const QString &key) override
    {
        if (key.compare(u"aeroshell"_s, Qt::CaseInsensitive) == 0) {
            return new Aeroshell::ProxyStyle;
        }
        return nullptr;
    }
};

} // namespace

#include "aeroshellplugin.moc"
