// SPDX-License-Identifier: GPL-2.0-or-later

// Right-click on the empty part of the panel: the taskbar settings, as Windows
// has them. The set is the same in every style; the values start from the
// style's own defaults (docs/experience/taskbar-settings.md).
import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

PC3.Menu {
    id: menu

    // The panel's ContainmentItem.
    required property var panelRoot

    property bool labels: false
    property bool search: true
    property int thickness: 40

    // The plasmoid of an applet by its plugin name, or null.
    function appletOf(type) {
        const model = panelRoot ? panelRoot.appletsModel : null;
        if (!model) {
            return null;
        }
        for (let i = 0; i < model.count; ++i) {
            const item = model.get(i);
            const applet = item ? item.applet : null;
            if (applet && applet.plasmoid && applet.plasmoid.pluginName === type) {
                return applet.plasmoid;
            }
        }
        return null;
    }

    function readState() {
        const tasks = appletOf("io.gitgud.wackyideas.seventasks");
        labels = tasks ? tasks.configuration.showLabels === true : false;
        const start = appletOf("io.gitgud.wackyideas.SevenStart");
        search = start ? start.configuration.showSearch !== false : true;
        thickness = Plasmoid.configuration.panelThickness || 40;
    }

    function write(applet, key, value) {
        if (!applet) {
            return;
        }
        applet.configuration[key] = value;
        applet.configuration.writeConfig();
    }

    onAboutToShow: readState()

    PC3.MenuItem {
        text: i18n("Show labels on task buttons")
        checkable: true
        checked: menu.labels
        onToggled: {
            menu.labels = checked;
            menu.write(menu.appletOf("io.gitgud.wackyideas.seventasks"), "showLabels", checked);
        }
    }

    PC3.MenuItem {
        text: i18n("Search box in the Start menu")
        checkable: true
        checked: menu.search
        onToggled: {
            menu.search = checked;
            menu.write(menu.appletOf("io.gitgud.wackyideas.SevenStart"), "showSearch", checked);
        }
    }

    PC3.MenuSeparator {}

    PC3.MenuItem {
        text: i18n("Taskbar height")
        enabled: false
    }

    PC3.MenuItem {
        text: i18n("Thin")
        checkable: true
        checked: menu.thickness <= 32
        onTriggered: {
            Plasmoid.configuration.panelThickness = 30;
            Plasmoid.configuration.writeConfig();
            menu.panelRoot.panel.thickness = 30;
        }
    }

    PC3.MenuItem {
        text: i18n("Normal")
        checkable: true
        checked: menu.thickness > 32 && menu.thickness < 44
        onTriggered: {
            Plasmoid.configuration.panelThickness = 40;
            Plasmoid.configuration.writeConfig();
            menu.panelRoot.panel.thickness = 40;
        }
    }

    PC3.MenuItem {
        text: i18n("Large")
        checkable: true
        checked: menu.thickness >= 44
        onTriggered: {
            Plasmoid.configuration.panelThickness = 48;
            Plasmoid.configuration.writeConfig();
            menu.panelRoot.panel.thickness = 48;
        }
    }
}
