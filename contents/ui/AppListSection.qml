/*
 * MSP Menu: list of all apps under the pinned grid, A to Z or by category.
 * Uses the launcher's root model: row 2 is "All applications" (sorted, flat),
 * rows after it are the categories.
 */
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQml.Models
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "code/tools.js" as Tools

FocusScope {
    id: appSection

    signal navigateUp()
    signal navigateOut()

    readonly property int allAppsRow: 2
    readonly property bool byCategory: Plasmoid.configuration.appListMode === 1
    property int selectedCat: -1   // root-model row of the category shown on the right

    function activateFirst() {
        if (byCategory && catList.count > 0) {
            if (catList.currentIndex < 0) catList.currentIndex = 0;
            catList.forceActiveFocus();
            return;
        }
        if (listView.count > 0) {
            listView.currentIndex = 0;
            listView.positionViewAtBeginning();
            listView.forceActiveFocus();
        }
    }

    function sourceModel(cat) {
        return rootModel.modelForRow(cat);
    }

    function iconFor(cat, row) {
        var m = sourceModel(cat);
        return m ? m.data(m.index(row, 0), Qt.DecorationRole) : "";
    }

    function launch(cat, row) {
        var m = sourceModel(cat);
        if (m && "trigger" in m) {
            m.trigger(row, "", null);
            root.toggle();
        }
    }

    // Reads an app's named roles (favoriteId, url, actionList…) from a launcher model
    DelegateModel { id: probe; delegate: Item {} }
    function appData(cat, row) {
        probe.model = sourceModel(cat);
        var it = (row >= 0 && row < probe.items.count) ? probe.items.get(row) : null;
        return it ? it.model : null;
    }

    // Right-click menu for an app: its own actions plus add to / remove from favorites
    property int menuCat: -1
    property int menuRow: -1
    ActionMenu {
        id: actionMenu
        onActionClicked: (actionId, actionArgument) => {
            var close = Tools.triggerAction(appSection.sourceModel(appSection.menuCat), appSection.menuRow,
                                            actionId, actionArgument) === true;
            if (close) root.toggle();
        }
    }
    function openActionMenu(rowItem, cat, row, x, y) {
        var d = appData(cat, row);
        if (!d) return;
        var fid = d.favoriteId !== undefined && d.favoriteId !== null ? String(d.favoriteId) : "";
        menuCat = cat;
        menuRow = row;
        // Apps inside a pinned folder are managed from the folder, so no favorites entry here
        var favModel = (fid && !kicker.inFolder(fid)) ? kicker.globalFavorites : null;
        Tools.fillActionMenu(i18n, actionMenu, d.hasActionList ? d.actionList : [], favModel, fid);
        actionMenu.visualParent = rowItem;
        actionMenu.open(x, y);
    }

    // What the app is, e.g. "Manage your files" (empty if it doesn't say)
    function descriptionFor(cat, row) {
        var d = appData(cat, row);
        return d && d.description ? String(d.description) : "";
    }

    function letterFor(name) {
        var c = (name || "").charAt(0).toUpperCase();
        return (c.toLowerCase() !== c.toUpperCase()) ? c : "#";
    }

    function rebuildCategories() {
        cats.clear();
        for (var c = allAppsRow + 1; c < rootModel.count; c++) {
            var cm = sourceModel(c);
            if (!cm || cm.count === 0) continue;
            cats.append({ name: String(rootModel.data(rootModel.index(c, 0), Qt.DisplayRole)), cat: c });
        }
    }

    function selectCategory(c) {
        selectedCat = c;
        rebuildApps();
    }

    function rebuild() {
        if (byCategory) {
            rebuildCategories();
            var stillThere = false;
            for (var i = 0; i < cats.count; i++) if (cats.get(i).cat === selectedCat) stillThere = true;
            if (!stillThere) selectedCat = cats.count > 0 ? cats.get(0).cat : -1;
            for (var j = 0; j < cats.count; j++) if (cats.get(j).cat === selectedCat) catList.currentIndex = j;
        }
        rebuildApps();
    }

    function rebuildApps() {
        entries.clear();
        if (!byCategory) {
            var all = sourceModel(allAppsRow);
            if (!all) return;
            for (var i = 0; i < all.count; i++) {
                var name = all.data(all.index(i, 0), Qt.DisplayRole);
                entries.append({ name: String(name), description: descriptionFor(allAppsRow, i),
                                 group: letterFor(name), cat: allAppsRow, row: i });
            }
        } else if (selectedCat !== -1) {
            var cm = sourceModel(selectedCat);
            for (var r = 0; cm && r < cm.count; r++) {
                entries.append({ name: String(cm.data(cm.index(r, 0), Qt.DisplayRole)),
                                 description: descriptionFor(selectedCat, r), group: "", cat: selectedCat, row: r });
            }
        }
        listView.currentIndex = -1;
        listView.positionViewAtBeginning();
    }

    onByCategoryChanged: rebuild()

    // Lifted panel behind the whole section
    readonly property real pad: Kirigami.Units.smallSpacing * 2
    Rectangle {
        anchors.fill: parent
        z: -1
        radius: Kirigami.Units.cornerRadius * 3
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.045)
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)
    }

    ListModel { id: entries }
    ListModel { id: cats }

    // Thin divider between the categories and their apps
    Rectangle {
        visible: catList.visible
        width: 1
        anchors { top: catList.top; bottom: catList.bottom
                  topMargin: Kirigami.Units.smallSpacing; bottomMargin: Kirigami.Units.smallSpacing }
        x: catList.x + catList.width + (Kirigami.Units.largeSpacing - width) / 2
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.10)
    }

    // Categories pane (left), shown in Categories mode
    ListView {
        id: catList
        visible: appSection.byCategory
        anchors { left: parent.left; top: header.bottom; bottom: parent.bottom; topMargin: Kirigami.Units.smallSpacing
                  leftMargin: appSection.pad; bottomMargin: appSection.pad }
        width: visible ? Math.round((parent.width - 2 * appSection.pad) * 0.36) : 0
        clip: true
        model: cats
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        PC3.ScrollBar.vertical: PC3.ScrollBar { id: catBar }

        delegate: Item {
            id: catItem
            required property int index
            required property string name
            required property int cat
            // Leave room for the scrollbar so it doesn't sit on top of the rows
            width: ListView.view.width - (catBar.visible ? catBar.width + Kirigami.Units.smallSpacing : 0)
            height: Kirigami.Units.gridUnit * 2
            readonly property bool selected: appSection.selectedCat === catItem.cat
            property bool hovered: false

            // Open category: clear filled pill with an outline; hover: faint fill
            Rectangle {
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius * 2
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b,
                               catItem.selected ? 0.32 : (catItem.hovered || (catList.activeFocus && catItem.ListView.isCurrentItem) ? 0.10 : 0))
                border.width: catItem.selected ? 1 : 0
                border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.6)
                Behavior on color { ColorAnimation { duration: 90 } }
            }
            // Accent bar marking the open category
            Rectangle {
                width: 4
                height: parent.height * 0.6
                radius: width / 2
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                color: Kirigami.Theme.highlightColor
                visible: catItem.selected
            }
            RowLayout {
                anchors { fill: parent; leftMargin: Kirigami.Units.smallSpacing * 2; rightMargin: Kirigami.Units.smallSpacing }
                spacing: Kirigami.Units.mediumSpacing
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    source: rootModel.data(rootModel.index(catItem.cat, 0), Qt.DecorationRole)
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: catItem.name
                    elide: Text.ElideRight
                    font.weight: catItem.selected ? Font.DemiBold : Font.Normal
                    // Unselected categories a little quieter, so the open one stands out
                    opacity: catItem.selected || catItem.hovered ? 1 : 0.72
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: catItem.hovered = true
                onExited: catItem.hovered = false
                onClicked: {
                    catList.currentIndex = catItem.index;
                    appSection.selectCategory(catItem.cat);
                }
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right) {
                var c = cats.get(currentIndex);
                if (c) appSection.selectCategory(c.cat);
                if (event.key === Qt.Key_Right || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    listView.currentIndex = 0;
                    listView.forceActiveFocus();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Down && currentIndex < count - 1) {
                currentIndex++;
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                if (currentIndex > 0) currentIndex--;
                else appSection.navigateUp();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                appSection.navigateOut();
                event.accepted = true;
            }
        }
    }

    // Header: title and the A–Z / Categories switch
    RowLayout {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: appSection.pad; rightMargin: appSection.pad; topMargin: Kirigami.Units.smallSpacing }
        height: Kirigami.Units.gridUnit * 2

        PlasmaExtras.Heading {
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.55)
            level: 5
            font.letterSpacing: 1.0
            font.capitalization: Font.AllUppercase
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.DemiBold
            Layout.leftMargin: Kirigami.Units.smallSpacing
            text: i18n("Apps")
        }

        Item { Layout.fillWidth: true }

        PC3.ToolButton {
            text: i18n("A–Z")
            checked: !appSection.byCategory
            onClicked: Plasmoid.configuration.appListMode = 0
        }
        PC3.ToolButton {
            text: i18n("Categories")
            checked: appSection.byCategory
            onClicked: Plasmoid.configuration.appListMode = 1
        }
    }

    ListView {
        id: listView
        anchors { left: appSection.byCategory ? catList.right : parent.left; right: parent.right
                  top: header.bottom; bottom: parent.bottom
                  topMargin: Kirigami.Units.smallSpacing
                  leftMargin: appSection.byCategory ? Kirigami.Units.largeSpacing : appSection.pad
                  rightMargin: appSection.pad; bottomMargin: appSection.pad }
        clip: true
        focus: true
        model: entries
        currentIndex: -1
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        keyNavigationWraps: false

        PC3.ScrollBar.vertical: PC3.ScrollBar { id: appBar }

        section.property: appSection.byCategory ? "" : "group"
        section.criteria: ViewSection.FullString
        section.delegate: PC3.Label {
            required property string section
            width: ListView.view.width
            topPadding: Kirigami.Units.mediumSpacing
            bottomPadding: Kirigami.Units.smallSpacing
            leftPadding: Kirigami.Units.smallSpacing * 2
            text: section
            font.weight: Font.DemiBold
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: Kirigami.Theme.highlightColor
        }

        delegate: Item {
            id: rowItem
            required property int index
            required property string name
            required property string description
            required property int cat
            required property int row

            width: ListView.view.width - (appBar.visible ? appBar.width + Kirigami.Units.smallSpacing : 0)
            height: Kirigami.Units.gridUnit * 2

            readonly property bool active: ListView.isCurrentItem

            Rectangle {
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius * 2
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.16)
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.35)
                opacity: rowItem.active ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 90 } }
            }

            RowLayout {
                anchors { fill: parent; leftMargin: Kirigami.Units.smallSpacing * 2; rightMargin: Kirigami.Units.smallSpacing * 2 }
                spacing: Kirigami.Units.mediumSpacing
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    source: appSection.iconFor(rowItem.cat, rowItem.row)
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: rowItem.name
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            // Used as kicker.dragSource while this row is dragged to the pinned grid
            property string favoriteId: ""

            // On hover: the app's name and what it is
            PlasmaCore.ToolTipArea {
                anchors.fill: parent
                active: root.visible && !kicker.dragSource && !actionMenu.opened
                mainText: rowItem.name
                subText: rowItem.description

                // Inside the tooltip area: a MouseArea on top of it would take the hover
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    // Dragging a row drags the app (to pin it), instead of scrolling the list
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    property int pressX: -1
                    property int pressY: -1
                    onEntered: listView.currentIndex = rowItem.index
                    onExited: if (listView.currentIndex === rowItem.index && !actionMenu.opened) listView.currentIndex = -1
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            listView.currentIndex = rowItem.index;
                            appSection.openActionMenu(rowItem, rowItem.cat, rowItem.row, mouse.x, mouse.y);
                            pressX = pressY = -1;
                        } else {
                            pressX = mouse.x;
                            pressY = mouse.y;
                        }
                    }
                    onPositionChanged: mouse => {
                        if (pressX === -1 || !dragHelper.isDrag(pressX, pressY, mouse.x, mouse.y)) return;
                        pressX = pressY = -1;
                        var d = appSection.appData(rowItem.cat, rowItem.row);
                        if (!d || !d.favoriteId) return;
                        rowItem.favoriteId = String(d.favoriteId);
                        // Set before starting, so the popup knows a drag is in progress
                        kicker.dragSource = rowItem;
                        dragHelper.startDrag(kicker, d.url, d.decoration);
                    }
                    onReleased: mouse => {
                        // pressX is cleared once a drag starts, so a drag doesn't also launch the app
                        if (mouse.button === Qt.LeftButton && pressX !== -1 && containsMouse)
                            appSection.launch(rowItem.cat, rowItem.row);
                        pressX = pressY = -1;
                    }
                }
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                var e = entries.get(currentIndex);
                if (e) appSection.launch(e.cat, e.row);
                event.accepted = true;
            } else if (event.key === Qt.Key_Left && appSection.byCategory) {
                currentIndex = -1;
                catList.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_Up && currentIndex <= 0) {
                currentIndex = -1;
                appSection.navigateUp();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                currentIndex = -1;
                appSection.navigateOut();
                event.accepted = true;
            }
        }
    }
}
