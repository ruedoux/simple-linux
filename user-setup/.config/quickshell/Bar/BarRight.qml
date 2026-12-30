import QtQuick
import QtQuick.Layouts
import "../Containers"
import "../Notifications"
import "../Tray"
import ".."

Item {
  Layout.fillWidth: true
  implicitHeight: parent.height

  readonly property bool hasUnreadNotifications: EventBus.unreadNotifications > 0

  RowLayout {
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: Settings.marginSmall

    BarButton {
      text: "󰃜"
      onClicked: EventBus.runDetached([Settings.slUserPath, "controller", "switch-theme-mode"], Settings.logPath)
    }

    BarButton {
      text: "󰸉"
      active: EventBus.wallpaperVisible
      onClicked: EventBus.wallpaperVisible = !EventBus.wallpaperVisible
    }

    BarButton {
      id: systemUsage
      text: "󰍛" + String(BarServices.cpuUsage).padStart(3) + "%"
      active: BarServices.processApp.running
      onClicked: BarServices.processApp.running = !BarServices.processApp.running

      ContainerLabel {
        text: "" + String(BarServices.memUsage).padStart(3) + "%"
        color: systemUsage.contentColor
      }
    }

    BarButton {
      text: " " + String(BarServices.volume).padStart(3) + "%"
      active: BarServices.volumeApp.running
      onClicked: BarServices.volumeApp.running = !BarServices.volumeApp.running
    }

    BarButton {
      text: "󰣺 " + BarServices.network
      active: BarServices.networkApp.running
      onClicked: BarServices.networkApp.running = !BarServices.networkApp.running
    }

    Tray {}

    BarButton {
      text: ""
      active: EventBus.notificationCenterVisible || hasUnreadNotifications
      onClicked: EventBus.notificationCenterVisible = !EventBus.notificationCenterVisible
    }

    ContainerRectangle {
      implicitWidth: timeRow.implicitWidth + Settings.marginBig

      ContainerLabel {
        id: timeRow
        anchors.centerIn: parent
        text: "󰥔 " + BarServices.time
      }
    }
  }
}
