import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import ".."

Item {
  Layout.preferredWidth: workspaceRow.implicitWidth
  implicitHeight: parent.height

  RowLayout {
    id: workspaceRow
    anchors.centerIn: parent
    spacing: Settings.marginSmall

    Repeater {
      model: Settings.workspaceNumber

      BarButton {
        Layout.preferredWidth: Settings.marginBig * Settings.workspaceNumber.toString().length
        text: index + 1
        active: Hyprland.focusedWorkspace?.id === (index + 1)
        onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = "+ (index + 1) + " })")
      }
    }
  }
}
