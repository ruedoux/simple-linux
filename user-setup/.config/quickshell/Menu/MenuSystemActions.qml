import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import ".."
import "../Containers"

RowLayout {
  Layout.fillWidth: true
  anchors.margins: Settings.marginSmall
  spacing: Settings.marginSmall
  Layout.preferredHeight: Settings.menuItemSize

  component ActionButton: ContainerRectangle {
    id: button
    required property string icon
    required property string message
    required property string postCommand

    implicitHeight: Settings.menuItemSize
    implicitWidth: Settings.menuItemSize
    color: mouseArea.containsMouse ? Colors.primary : Colors.background

    IconImage {
      width: Settings.fontSize
      height: Settings.fontSize
      anchors.centerIn: parent
      source: Quickshell.iconPath(button.icon, true)
    }

    MouseArea {
      id: mouseArea
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      hoverEnabled: true
      onClicked: Quickshell.execDetached(["hyprshutdown", "-t", button.message, "--post-cmd", button.postCommand])
    }
  }

  ActionButton {
    icon: "system-shutdown"
    message: "Shutting down..."
    postCommand: "shutdown -P 0"
  }

  ActionButton {
    icon: "system-restart"
    message: "Restarting..."
    postCommand: "shutdown -r 0"
  }

  ActionButton {
    icon: "system-log-out"
    message: "Logging out..."
    postCommand: "loginctl terminate-user $USER"
  }
}
