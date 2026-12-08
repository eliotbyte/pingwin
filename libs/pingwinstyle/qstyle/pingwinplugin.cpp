// SPDX-License-Identifier: LGPL-2.1-or-later

#include <QStylePlugin>

#include "pingwinproxystyle.h"

using namespace Qt::StringLiterals;

namespace
{

class PingwinPlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "pingwin.json")

public:
    QStyle *create(const QString &key) override
    {
        if (key.compare(u"pingwin"_s, Qt::CaseInsensitive) == 0) {
            return new Pingwin::ProxyStyle;
        }
        return nullptr;
    }
};

} // namespace

#include "pingwinplugin.moc"
