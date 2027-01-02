// Lysview - one small button lying on the car stage
import QtQuick 2.0

Item {
    id: chip
    property string label: ""
    property bool on: false
    property bool flat: false                     // no outline of its own: in a group
    signal tapped()
    width: words.width + 26; height: 28

    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: chip.on || press.pressed ? theme.main : chip.flat ? "transparent" : theme.hudBg
        border.width: chip.flat || chip.on ? 0 : 1; border.color: theme.border
    }
    Text { id: words; anchors.centerIn: parent; text: chip.label; color: chip.on || press.pressed ? theme.mainText : theme.text2; font.pixelSize: 13; font.weight: Font.DemiBold }
    MouseArea { id: press; anchors.fill: parent; anchors.margins: chip.flat ? -4 : -6; onClicked: chip.tapped() }
}
