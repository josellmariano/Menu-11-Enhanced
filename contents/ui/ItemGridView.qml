/*
    SPDX-FileCopyrightText: 2015 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick 2.15

import org.kde.kquickcontrolsaddons
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

FocusScope {
    id: itemGrid

    signal keyNavLeft
    signal keyNavRight
    signal keyNavUp
    signal keyNavDown

    signal itemActivated(int index, string actionId, string argument)

    property bool dragEnabled: true
    property bool dropEnabled: false
    // While reordering, where the dragged icon will land (moved once, on drop)
    property int reorderTarget: -1
    // Live reorder preview: icons slide visually while dragging; the saved order changes once, on drop
    property bool liveReorder: false
    // Folders: dropping onto the middle of another icon groups them (pinned grid only)
    property bool allowFolders: false
    property int mergeTarget: -1
    readonly property int gridColumns: Math.max(1, Math.floor(gridView.width / gridView.cellWidth))
    readonly property int dragFrom: (kicker.dragSource && kicker.dragSource.parent === gridView.contentItem)
                                    ? kicker.dragSource.itemIndex : -1

    function previewIndex(i) {
        var s = dragFrom, t = reorderTarget;
        if (s < 0 || t < 0 || s === t) return i;
        if (i === s) return t;
        if (s < t && i > s && i <= t) return i - 1;
        if (s > t && i >= t && i < s) return i + 1;
        return i;
    }
    // Which icon is currently shown in slot `v` of the reorder preview
    function shownAt(v) {
        for (var i = 0; i < count; i++) if (previewIndex(i) === v) return i;
        return v;
    }
    function previewDx(i) { var v = previewIndex(i); return ((v % gridColumns) - (i % gridColumns)) * gridView.cellWidth; }
    function previewDy(i) { var v = previewIndex(i); return (Math.floor(v / gridColumns) - Math.floor(i / gridColumns)) * gridView.cellHeight; }
    property bool showLabels: true
    property int itemColumns

    property alias currentIndex: gridView.currentIndex
    property alias currentItem: gridView.currentItem
    property alias contentItem: gridView.contentItem
    property alias count: gridView.count
    property alias model: gridView.model

    property alias cellWidth: gridView.cellWidth
    property alias cellHeight: gridView.cellHeight
    property int iconSize

    property bool forceListDelegate: false
    property bool showDescriptions: true

    property var horizontalScrollBarPolicy: PlasmaComponents.ScrollBar.AlwaysOff
    property var verticalScrollBarPolicy: PlasmaComponents.ScrollBar.AlwaysOff
    property bool bypassArrowNav: false
    property bool handleTriggerManually: false

    onDropEnabledChanged: {
        if (!dropEnabled && "dropPlaceHolderIndex" in model) {
            model.dropPlaceHolderIndex = -1;
        }
    }

    onFocusChanged: {
        //if (!focus && !root.keyEventProxy.activeFocus) {
        if (!focus) {
            currentIndex = -1;
        }
    }

    function currentRow() {
        if (currentIndex === -1) {
            return -1;
        }

        return Math.floor(currentIndex / Math.floor(width / itemGrid.cellWidth));
    }

    function currentCol() {
        if (currentIndex === -1) {
            return -1;
        }

        return currentIndex - (currentRow() * Math.floor(width / itemGrid.cellWidth));
    }

    function lastRow() {
        var columns = Math.floor(width / itemGrid.cellWidth);
        return Math.ceil(count / columns) - 1;
    }

    function tryActivate(row, col) {
        if (count) {
            var columns = Math.floor(width / itemGrid.cellWidth);
            var rows = Math.ceil(count / columns);
            row = Math.min(row, rows - 1);
            col = Math.min(col, columns - 1);
            currentIndex = Math.min(row ? ((Math.max(1, row) * columns) + col)
                                        : col,
                                    count - 1);

            focus = true;
        }
    }

    function forceLayout() {
        gridView.forceLayout();
    }

    ActionMenu {
        id: actionMenu

        onActionClicked: {
            visualParent.actionTriggered(actionId, actionArgument);
        }
    }

    DropArea {
        id: dropArea

        width: itemGrid.width
    height: itemGrid.height
        //anchors.fill: parent

        onPositionChanged: event => {
                               if (!itemGrid.dropEnabled || gridView.animating || !kicker.dragSource) {
                                   return;
                               }

                               var x = Math.max(0, event.x - (width % itemGrid.cellWidth));
                               var cPos = mapToItem(gridView.contentItem, x, event.y);
                               var item = gridView.itemAt(cPos.x, cPos.y);

                               if (item) {
                                   if (kicker.dragSource.parent === gridView.contentItem) {
                                       // Middle of another icon = make/extend a folder; elsewhere = reorder.
                                       // (Reorder only previews; the saved order changes once, on drop.)
                                       var fx = (cPos.x - item.x) / item.width;
                                       var fy = (cPos.y - item.y) / item.height;
                                       var inMiddle = fx > 0.2 && fx < 0.8 && fy > 0.1 && fy < 0.8;
                                       // The icon shown in this slot may have slid here in the preview
                                       var shown = itemGrid.shownAt(item.itemIndex);
                                       if (itemGrid.allowFolders && inMiddle && shown !== itemGrid.dragFrom) {
                                           itemGrid.mergeTarget = shown;   // keep the preview still while grouping
                                           reorderDelay.stop();
                                       } else {
                                           itemGrid.mergeTarget = -1;
                                           if (!itemGrid.allowFolders) {
                                               itemGrid.liveReorder = true;
                                               itemGrid.reorderTarget = item.itemIndex;
                                           } else if (item.itemIndex !== itemGrid.reorderTarget
                                                      && (item.itemIndex !== reorderDelay.slot || !reorderDelay.running)) {
                                               // Wait a moment before making room, so the pointer can
                                               // reach an icon's middle to group without icons sliding away
                                               reorderDelay.slot = item.itemIndex;
                                               reorderDelay.restart();
                                           }
                                       }
                                       gridView.currentIndex = item.itemIndex;
                                   } else if (kicker.dragSource.GridView.view.model.favoritesModel === itemGrid.model
                                              && !itemGrid.model.isFavorite(kicker.dragSource.favoriteId)) {
                                       var hasPlaceholder = (itemGrid.model.dropPlaceholderIndex !== -1);

                                       itemGrid.model.dropPlaceholderIndex = item.itemIndex;

                                       if (!hasPlaceholder) {
                                           gridView.currentIndex = (item.itemIndex - 1);
                                       }
                                   }
                               } else if (kicker.dragSource.parent !== gridView.contentItem
                                          && kicker.dragSource.GridView.view.model.favoritesModel === itemGrid.model
                                          && !itemGrid.model.isFavorite(kicker.dragSource.favoriteId)) {
                                   var hasPlaceholder = (itemGrid.model.dropPlaceholderIndex !== -1);

                                   itemGrid.model.dropPlaceholderIndex = hasPlaceholder ? itemGrid.model.count - 1 : itemGrid.model.count;

                                   if (!hasPlaceholder) {
                                       gridView.currentIndex = (itemGrid.model.count - 1);
                                   }
                               } else {
                                   itemGrid.model.dropPlaceholderIndex = -1;
                                   gridView.currentIndex = -1;
                               }
                           }

        
        onExited: {
            reorderDelay.stop();
            itemGrid.reorderTarget = -1;
            itemGrid.mergeTarget = -1;
            if ("dropPlaceholderIndex" in itemGrid.model) {
                itemGrid.model.dropPlaceholderIndex = -1;
                gridView.currentIndex = -1;
            }
        }

        onDropped: {
            // Dropped on an edge before the icons had time to make room: still reorder there
            if (reorderDelay.running && itemGrid.mergeTarget === -1) itemGrid.reorderTarget = reorderDelay.slot;
            reorderDelay.stop();
            if (kicker.dragSource && kicker.dragSource.parent === gridView.contentItem && itemGrid.mergeTarget !== -1) {
                var targetItem = gridView.itemAtIndex(itemGrid.mergeTarget);
                if (targetItem && targetItem.favoriteId && kicker.dragSource.favoriteId) {
                    kicker.mergeInto(targetItem, kicker.dragSource);
                }
                itemGrid.mergeTarget = -1;
                itemGrid.reorderTarget = -1;
                gridView.currentIndex = -1;
                return;
            }
            if (kicker.dragSource && kicker.dragSource.parent === gridView.contentItem
                    && itemGrid.reorderTarget !== -1 && itemGrid.reorderTarget !== kicker.dragSource.itemIndex) {
                console.log("MSPDEBUG reorder " + kicker.dragSource.itemIndex + " -> " + itemGrid.reorderTarget);
                // Icons are already shown in their new spots: apply the move without animating again
                itemGrid.liveReorder = false;
                gridView.animationDuration = 0;
                resetAnimationDurationTimer.restart();
                itemGrid.model.moveRow(kicker.dragSource.itemIndex, itemGrid.reorderTarget);
                gridView.currentIndex = itemGrid.reorderTarget;
            }
            itemGrid.reorderTarget = -1;
            if (kicker.dragSource && kicker.dragSource.parent !== gridView.contentItem && kicker.dragSource.GridView.view.model.favoritesModel === itemGrid.model) {
                itemGrid.model.addFavorite(kicker.dragSource.favoriteId, itemGrid.model.dropPlaceholderIndex);
                gridView.currentIndex = -1;
            }
        }

        Timer {
            id: reorderDelay
            property int slot: -1
            interval: 250
            onTriggered: {
                if (itemGrid.mergeTarget !== -1 || !kicker.dragSource) return;
                itemGrid.liveReorder = true;
                itemGrid.reorderTarget = slot;
            }
        }

        Timer {
            id: resetAnimationDurationTimer

            interval: 120
            repeat: false

            onTriggered: {
                gridView.animationDuration = interval - 20;
            }
        }

        Component{
            id: aItemGridDelegate2
            ItemGridDelegateColumns {
                showLabel: showLabels
                itemColumns: itemGrid.itemColumns
                iconSize: itemGrid.iconSize
                showDescriptions: itemGrid.showDescriptions
                handleTriggerManually: itemGrid.handleTriggerManually

                transform: Translate {
                    x: itemGrid.previewDx(itemIndex)
                    y: itemGrid.previewDy(itemIndex)
                    Behavior on x { enabled: itemGrid.liveReorder; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: itemGrid.liveReorder; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
        }
        Component{
            id: aItemGridDelegate
            ItemGridDelegate {
                showLabel: itemGrid.showLabels
                itemColumns: itemGrid.itemColumns
                iconSize: itemGrid.iconSize
                handleTriggerManually: itemGrid.handleTriggerManually

                transform: Translate {
                    x: itemGrid.previewDx(itemIndex)
                    y: itemGrid.previewDy(itemIndex)
                    Behavior on x { enabled: itemGrid.liveReorder; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: itemGrid.liveReorder; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
        }

        PlasmaComponents.ScrollView {
            id: scrollArea

            //anchors.fill: parent
            width: itemGrid.width
            height: itemGrid.height


            focus: true

            PlasmaComponents.ScrollBar.horizontal.policy: itemGrid.horizontalScrollBarPolicy
            PlasmaComponents.ScrollBar.vertical.policy: itemGrid.verticalScrollBarPolicy

            GridView {
                id: gridView

                width:  itemGrid.width                
                height: itemGrid.height

                signal itemContainsMouseChanged(bool containsMouse)

                property int iconSize: Kirigami.Units.iconSizes.huge

                property bool animating: false
                property int animationDuration: itemGrid.dropEnabled ? resetAnimationDurationTimer.interval : 0

                focus: true

                currentIndex: -1

                move: Transition {
                    enabled: itemGrid.dropEnabled

                    SequentialAnimation {
                        PropertyAction { target: gridView; property: "animating"; value: true }

                        NumberAnimation {
                            duration: gridView.animationDuration
                            properties: "x, y"
                            easing.type: Easing.OutQuad
                        }

                        PropertyAction { target: gridView; property: "animating"; value: false }
                    }
                }

                moveDisplaced: Transition {
                    enabled: itemGrid.dropEnabled

                    SequentialAnimation {
                        PropertyAction { target: gridView; property: "animating"; value: true }

                        NumberAnimation {
                            duration: gridView.animationDuration
                            properties: "x, y"
                            easing.type: Easing.OutQuad
                        }

                        PropertyAction { target: gridView; property: "animating"; value: false }
                    }
                }

                keyNavigationWraps: false
                boundsBehavior: Flickable.StopAtBounds

                delegate: (itemColumns == 1 && !forceListDelegate) ? aItemGridDelegate :  aItemGridDelegate2
                // Our own hover highlight. GridView deletes and rebuilds its built-in highlight
                // whenever no icon is current (e.g. between icons), so it can never glide.
                Rectangle {
                    id: hl
                    z: 0
                    // Positioned by hand: appear in place when hovering starts, glide only between icons
                    property Item target: gridView.currentItem
                    property bool hadTarget: false
                    property bool glide: false
                    width: gridView.cellWidth
                    height: gridView.cellHeight
                    // Crossing the gap between icons briefly hovers nothing; keep the highlight
                    // for a moment so it glides to the next icon instead of resetting.
                    opacity: (target || graceTimer.running) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                    Timer {
                        id: graceTimer
                        interval: 160
                        onTriggered: hl.hadTarget = false
                    }
                    Behavior on x { enabled: hl.glide; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: hl.glide; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                    function follow(animate) {
                        if (!target) { if (hadTarget) graceTimer.restart(); return; }
                        graceTimer.stop();
                        glide = animate && hadTarget;
                        x = target.x;
                        y = target.y;
                        hadTarget = true;
                    }
                    onTargetChanged: follow(true)
                    Connections {
                        target: hl.target
                        function onXChanged() { hl.follow(false) }
                        function onYChanged() { hl.follow(false) }
                    }
                    radius: Kirigami.Units.cornerRadius * 2
                    color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.35)
                }

                highlightFollowsCurrentItem: false

                onCurrentIndexChanged: {
                    if (currentIndex !== -1) {
                        hoverArea.hoverEnabled = false
                        focus = true;
                    }
                }

                onCountChanged: {
                    animationDuration = 0;
                    resetAnimationDurationTimer.start();
                }

                onModelChanged: {
                    currentIndex = -1;
                }

                Keys.onLeftPressed: event => {
                                        console.log("ItemGridView navLeft")   
                                        if (itemGrid.currentCol() !== 0) {
                                            event.accepted = true;
                                            moveCurrentIndexLeft();
                                        } else {
                                            itemGrid.keyNavLeft();
                                        }
                                    }

                Keys.onRightPressed: event => {
                                        var columns = Math.floor(width / cellWidth);
                                        console.log("ItemGridView navRight")   
                                        if (itemGrid.currentCol() !== columns - 1 && currentIndex !== count -1) {
                                            event.accepted = true;
                                            moveCurrentIndexRight();
                                        } else {
                                            itemGrid.keyNavRight();
                                        }
                                    }

                Keys.onUpPressed: event => {
                    
                    if (bypassArrowNav) {
                        console.log("Bypass navup")
                        keyNavUp()
                        event.accepted = true
                    } else if (currentRow() !== 0) {
                        console.log("navup")
                        moveCurrentIndexUp()    
                        event.accepted = true
                    } else {
                        keyNavUp()
                    }
                }


                Keys.onDownPressed: event => {

                    if (bypassArrowNav) {
                        console.log("Bypass navdown")
                        keyNavDown()
                        event.accepted = true
                    } else if (currentRow() < lastRow()) {
                        console.log("navdown")
                        var columns = Math.floor(width / cellWidth)
                        var newIndex = currentIndex + columns
                        currentIndex = Math.min(newIndex, count - 1)
                        positionViewAtIndex(currentIndex, GridView.Contain)
                        event.accepted = true
                    } else {
                        keyNavDown()
                    }
                }

                onItemContainsMouseChanged: containsMouse => {
                                                if (!containsMouse) {
                                                    if (!actionMenu.opened) {
                                                        gridView.currentIndex = -1;
                                                    }

                                                    hoverArea.pressX = -1;
                                                    hoverArea.pressY = -1;
                                                    hoverArea.lastX = -1;
                                                    hoverArea.lastY = -1;
                                                    hoverArea.pressedItem = null;
                                                    hoverArea.hoverEnabled = true;
                                                }
                                            }
            }
        }

        MouseArea {
            id: hoverArea
            cursorShape: gridView.currentIndex !== -1 ? Qt.PointingHandCursor : Qt.ArrowCursor
    
            //anchors.fill: parent
            width:  itemGrid.width - Kirigami.Units.gridUnit
            height: itemGrid.height

            property int pressX: -1
            property int pressY: -1
            property int lastX: -1
            property int lastY: -1
            property Item pressedItem: null

            acceptedButtons: Qt.LeftButton | Qt.RightButton

            hoverEnabled: true

            function updatePositionProperties(x, y) {
                // Prevent hover event synthesis in QQuickWindow interfering
                // with keyboard navigation by ignoring repeated events with
                // identical coordinates. As the work done here would be re-
                // dundant in any case, these are safe to ignore.
                if (lastX === x && lastY === y) {
                    return;
                }

                lastX = x;
                lastY = y;

                var cPos = mapToItem(gridView.contentItem, x, y);
                var item = gridView.itemAt(cPos.x, cPos.y);

                if (!item) {
                    gridView.currentIndex = -1;
                    pressedItem = null;
                } else {
                    itemGrid.focus = (item.itemIndex !== -1)
                    itemGrid.forceActiveFocus() //<>
                    gridView.currentIndex = item.itemIndex;
                }

                return item;
            }

            onPressed: mouse => {
                           mouse.accepted = true;

                           updatePositionProperties(mouse.x, mouse.y);

                           pressX = mouse.x;
                           pressY = mouse.y;

                           if (mouse.button === Qt.RightButton) {
                               if (gridView.currentItem) {
                                   if (gridView.currentItem.hasActionList) {
                                       var mapped = mapToItem(gridView.currentItem, mouse.x, mouse.y);
                                       gridView.currentItem.openActionMenu(mapped.x, mapped.y);
                                   }
                               } else {
                                   var mapped = mapToItem(rootItem, mouse.x, mouse.y);
                                   contextMenu.open(mapped.x, mapped.y);
                               }
                           } else {
                               pressedItem = gridView.currentItem;
                           }
                       }

            onReleased: mouse => {
                            mouse.accepted = true;
                            updatePositionProperties(mouse.x, mouse.y);

                            if (!dragHelper.dragging) {
                                if (pressedItem && pressedItem.folder) {
                                    root.openFolder(pressedItem.favoriteId, pressedItem);
                                } else if (pressedItem) {
                                    if (!itemGrid.handleTriggerManually && "trigger" in gridView.model) {
                                        gridView.model.trigger(pressedItem.itemIndex, "", null);
                                        root.toggle();
                                    }

                                    itemGrid.itemActivated(pressedItem.itemIndex, "", null);
                                } else if (mouse.button === Qt.LeftButton) {
                                    root.toggle();
                                }
                            }

                            pressX = pressY = -1;
                            pressedItem = null;
                        }

            onPositionChanged: mouse => {
                                   var item = pressedItem? pressedItem : updatePositionProperties(mouse.x, mouse.y);

                                   if (gridView.currentIndex !== -1) {
                                       if (itemGrid.dragEnabled && pressX !== -1 && dragHelper.isDrag(pressX, pressY, mouse.x, mouse.y)) {
                                           // Set before starting, so the popup knows a drag is in progress
                                           kicker.dragSource = item;
                                           console.log("MSPDEBUG drag start index=" + item.itemIndex + " url=" + item.url);
                                           if ("pluginName" in item.m) {
                                               dragHelper.startDrag(kicker, item.url, item.icon,
                                                                    "text/x-plasmoidservicename", item.m.pluginName);
                                           } else {
                                               dragHelper.startDrag(kicker, item.url, item.icon);
                                           }
                                           pressX = -1;
                                           pressY = -1;
                                       }
                                   }
                               }
        }
    }
}
