// Lysview - one line of a Panel that is on or off. A tap anywhere on it changes that.
import QtQuick 2.0

Item {
    id: toggle
    property string name: ""
    property string detail: ""
    property bool on: false
    property bool reached: false                  // it is not only on: it works
    property bool last: false
    signal tapped()
    width: parent ? parent.width : 0; height: 84

    Text { y: 15; width: parent.width - 96; text: toggle.name; color: theme.text; font.pixelSize: 24; elide: Text.ElideRight }
    Text { y: 47; width: parent.width - 96; text: toggle.detail; color: theme.text2; font.pixelSize: 18; elide: Text.ElideRight }
    Rectangle {
        x: parent.width - width; anchors.verticalCenter: parent.verticalCenter; width: 68; height: 38; radius: 19
        color: toggle.on ? theme.good : theme.surface
        border.width: 1
        border.color: toggle.on ? theme.good : theme.border
        Rectangle {
            x: toggle.on ? 33 : 4; y: 4; width: 30; height: 30; radius: 15; color: "#ffffff"
            Behavior on x { NumberAnimation { duration: 140 } }
        }
    }
    MouseArea { objectName: toggle.objectName + "Key"; anchors.fill: parent; onClicked: toggle.tapped() }
    Rectangle { y: parent.height - 1; width: parent.width; height: 1; visible: !toggle.last; color: theme.border }
}
