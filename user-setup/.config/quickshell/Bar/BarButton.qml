import QtQuick
import QtQuick.Layouts
import "../Containers"
import ".."

ContainerRectangle {
  id: button

  property bool active: false
  property alias text: label.text
  readonly property color contentColor: active ? Colors.on_primary : Colors.on_background
  default property alias extraContent: row.data

  signal clicked()

  implicitWidth: row.implicitWidth + Settings.marginBig
  color: active ? Colors.primary : Colors.background

  RowLayout {
    id: row
    anchors.centerIn: parent
    spacing: Settings.marginMedium

    ContainerLabel {
      id: label
      color: button.contentColor
    }
  }

  MouseArea {
    anchors.fill: parent
    onClicked: button.clicked()
  }
}
