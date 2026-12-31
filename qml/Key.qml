// Lysview - a button; strong: the one to press next.
import QtQuick 2.0

Item {
    id: key
    property string label: ""
    property bool strong: false
    property int fontSize: 24
    signal tapped()
    height: 72
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent; radius: 16
        color: key.strong ? theme.main : theme.card
        border.width: key.strong ? 0 : 1
        border.color: theme.border
    }
    Rectangle {
        anchors.fill: parent; radius: 16
        visible: press.pressed
        color: key.strong ? theme.mainDown : theme.raised
        border.width: key.strong ? 0 : 1
        border.color: theme.borderStrong
    }
    Text {
        anchors.centerIn: parent
        text: key.label
        color: key.strong ? theme.mainText : theme.text
        font.pixelSize: key.fontSize
        font.weight: key.strong ? Font.DemiBold : Font.Normal
    }
    MouseArea { id: press; anchors.fill: parent; onClicked: key.tapped() }
}
