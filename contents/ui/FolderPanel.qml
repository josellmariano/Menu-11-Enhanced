/*
 * MSP Menu: an open folder, shown over the menu. Name can be edited; apps can be
 * launched or moved back out to the pinned grid.
 */
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Effects
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

Item {
    id: panel

    property string anchorId: ""
    readonly property var folder: anchorId ? kicker.folderFor(anchorId) : null
    readonly property bool isOpen: anchorId !== "" && folder !== null

    signal closed()

    // Where the folder tile is (panel coordinates); the card opens next to it and grows from it
    property point origin: Qt.point(width / 2, height / 2)
    property real tileBottom: height / 2
    property real tileTop: height / 2

    function openFrom(id, tile) {
        if (tile) {
            var c = tile.mapToItem(panel, tile.width / 2, tile.height / 2);
            origin = Qt.point(c.x, c.y);
            tileTop = tile.mapToItem(panel, 0, 0).y;
            tileBottom = tile.mapToItem(panel, 0, tile.height).y;
        } else {
            origin = Qt.point(width / 2, height / 2);
            tileTop = tileBottom = height / 2;
        }
        anchorId = id;
    }

    // Typing that reached the menu while the folder is open goes into the name
    function focusName() { nameField.forceActiveFocus(); }
    function typeText(t) {
        focusName();
        if (nameField.selectedText.length > 0) nameField.remove(nameField.selectionStart, nameField.selectionEnd);
        nameField.insert(nameField.cursorPosition, t);
    }
    function backspaceText() {
        focusName();
        if (nameField.selectedText.length > 0) nameField.remove(nameField.selectionStart, nameField.selectionEnd);
        else if (nameField.cursorPosition > 0) nameField.remove(nameField.cursorPosition - 1, nameField.cursorPosition);
    }

    // Save the name (Enter), wherever keyboard focus happens to be
    function commitName() {
        kicker.renameFolder(anchorId, nameField.text);
        nameField.deselect();
        card.forceActiveFocus();   // leave the name field, but keep focus inside the folder
    }

    function close() {
        if (nameField.activeFocus) kicker.renameFolder(anchorId, nameField.text);
        anchorId = "";
        closed();
    }

    visible: opacity > 0
    opacity: isOpen ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    // Folder disappeared (last app moved out): close
    onFolderChanged: if (anchorId !== "" && !folder) close()

    // Dim the menu behind; clicking it closes the folder
    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.cornerRadius * 3
        color: Qt.rgba(0, 0, 0, 0.22)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true   // block hover too, or the grid underneath grabs keyboard focus
            onClicked: panel.close()
        }
    }

    Rectangle {
        id: card
        // As wide as its apps need (2 to 4 per row), never wider than the menu allows
        readonly property int columns: Math.max(2, Math.min(4, appsGrid.count))
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 4,
                        Math.max(appsGrid.cellWidth * columns, Kirigami.Units.gridUnit * 14) + Kirigami.Units.gridUnit * 2)
        height: Math.min(parent.height - Kirigami.Units.gridUnit * 4,
                         nameField.height + appsGrid.contentHeight + Kirigami.Units.gridUnit * 2 + Kirigami.Units.largeSpacing)
        // Centered on the folder tile, just below it (or above if there's no room), kept inside the menu
        readonly property real edge: Kirigami.Units.gridUnit
        x: Math.max(edge, Math.min(panel.width - width - edge, panel.origin.x - width / 2))
        y: (panel.tileBottom + Kirigami.Units.smallSpacing + height <= panel.height - edge)
           ? panel.tileBottom + Kirigami.Units.smallSpacing
           : Math.max(edge, panel.tileTop - Kirigami.Units.smallSpacing - height)
        radius: Kirigami.Units.cornerRadius * 4
        // Slightly lifted from the menu's own color, with a soft shadow, so it floats above it
        color: Qt.tint(Kirigami.Theme.backgroundColor,
                       Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.05))
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.10)
        layer.enabled: panel.visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.45)
            shadowBlur: 1.0
            shadowVerticalOffset: Kirigami.Units.smallSpacing * 2
            autoPaddingEnabled: true
        }
        // Grow out of the folder tile
        transform: Scale {
            origin.x: panel.origin.x - card.x
            origin.y: panel.origin.y - card.y
            xScale: panel.isOpen ? 1 : 0.4
            yScale: panel.isOpen ? 1 : 0.4
            Behavior on xScale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on yScale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        // Swallow clicks and hover so they don't reach the menu underneath
        MouseArea { anchors.fill: parent; hoverEnabled: true }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.gridUnit
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.fillWidth: true
                PC3.TextField {
                    id: nameField
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    font.weight: Font.DemiBold
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2
                    hoverEnabled: true
                    text: panel.folder ? panel.folder.name : ""
                    placeholderText: i18n("Folder name")
                    // Keep the selection if focus briefly moves away, so typing replaces it
                    persistentSelection: true
                    // Looks like a title; a soft background appears when hovering or editing
                    background: Rectangle {
                        radius: Kirigami.Units.cornerRadius * 2
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b,
                                       nameField.activeFocus ? 0.08 : (nameField.hovered ? 0.05 : 0))
                        Behavior on color { ColorAnimation { duration: 100 } }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                                      leftMargin: parent.radius; rightMargin: parent.radius }
                            height: 2
                            radius: 1
                            color: Kirigami.Theme.highlightColor
                            opacity: nameField.activeFocus ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 100 } }
                        }
                    }
                    onAccepted: panel.commitName()
                    onEditingFinished: kicker.renameFolder(panel.anchorId, text)
                    Keys.onEscapePressed: panel.close()
                }
                PC3.ToolButton {
                    icon.name: "object-ungroup"
                    icon.width: Kirigami.Units.iconSizes.small
                    icon.height: Kirigami.Units.iconSizes.small
                    opacity: hovered ? 1 : 0.55
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                    display: AbstractButton.IconOnly
                    text: i18n("Ungroup")
                    PC3.ToolTip.text: i18n("Put all apps back in the pinned grid")
                    PC3.ToolTip.visible: hovered
                    PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: { kicker.ungroupFolder(panel.anchorId); panel.close(); }
                }
            }

            GridView {
                id: appsGrid
                // Centered block of apps, as wide as its columns
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: cellWidth * Math.max(1, Math.min(Math.floor((card.width - Kirigami.Units.gridUnit * 2) / cellWidth), count))
                Layout.fillHeight: true
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                cellWidth: root.cellSizeWidth
                cellHeight: root.cellSizeHeight
                model: panel.folder ? panel.folder.apps : []

                delegate: Item {
                    id: tile
                    required property var modelData
                    readonly property var info: kicker.appInfo(modelData)
                    width: appsGrid.cellWidth
                    height: appsGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: Kirigami.Units.cornerRadius * 2
                        color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.35)
                        opacity: tileMouse.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 90 } }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Icon {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            Layout.preferredWidth: root.iconSize
                            Layout.preferredHeight: root.iconSize
                            source: tile.info ? tile.info.icon : "application-x-executable"
                            scale: tileMouse.containsMouse ? 1.08 : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                        PC3.Label {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: tile.info ? tile.info.name : kicker.shortId(tile.modelData)
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton
                        onClicked: {
                            kicker.launchApp(tile.modelData);
                            panel.close();
                            root.toggle();
                        }
                    }

                    // Move this app out of the folder, back into the pinned grid
                    PC3.ToolButton {
                        anchors { top: parent.top; right: parent.right }
                        visible: tileMouse.containsMouse || hovered
                        icon.name: "list-remove"
                        icon.width: Kirigami.Units.iconSizes.small
                        icon.height: Kirigami.Units.iconSizes.small
                        display: AbstractButton.IconOnly
                        text: i18n("Move out of folder")
                        PC3.ToolTip.text: text
                        PC3.ToolTip.visible: hovered
                        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                        onClicked: {
                            var a = kicker.removeFromFolder(panel.anchorId, tile.modelData);
                            if (a === "") panel.close(); else panel.anchorId = a;
                        }
                    }
                }
            }
        }
    }
}
