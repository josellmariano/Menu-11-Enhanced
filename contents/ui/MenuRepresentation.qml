/***************************************************************************
 *   Copyright (C) 2014 by Weng Xuetian <wengxt@gmail.com>
 *   Copyright (C) 2013-2017 by Eike Hein <hein@kde.org>                   *
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 2 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 *   This program is distributed in the hope that it will be useful,       *
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of        *
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the         *
 *   GNU General Public License for more details.                          *
 *                                                                         *
 *   You should have received a copy of the GNU General Public License     *
 *   along with this program; if not, write to the                         *
 *   Free Software Foundation, Inc.,                                       *
 *   51 Franklin Street, Fifth Floor, Boston, MA  02110-1301  USA .        *
 ***************************************************************************/

import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components 3.0 as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.kquickcontrolsaddons

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

PlasmaCore.Dialog {
    id: root
    // Glass: the standard popup background already asks KWin to blur what's behind it, but most
    // Plasma styles paint it opaque. So we fade the theme's own background item, which keeps the
    // blur and the shadow. If that item can't be found, we fall back to drawing our own (glassTint).
    readonly property real backgroundOpacity: Plasmoid.configuration.backgroundOpacity / 100
    property bool themeBackgroundFound: false
    readonly property bool customBackground: backgroundOpacity < 1 && !themeBackgroundFound
    backgroundHints: customBackground ? PlasmaCore.Dialog.NoBackground : PlasmaCore.Dialog.StandardBackground

    function applyGlass() {
        var found = false;
        var kids = root.contentItem ? root.contentItem.children : [];
        for (var i = 0; i < kids.length; i++) {
            var k = kids[i];
            if (k === rootItem) continue;
            if (rootItem.parent === k) continue; // never fade the menu itself
            // Theme frame shades its border and middle differently, which reads as a thick
            // border. Hide it (KWin's blur and shadow stay) and draw one even tint instead.
            k.opacity = backgroundOpacity < 1 ? 0 : 1;
            found = true;
        }
        themeBackgroundFound = found;
    }
    onBackgroundOpacityChanged: applyGlass()
    objectName: "popupWindow"
    flags: Qt.WindowStaysOnTopHint
    // Always floating, so all four corners are rounded (popups attached to a panel square off
    // that side). Where it appears on screen is worked out separately, in popupPosition().
    location: PlasmaCore.Types.Floating
    // Stay open while dragging: starting a drag can deactivate the popup on Wayland,
    // and hiding it mid-drag leaves the drag stuck.
    hideOnWindowDeactivate: !kicker.dragSource

    // Ensure minimum dimensions to prevent empty dialog error
    width: rootItem.menuWidth
    height: rootItem.menuHeight

    property int iconSize: {
        switch (Plasmoid.configuration.appsIconSize) {
        case 0:
            return Kirigami.Units.iconSizes.smallMedium;
        case 1:
            return Kirigami.Units.iconSizes.medium;
        case 2:
            return Kirigami.Units.iconSizes.large;
        case 3:
            return Kirigami.Units.iconSizes.huge;
        default:
            return 64;
        }
    }

    property int docsIconSize: {
        switch (Plasmoid.configuration.docsIconSize) {
        case 0:
            return Kirigami.Units.iconSizes.smallMedium;
        case 1:
            return Kirigami.Units.iconSizes.medium;
        case 2:
            return Kirigami.Units.iconSizes.large;
        case 3:
            return Kirigami.Units.iconSizes.huge;
        default:
            return Kirigami.Units.iconSizes.medium;
        }
    }

    property int cellSizeHeight: iconSize + Kirigami.Units.gridUnit * 2 + (2 * Math.max(highlightItemSvg.margins.top + highlightItemSvg.margins.bottom, highlightItemSvg.margins.left + highlightItemSvg.margins.right))
    property int cellSizeWidth: cellSizeHeight + Kirigami.Units.gridUnit

    property bool searching: (searchField.text != "")

    onSearchingChanged: {

        if (searching) {

            view.currentIndex = 2;
        } else {

            view.currentIndex = 0;
        }
    }
    onVisibleChanged: {
        if (!visible) folderPanel.anchorId = "";
        if (visible) {
            applyGlass();
            openAnimation.restart();
            var pos = popupPosition(width, height);
            x = pos.x;
            y = pos.y;
            reset();
        } else {
            view.currentIndex = 0;
        }
    }

    onHeightChanged: {
        if (visible) {
            var pos = popupPosition(width, height);
            x = pos.x;
            y = pos.y;
        }
    }

    onWidthChanged: {
        if (visible) {
            var pos = popupPosition(width, height);
            x = pos.x;
            y = pos.y;
        }
    }


    function openFolder(anchorId, tile) {
        folderPanel.openFrom(anchorId, tile);
    }

    function toggle() {
        root.visible = !root.visible;
    }

    function reset() {
        searchField.text = "";
        searchField.focus = true;
        view.currentIndex = 0;
        globalFavoritesGrid.currentIndex = -1;
        documentsGrid.currentIndex = -1;
        allAppsGrid.currentIndex = -1;
    }

    function popupPosition(width, height) {
        var screenAvail = kicker.availableScreenRect;
        var screenGeom = kicker.screenGeometry;
        var screen = Qt.rect(screenAvail.x + screenGeom.x, screenAvail.y + screenGeom.y, screenAvail.width, screenAvail.height);

        var offset = Kirigami.Units.largeSpacing; // small gap from the panel and screen edges

        // Fall back to bottom-left of screen area when the applet is on the desktop or floating.
        var x = offset;
        var y = screen.height - height - offset;
        var appletTopLeft;
        var horizMidPoint;
        var vertMidPoint;

        if (Plasmoid.configuration.displayPosition === 1) {
            horizMidPoint = screen.x + (screen.width / 2);
            vertMidPoint = screen.y + (screen.height / 2);
            x = horizMidPoint - width / 2;
            y = vertMidPoint - height / 2;
        } else if (Plasmoid.configuration.displayPosition === 2) {
            horizMidPoint = screen.x + (screen.width / 2);
            vertMidPoint = screen.y + (screen.height / 2);
            x = horizMidPoint - width / 2;
            y = screen.y + screen.height - height - offset - panelSvg.margins.top;
        } else if (Plasmoid.location === PlasmaCore.Types.BottomEdge) {
            horizMidPoint = screen.x + (screen.width / 2);
            appletTopLeft = parent.mapToGlobal(0, 0);
            x = (appletTopLeft.x < horizMidPoint) ? screen.x + offset : (screen.x + screen.width) - width - offset;
            y = screen.y + screen.height - height - offset - panelSvg.margins.top;
        } else if (Plasmoid.location === PlasmaCore.Types.TopEdge) {
            horizMidPoint = screen.x + (screen.width / 2);
            var appletBottomLeft = parent.mapToGlobal(0, parent.height);
            x = (appletBottomLeft.x < horizMidPoint) ? screen.x + offset : (screen.x + screen.width) - width - offset;
            y = screen.y + panelSvg.margins.bottom + offset;
        } else if (Plasmoid.location === PlasmaCore.Types.LeftEdge) {
            vertMidPoint = screen.y + (screen.height / 2);
            appletTopLeft = parent.mapToGlobal(0, 0);
            x = appletTopLeft.x * 2 + parent.width + panelSvg.margins.right + offset;
            y = screen.y + (appletTopLeft.y < vertMidPoint) ? screen.y + offset : (screen.y + screen.height) - height - offset;
        } else if (Plasmoid.location === PlasmaCore.Types.RightEdge) {
            vertMidPoint = screen.y + (screen.height / 2);
            appletTopLeft = parent.mapToGlobal(0, 0);
            x = appletTopLeft.x - panelSvg.margins.left - offset - width;
            y = screen.y + (appletTopLeft.y < vertMidPoint) ? screen.y + offset : (screen.y + screen.height) - height - offset;
        }
        return Qt.point(x, y);
    }

    function colorWithAlpha(color: color, alpha: real): color {
        return Qt.rgba(color.r, color.g, color.b, alpha);
    }

    mainItem: FocusScope {
        id: rootItem
        property int widthComputed: root.cellSizeWidth * Plasmoid.configuration.numberColumns + Kirigami.Units.gridUnit * 2

        // Size from config-derived values, not from width/height:
        // PlasmaCore.Dialog resizes mainItem, so reading its live size loops.
        property int menuWidth: Math.max(widthComputed + Kirigami.Units.gridUnit * 2, 300)
        property int menuHeight: view.height + searchField.height + footer.height + Kirigami.Units.gridUnit * 3

        width: menuWidth
        height: menuHeight

        Layout.minimumWidth: menuWidth
        Layout.maximumWidth: menuWidth
        Layout.minimumHeight: menuHeight
        Layout.maximumHeight: menuHeight

        transform: Translate { id: openShift }

        ParallelAnimation {
            id: openAnimation
            NumberAnimation { target: rootItem; property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { target: openShift; property: "y"; from: Kirigami.Units.gridUnit / 2; to: 0; duration: 200; easing.type: Easing.OutCubic }
        }

        // Soft wash of the accent color, fading down from the top of the menu
        Rectangle {
            id: accentGlow
            z: -0.5
            anchors { left: parent.left; right: parent.right; top: parent.top
                      leftMargin: -root.margins.left; rightMargin: -root.margins.right; topMargin: -root.margins.top }
            height: parent.height * 0.45
            radius: Kirigami.Units.cornerRadius * 2
            visible: Plasmoid.configuration.glowStrength > 0
            // Color and strength come from the settings ("Color glow")
            readonly property color glowColor: Plasmoid.configuration.glowUseAccent ? Kirigami.Theme.highlightColor
                                                                                    : Plasmoid.configuration.glowColor
            readonly property real strength: Plasmoid.configuration.glowStrength / 100
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(accentGlow.glowColor.r, accentGlow.glowColor.g, accentGlow.glowColor.b, 0.6 * accentGlow.strength) }
                GradientStop { position: 0.5; color: Qt.rgba(accentGlow.glowColor.r, accentGlow.glowColor.g, accentGlow.glowColor.b, 0.15 * accentGlow.strength) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // An open folder, shown over the menu
        FolderPanel {
            id: folderPanel
            anchors.fill: parent
            z: 100
            onClosed: searchField.forceActiveFocus()
        }

        // Our own see-through background, used when the Background slider is below Solid
        Rectangle {
            id: glassTint
            z: -1
            visible: root.backgroundOpacity < 1
            anchors.fill: parent
            // Reach under the popup frame's margins so the tint covers the whole popup
            anchors.leftMargin: -root.margins.left
            anchors.rightMargin: -root.margins.right
            anchors.topMargin: -root.margins.top
            anchors.bottomMargin: -root.margins.bottom
            radius: Kirigami.Units.cornerRadius * 2
            color: root.colorWithAlpha(Kirigami.Theme.backgroundColor, root.backgroundOpacity)
            border.width: 1
            border.color: root.colorWithAlpha(Kirigami.Theme.textColor, 0.12)
        }

        focus: true
        onFocusChanged: searchField.focus = true

        Plasma5Support.DataSource {
            id: executable
            engine: "executable"
            connectedSources: []

            property bool dolphinRunning: false

            onNewData: function (source, data) {
                if (source.includes("pgrep")) {
                    dolphinRunning = data["exit code"] === 0;
                }
                disconnectSource(source);
            }

            function exec(cmd) {
                connectSource(cmd);
            }

            function checkDolphin() {
                connectSource("pgrep dolphin");
            }
        }

        Kirigami.Heading {
            id: dummyHeading
            visible: false
            width: 0
            level: 5
        }

        TextMetrics {
            id: headingMetrics
            font: dummyHeading.font
        }

        PC3.TextField {
            id: searchField
            anchors {
                top: parent.top
                topMargin: Kirigami.Units.gridUnit
                left: parent.left
                leftMargin: Kirigami.Units.gridUnit
                right: parent.right
                rightMargin: Kirigami.Units.gridUnit
            }
            focus: true
            placeholderText: i18n("Type here to search ...")
            topPadding: 10
            bottomPadding: 10
            leftPadding: Kirigami.Units.gridUnit + Kirigami.Units.iconSizes.small
            text: ""
            font.pointSize: Kirigami.Theme.defaultFont.pointSize

            background: Rectangle {
                color: colorWithAlpha(Kirigami.Theme.textColor, searchField.activeFocus ? 0.09 : 0.06)
                radius: height / 2
                border.width: searchField.activeFocus ? 2 : 1
                border.color: searchField.activeFocus ? colorWithAlpha(Kirigami.Theme.highlightColor, 0.8)
                                                      : colorWithAlpha(Kirigami.Theme.textColor, 0.10)
                Behavior on border.color { ColorAnimation { duration: 120 } }
            }

            onTextChanged: runnerModel.query = text
            onActiveFocusChanged: if (activeFocus && folderPanel.isOpen) folderPanel.focusName()
            Keys.onPressed: event => {
                if (folderPanel.isOpen && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                    folderPanel.commitName();
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Escape) {
                    event.accepted = true;
                    if (folderPanel.isOpen) {
                        folderPanel.close();
                    } else if (root.searching) {
                        searchField.clear();
                    } else {
                        root.toggle();
                    }
                }
                // Forward Up/Down keys directly to runnerGrid when on search page
                if (view.currentIndex === 2 && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
                    event.accepted = true;

                    // Make sure runnerGrid can receive the key event
                    runnerGrid.focus = true;

                    // Forward the key event to runnerGrid
                    if (event.key === Qt.Key_Down) {
                        console.log("Down key pressed");
                        // Simulate a down key press on the first item if nothing is selected
                        if (!runnerGrid.focus || runnerGrid.currentIndex === -1) {
                            runnerGrid.tryActivate(0, 0);
                        } else {
                            // Forward the down key to the currently focused grid
                            var currentGrid = runnerGrid.subGridAt(0); // or find the currently active grid
                            if (currentGrid) {
                                currentGrid.forceActiveFocus();
                                // Trigger the key navigation
                                currentGrid.keyNavDown();
                            }
                        }
                    } else if (event.key === Qt.Key_Up) {
                        // For up key, go to the last item or handle appropriately
                        console.log("Up key pressed");
                        var lastGridIndex = runnerGrid.count - 1;
                        if (lastGridIndex >= 0) {
                            var lastGrid = runnerGrid.subGridAt(lastGridIndex);
                            if (lastGrid && lastGrid.count > 0) {
                                lastGrid.tryActivate(lastGrid.lastRow(), 0);
                                lastGrid.focus = true;
                            }
                        }
                    }
                    return;
                }

                if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    event.accepted = true;
                    if (view.currentIndex === 2) {
                        // For search results page
                        runnerGrid.focus = true;
                        runnerGrid.tryActivate(0, 0);
                    } else {
                        // For other pages
                        view.currentItem.forceActiveFocus();
                        view.currentItem.tryActivate(0, 0);
                    }
                }

                
            }
            Keys.onReturnPressed: {
                if (view.currentIndex === 2) {
                    // On search results page, activate the first available item
                    runnerGrid.focus = true;

                    // Find the first grid with items and activate its first item
                    for (var i = 0; i < runnerGrid.count; i++) {
                        var grid = runnerGrid.subGridAt(i);
                        if (grid && grid.count > 0) {
                            grid.currentIndex = 0;
                            grid.focus = true;
                            grid.itemActivated(0, "", null);
                       
                            if ("trigger" in grid.model) {
                                //console.log("Calling grid.model.trigger(0)");
                                grid.model.trigger(0, "", null);
                                root.toggle();
                            }
                            return;
                        }
                    }
                } else {
                    // Original logic for other pages
                    for (var i = 0; i < runnerGrid.count; i++) {
                        var grid = runnerGrid.subGridAt(i)
                        if (grid && grid.count > 0) {
                            grid.currentIndex = 0
                            grid.focus = true
                            grid.itemActivated(0, "", null)
                            return
                        }
                    }
                }
            }
            function backspace() {
                if (!root.visible) {
                    return;
                }
                if (folderPanel.isOpen) { folderPanel.backspaceText(); return; }
                focus = true;
                text = text.slice(0, -1);
            }

            function appendText(newText) {
                if (!root.visible) {
                    return;
                }
                // While a folder is open, typing belongs to the folder name, never to search
                if (folderPanel.isOpen) { folderPanel.typeText(newText); return; }
                focus = true;
                text = text + newText;
            }

            Kirigami.Icon {
                source: 'search'
                anchors {
                    left: searchField.left
                    verticalCenter: searchField.verticalCenter
                    leftMargin: Kirigami.Units.smallSpacing * 2
                }
                height: Kirigami.Units.iconSizes.small
                width: height
            }
        }

        SwipeView {
            id: view

            interactive: false
            currentIndex: 0
            clip: true

            anchors {
                top: searchField.bottom
                topMargin: Kirigami.Units.gridUnit
                left: parent.left
                leftMargin: Kirigami.Units.gridUnit
                right: parent.right
                rightMargin: Kirigami.Units.gridUnit
            }
            onCurrentIndexChanged: {
                globalFavoritesGrid.currentIndex = -1;
                documentsGrid.currentIndex = -1;
            }

            width: rootItem.widthComputed / 0.1
            height: (root.cellSizeHeight * Plasmoid.configuration.numberRows) + (topRow.height * 2) + ((docsIconSize + Kirigami.Units.largeSpacing) * 5) + (3 * Kirigami.Units.largeSpacing)

            // PAGE 1
            Column {
            width: view.width // Ensure Column fills SwipeView
                height: view.height
                spacing: Kirigami.Units.largeSpacing
                function tryActivate(row, col) {
                    globalFavoritesGrid.tryActivate(row, col);
                }

                RowLayout {
                    id: topRow
                    width: parent.width
                    height: butttonActionAllApps.implicitHeight

                    PlasmaExtras.Heading {
                        id: headLabelFavorites
                        color: colorWithAlpha(Kirigami.Theme.textColor, 0.55)
                        level: 5
                        font.letterSpacing: 1.0
                        font.capitalization: Font.AllUppercase
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        Layout.leftMargin: Kirigami.Units.smallSpacing
                        text: i18n("Pinned")
                        font.weight: Font.DemiBold
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    PC3.ToolButton {
                        id: butttonActionAllApps
                        icon.name: "go-next"
                        text: i18n("All apps")
                        onClicked: {
                            view.currentIndex = 1;
                        }
                    }
                }

                ItemGridView {
                    id: globalFavoritesGrid
                    width: parent.width
                    // Only as many rows as there are pinned apps (at most the "Number of rows" setting),
                    // so the app list below gets the rest of the space
                    height: root.cellSizeHeight * Math.max(1, Math.min(Plasmoid.configuration.numberRows,
                                                                       Math.ceil(count / Plasmoid.configuration.numberColumns)))
                    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    itemColumns: 1
                    dragEnabled: true
                    dropEnabled: true
                    allowFolders: true
                    cellWidth: parent.width / Plasmoid.configuration.numberColumns
                    cellHeight: root.cellSizeHeight
                    iconSize: root.iconSize
                    onKeyNavUp: {
                        globalFavoritesGrid.focus = false;
                        searchField.focus = true;
                    }
                    onKeyNavDown: {
                        globalFavoritesGrid.focus = false;
                        appList.activateFirst();
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Tab) {
                            event.accepted = true;
                            searchField.focus = true;
                            globalFavoritesGrid.focus = false;
                        }
                    }
                }

                // Apps under the pinned grid (replaces Recent documents)
                AppListSection {
                    id: appList
                    width: parent.width
                    height: view.height - topRow.height - globalFavoritesGrid.height - 2 * parent.spacing
                    onNavigateUp: globalFavoritesGrid.tryActivate(0, 0)
                    onNavigateOut: searchField.focus = true
                }

                RowLayout {
                    visible: false // Recent documents: replaced by the app list
                    width: parent.width
                    height: butttonActionAllApps.implicitHeight


                    PlasmaExtras.Heading {
                        color: colorWithAlpha(Kirigami.Theme.textColor, 0.55)
                        level: 5
                        font.letterSpacing: 1.0
                        font.capitalization: Font.AllUppercase
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        Layout.leftMargin: Kirigami.Units.smallSpacing
                        text: i18n("Recent documents")
                        font.weight: Font.DemiBold
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    PC3.ToolButton {
                        id: butttonActionRecentMore
                        icon.name: "go-next"
                        text: i18n("Show more")
                        onClicked: {
                            executable.checkDolphin();
                            if (executable.dolphinRunning) {
                                console.log("dolphin is running");
                                executable.exec("dolphin 'recentlyused:/files/'");
                            } else {
                                console.log("dolphin is not running");
                                executable.exec("dolphin --new-window 'recentlyused:/files/'");
                            }
                            root.toggle();
                        }
                    }
                }

                ItemGridView {
                    visible: false // replaced by the app list
                    id: documentsGrid
                    width: parent.width
                    height: 0
                    itemColumns: 2
                    dragEnabled: true
                    dropEnabled: true
                    cellWidth: (width - Kirigami.Units.gridUnit) / 2
                    cellHeight: docsIconSize + Kirigami.Units.largeSpacing * 2
                    iconSize: docsIconSize
                    clip: true
                    handleTriggerManually: true
                    onItemActivated: (index, actionId, argument) => {
                         var url = documentsGrid.currentItem.url.toString();
                         console.log("Opening URL:", url);
                         executable.exec("xdg-open '" + url.replace(/'/g, "'\\''") + "'");
                         root.toggle();
                    }
                    onKeyNavUp: {
                        globalFavoritesGrid.tryActivate(0, 0);
                        documentsGrid.focus = false;
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Tab) {
                            event.accepted = true;
                            searchField.focus = true;
                            documentsGrid.focus = false;
                        }
                    }
                }
            }
            // PAGE 2
            Column {
                width: view.width // Ensure Column fills SwipeView
                height: view.height
                spacing: Kirigami.Units.largeSpacing
                function tryActivate(row, col) {
                    allAppsGrid.tryActivate(row, col);
                }

                RowLayout {
                    id: allAppsTopRow
                    width: parent.width
                    height: butttonActionAllApps.implicitHeight


                    PlasmaExtras.Heading {
                        color: colorWithAlpha(Kirigami.Theme.textColor, 0.55)
                        level: 5
                        font.letterSpacing: 1.0
                        font.capitalization: Font.AllUppercase
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        Layout.leftMargin: Kirigami.Units.smallSpacing
                        text: i18n("All apps")
                        font.weight: Font.DemiBold
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    PC3.ToolButton {
                        icon.name: 'go-previous'
                        text: i18n("Pinned")
                        onClicked: {
                            view.currentIndex = 0;
                        }
                    }
                }

                ItemGridView {
                    id: allAppsGrid
                    width: parent.width
                    height: view.height - allAppsTopRow.height - Kirigami.Units.largeSpacing - Kirigami.Units.gridUnit
                    itemColumns: 1
                    forceListDelegate: true
                    showDescriptions: Plasmoid.configuration.showDescriptions
                    dragEnabled: false
                    dropEnabled: false
                    cellWidth: width
                    cellHeight: root.iconSize + Kirigami.Units.largeSpacing
                    iconSize: root.iconSize
                    onKeyNavUp: {
                        searchField.focus = true;
                        allAppsGrid.focus = false;
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Tab) {
                            event.accepted = true;
                            searchField.focus = true;
                            allAppsGrid.focus = false;
                        }
                    }
                }
            }

            // PAGE 3
            ItemMultiGridView {
                id: runnerGrid
                width: rootItem.widthComputed
                height: view.height
                itemColumns: 3
                cellWidth: rootItem.widthComputed - Kirigami.Units.gridUnit * 2
                cellHeight: root.iconSize + Kirigami.Units.smallSpacing * 4
                model: runnerModel
                grabFocus: true  // Change this to true
                focus: view.currentIndex === 2  // Add this line
                onKeyNavUp: {
                    runnerGrid.focus = false;
                    searchField.focus = true;
                }
            }
        }

        PlasmaExtras.PlasmoidHeading {
            id: footer
            contentWidth: parent.width
            contentHeight: Kirigami.Units.gridUnit * 3
            anchors.bottom: parent.bottom
            position: PC3.ToolBar.Footer
            // Its own rounded strip, in the same style as the Apps panel
            background: Rectangle {
                radius: Kirigami.Units.cornerRadius * 3
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.045)
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.07)
            }

            Footer {
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.gridUnit
                anchors.rightMargin: Kirigami.Units.gridUnit
            }
        }

        Keys.onPressed: event => {
            if (folderPanel.isOpen && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                folderPanel.commitName();
                event.accepted = true;
                return;
            }
            if (event.modifiers & Qt.ControlModifier || event.modifiers & Qt.ShiftModifier) {
                searchField.focus = true;
                return;
            }
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                if (root.searching) {
                    reset();
                } else {
                    root.visible = false;
                }
                return;
            }

            if (searchField.focus) {
                return;
            }

            if (event.key === Qt.Key_Backspace) {
                event.accepted = true;
                searchField.backspace();
            } else if (event.text !== "") {
                event.accepted = true;
                searchField.appendText(event.text);
            }
        }
    }

    function setModels() {
        globalFavoritesGrid.model = globalFavorites;
        allAppsGrid.model = rootModel.modelForRow(2);
        documentsGrid.model = rootModel.modelForRow(1);
        appList.rebuild();
    }

    Component.onCompleted: {
        rootModel.refreshed.connect(setModels);
        reset();
        rootModel.refresh();
    }
}
