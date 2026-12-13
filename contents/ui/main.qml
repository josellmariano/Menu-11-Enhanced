/***************************************************************************
 *   Copyright (C) 2014-2015 by Eike Hein <hein@kde.org>                   *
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

import org.kde.plasma.plasmoid

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as Plasma5Support

import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import QtQml

PlasmoidItem {

    id: kicker

    anchors.fill: parent

    signal reset

    preferredRepresentation: compactRepresentation
    compactRepresentation: compactRepresentation
    fullRepresentation: compactRepresentation

    property Item dragSource: null

    function action_menuedit() {
        processRunner.runMenuEditor();
    }
    
    function openKMenuEdit() {
        executable.exec("kmenuedit");
    }

    Component {
        id: compactRepresentation
        CompactRepresentation {}
    }

    property QtObject globalFavorites: rootModel.favoritesModel
    property QtObject systemFavorites: rootModel.systemFavoritesModel

    Plasmoid.icon: Plasmoid.configuration.useCustomButtonImage ? Plasmoid.configuration.customButtonImage : Plasmoid.configuration.icon

    onSystemFavoritesChanged: {
        if (systemFavorites) {
            systemFavorites.favorites = Plasmoid.configuration.favoriteSystemActions;
        }
    }

    Kicker.RootModel {
        id: rootModel

        autoPopulate: false

        appNameFormat: 0
        flat: true
        sorted: true
        showAllAppsCategorized: false // true
        showSeparators: false
        appletInterface: kicker
        showAllApps: true
        showRecentApps: true
        showRecentDocs: true
        showPowerSession: false

        onShowRecentAppsChanged: {
            Plasmoid.configuration.showRecentApps = showRecentApps;
        }

        onShowRecentDocsChanged: {
            Plasmoid.configuration.showRecentDocs = showRecentDocs;
        }

        onRecentOrderingChanged: {
            Plasmoid.configuration.recentOrdering = recentOrdering;
        }

        Component.onCompleted: {
            favoritesModel.initForClient("org.kde.plasma.kicker.favorites.instance-" + Plasmoid.id)

            if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                if (favoritesModel.count < 1) {
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favoriteApps);
                }
                Plasmoid.configuration.favoritesPortedToKAstats = true;
            }
        }
    }

    Connections {
        target: globalFavorites

        function onFavoritesChanged() {
            Plasmoid.configuration.favoriteApps = target.favorites;
        }
    }

    Connections {
        target: systemFavorites

        function onFavoritesChanged() {
            if (Plasmoid.configuration && target)
                Plasmoid.configuration.favoriteSystemActions = target.favorites;
        }
    }

    Connections {
        target: Plasmoid.configuration

        function onFavoriteAppsChanged () {
            globalFavorites.favorites = Plasmoid.configuration.favoriteApps;
        }

        function onFavoriteSystemActionsChanged () {
            systemFavorites.favorites = Plasmoid.configuration.favoriteSystemActions;
        }

        function onHiddenApplicationsChanged(){
            rootModel.refresh(); // Force refresh on hidden
        }
    }

    Kicker.RunnerModel {
         id: runnerModel

         appletInterface: kicker

         favoritesModel: globalFavorites

         runners: {
             const results = ["krunner_services",
                              "krunner_systemsettings",
                              "krunner_sessions",
                              "krunner_powerdevil",
                              "calculator",
                              "unitconverter"];

             if (Plasmoid.configuration.useExtraRunners) {
                 results.push(...Plasmoid.configuration.extraRunners);
             }

             return results;
         }
     }

    Kicker.DragHelper {
        id: dragHelper
    }

    Kicker.ProcessRunner {
        id: processRunner;
    }
    
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            disconnectSource(source);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }

    Kicker.WindowSystem {
        id: windowSystem
    }

    KSvg.FrameSvgItem {
        id : highlightItemSvg

        visible: false

        imagePath: "widgets/viewitem"
        prefix: "hover"
    }

    KSvg.FrameSvgItem {
        id : panelSvg

        visible: false

        imagePath: "widgets/panel-background"
    }

    KSvg.FrameSvgItem {
        id : scrollbarSvg

        visible: false

        imagePath: "widgets/scrollbar"
    }

    KSvg.FrameSvgItem {
        id : backgroundSvg

        visible: false

        imagePath: "dialogs/background"
    }

    PC3.Label {
        id: toolTipDelegate

        width: contentWidth
        height: undefined

        property Item toolTip

        text: toolTip ? toolTip.text : ""
        textFormat: Text.PlainText
    }

    // ---- Folders in the pinned grid ----
    // A folder lives in the slot of one pinned app (its "anchor"). The other apps in it are
    // unpinned and listed here. Stored as JSON: { anchorKey: { name, apps: [app ids, anchor app first] } }
    // anchorKey is the anchor's pin id (shortened); app ids are desktop file names, so that pins
    // like "preferred://browser" are stored as the app they point to (e.g. firefox.desktop).
    property var folders: ({})
    property int foldersRevision: 0

    function loadFolders() {
        var raw = {};
        try { raw = JSON.parse(Plasmoid.configuration.pinnedFolders || "{}") || {}; }
        catch (e) { raw = {}; }
        // Keys are stored shortened (older saves may include an "applications:" prefix)
        var clean = {};
        for (var k in raw) clean[shortId(k)] = raw[k];
        folders = clean;
        foldersRevision++;
    }
    function saveFolders() {
        var json = JSON.stringify(folders);
        // Fresh objects after every change: tiles hold on to a folder object, and a folder
        // changed in place (renamed, app added) would look unchanged to them
        folders = JSON.parse(json);
        Plasmoid.configuration.pinnedFolders = json;
        foldersRevision++;
    }
    function folderFor(id) {
        foldersRevision; // re-evaluate bindings when folders change
        var k = shortId(id);
        return (k && folders[k]) ? folders[k] : null;
    }
    function shortId(id) {
        return String(id || "").replace(/^applications:/, "");
    }
    // The app a pinned item really is: its desktop file name when known, else its pin id
    function resolveAppId(pinItem) {
        var u = String(pinItem.url || "");
        var m = u.match(/([^\/]+\.desktop)$/);
        return m ? m[1] : shortId(pinItem.favoriteId);
    }
    // Name, icon and launch row for an app id, from the All applications list
    function appInfo(id) {
        foldersRevision; appsIndexRevision;
        var key = shortId(id);
        for (var i = 0; i < appsIndex.count; i++) {
            var o = appsIndex.objectAt(i);
            if (o && shortId(o.fid) === key) return o;
        }
        return null;
    }
    function launchApp(id) {
        var o = appInfo(id);
        var m = rootModel.modelForRow(2);
        if (o && m) m.trigger(o.row, "", null);
    }
    // The app sits inside a pinned folder (so it isn't a favorite itself)
    function inFolder(id) {
        foldersRevision;
        var k = shortId(id);
        for (var a in folders) {
            if (folders[a].apps.some(function(x) { return shortId(x) === k; })) return true;
        }
        return false;
    }
    // Already in the pinned grid, directly or inside a folder
    function isPinned(id) {
        return favoriteIndexOf(id) !== -1 || inFolder(id);
    }
    function favoriteIndexOf(id) {
        var favs = globalFavorites ? globalFavorites.favorites : [];
        for (var i = 0; i < favs.length; i++) if (shortId(favs[i]) === shortId(id)) return i;
        return -1;
    }

    // Drop pinned item `draggedItem` (app or folder) onto pinned item `targetItem` (app or folder)
    function mergeInto(targetItem, draggedItem) {
        var targetKey = shortId(targetItem.favoriteId), draggedKey = shortId(draggedItem.favoriteId);
        if (!targetKey || !draggedKey || targetKey === draggedKey) return;
        var target = folders[targetKey];
        var dragged = folders[draggedKey];
        var incoming = dragged ? dragged.apps.slice() : [resolveAppId(draggedItem)];
        if (!target) {
            target = { name: i18n("Folder"), apps: [resolveAppId(targetItem)] };
            folders[targetKey] = target;
        }
        incoming.forEach(function(a) { if (target.apps.indexOf(a) === -1) target.apps.push(a); });
        if (dragged) delete folders[draggedKey];
        globalFavorites.removeFavorite(draggedItem.favoriteId);
        saveFolders();
    }

    function renameFolder(anchorId, name) {
        var k = shortId(anchorId);
        if (!folders[k]) return;
        var n = String(name).trim() || i18n("Folder");
        if (folders[k].name === n) return;
        folders[k].name = n;
        saveFolders();
    }

    // Move one app out of a folder, back into the grid right after the folder.
    // Returns the folder's anchor afterwards ("" if the folder no longer exists).
    function removeFromFolder(anchorId, appId) {
        anchorId = shortId(anchorId);
        var f = folders[anchorId];
        if (!f) return "";
        var leavingAnchor = (f.apps[0] === appId);
        f.apps = f.apps.filter(function(a) { return a !== appId; });
        var at = favoriteIndexOf(anchorId);
        var newAnchor = anchorId;
        if (leavingAnchor && f.apps.length > 0) {
            // The anchor app leaves: the folder moves to the next app, which takes its slot
            newAnchor = f.apps[0];
            delete folders[anchorId];
            folders[newAnchor] = f;
            globalFavorites.addFavorite(newAnchor, at);   // folder tile, anchor app shifts right
        } else {
            globalFavorites.addFavorite(appId, at + 1);
        }
        if (f.apps.length <= 1) {
            delete folders[newAnchor];  // a folder of one is just that app
            newAnchor = "";
        }
        saveFolders();
        return newAnchor;
    }

    // Put every app back into the grid and remove the folder
    function ungroupFolder(anchorId) {
        anchorId = shortId(anchorId);
        var f = folders[anchorId];
        if (!f) return;
        var at = favoriteIndexOf(anchorId);
        f.apps.slice(1).forEach(function(a, i) { globalFavorites.addFavorite(a, at + 1 + i); });
        delete folders[anchorId];
        saveFolders();
    }

    property int appsIndexRevision: 0
    Instantiator {
        id: appsIndex
        delegate: QtObject {
            required property int index
            required property var model
            readonly property string fid: model.favoriteId !== undefined ? String(model.favoriteId) : ""
            readonly property string name: String(model.display)
            readonly property var icon: model.decoration
            readonly property int row: index
        }
        onObjectAdded: kicker.appsIndexRevision++
        onObjectRemoved: kicker.appsIndexRevision++
    }
    Connections {
        target: rootModel
        function onRefreshed() { appsIndex.model = rootModel.modelForRow(2); }
    }

    function resetDragSource() {
        dragSource = null;
    }

    function enableHideOnWindowDeactivate() {
        kicker.hideOnWindowDeactivate = true;
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Edit Applications…")
            icon.name: "kmenuedit"
            visible: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
            onTriggered: {
                if (processRunner && processRunner.runMenuEditor) {
                    processRunner.runMenuEditor();
                } else {
                    openKMenuEdit();
                }
            }
        }
    ]

    Component.onCompleted: {
        if (Plasmoid.hasOwnProperty("activationTogglesExpanded")) {
            Plasmoid.activationTogglesExpanded = !kicker.isDash
        }

        windowSystem.focusIn.connect(enableHideOnWindowDeactivate);
        kicker.hideOnWindowDeactivate = true;

        dragHelper.dropped.connect(resetDragSource);
        loadFolders();
    }
}