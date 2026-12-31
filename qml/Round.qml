// Lysview - a round button with a picture and no words; `name` says what it does. bare: without its disc.
import QtQuick 2.0

Item {
    id: key
    property string name: ""
    property string picture: ""
    property bool bare: false
    property int iconSize: 28
    signal tapped()
    width: 58; height: 58
    opacity: enabled ? 1 : 0.35

    Rectangle {
        anchors.fill: parent; radius: 29
        color: press.pressed ? theme.raised : (key.bare ? "transparent" : theme.card)
        border.width: (!key.bare || press.pressed) ? 1 : 0
        border.color: press.pressed ? theme.borderStrong : theme.border
    }
    Image { anchors.centerIn: parent; width: key.iconSize; height: key.iconSize; source: key.picture + theme.end }
    MouseArea { id: press; anchors.fill: parent; anchors.margins: -6; onClicked: key.tapped() }
}
