import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtCore
import QtQuick.Effects

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras

import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.coreaddons 1.0 as KCoreAddons
import org.kde.plasma.private.shell

import org.kde.kwindowsystem
import org.kde.kquickcontrolsaddons

import org.kde.plasma.components as PlasmaComponents3

import org.kde.kirigami as Kirigami
import org.kde.plasma.private.sessions

RowLayout {

    spacing: Kirigami.Units.smallSpacing

    KCoreAddons.KUser { id: kuser }
    Logic { id: logic }

    SessionManagement {
        id: sessionManager
    }

    // Round icon button with a tooltip
    component FooterButton: PlasmaComponents3.ToolButton {
        property string tip
        icon.width: Kirigami.Units.iconSizes.smallMedium
        icon.height: Kirigami.Units.iconSizes.smallMedium
        implicitWidth: Kirigami.Units.gridUnit * 2
        implicitHeight: Kirigami.Units.gridUnit * 2
        display: AbstractButton.IconOnly
        text: tip
        Accessible.name: tip
        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
        PlasmaComponents3.ToolTip.visible: hovered
        PlasmaComponents3.ToolTip.text: tip
    }

    // User: round avatar and name; opens the Users settings page
    PlasmaComponents3.ToolButton {
        id: userButton
        Layout.fillHeight: false
        leftPadding: Kirigami.Units.smallSpacing
        rightPadding: Kirigami.Units.mediumSpacing
        Accessible.name: kuser.fullName
        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
        PlasmaComponents3.ToolTip.visible: hovered
        PlasmaComponents3.ToolTip.text: i18n("Account settings")
        onClicked: logic.runCommand("systemsettings kcm_users")

        contentItem: RowLayout {
            spacing: Kirigami.Units.mediumSpacing
            // Round profile picture (falls back to a generic user icon)
            Item {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium

                Image {
                    id: face
                    anchors.fill: parent
                    source: kuser.faceIconUrl
                    sourceSize.width: width * 2
                    sourceSize.height: height * 2
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    visible: false
                }
                Rectangle {
                    id: faceMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: parent
                    source: face
                    visible: face.status === Image.Ready
                    maskEnabled: true
                    maskSource: faceMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
                Kirigami.Icon {
                    anchors.fill: parent
                    source: "user-identity"
                    visible: face.status !== Image.Ready
                }
            }
            PlasmaComponents3.Label {
                text: kuser.fullName
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }
    }

    FooterButton {
        icon.name: "user-home"
        tip: i18n("Home folder")
        onClicked: logic.openUrl(StandardPaths.writableLocation(StandardPaths.HomeLocation).toString())
    }

    FooterButton {
        icon.name: "configure"
        tip: i18n("System Settings")
        onClicked: logic.runCommand("systemsettings")
    }

    Item {
        Layout.fillWidth: true
    }

    FooterButton {
        icon.name: "system-lock-screen"
        tip: i18n("Lock")
        visible: sessionManager.canLock
        onClicked: sessionManager.lock()
    }

    FooterButton {
        icon.name: "system-log-out"
        tip: i18n("Log out")
        visible: sessionManager.canLogout
        onClicked: sessionManager.requestLogout()
    }

    FooterButton {
        icon.name: "system-suspend"
        tip: i18n("Sleep")
        visible: sessionManager.canSuspend
        onClicked: sessionManager.suspend()
    }

    FooterButton {
        icon.name: "system-reboot"
        tip: i18n("Restart")
        visible: sessionManager.canReboot
        onClicked: sessionManager.requestReboot()
    }

    FooterButton {
        icon.name: "system-shutdown"
        tip: i18n("Shut down")
        visible: sessionManager.canShutdown
        onClicked: sessionManager.requestShutdown()
    }
}
