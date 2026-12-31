// Lysview - one line of a Panel where one of a few is chosen: a name and, below it, all that can be chosen, side by side.
import QtQuick 2.0

Item {
    id: choice
    property string name: ""
    property string detail: ""                    // at the right of the name, if there is something to say
    property var options: []
    property int current: 0
    property bool last: false
    signal picked(int which)
    width: parent ? parent.width : 0; height: 122

    Text { id: title; y: 14; text: choice.name; color: theme.text; font.pixelSize: 24; opacity: choice.enabled ? 1 : .5 }
    Text { y: 16; x: title.width + 24; width: parent.width - x; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: choice.detail; color: theme.text2; font.pixelSize: 19; opacity: choice.enabled ? 1 : .5 }
    Rectangle {
        y: 50; width: parent.width; height: 58; radius: 18
        color: theme.surface; border.width: 1; border.color: theme.border
        opacity: choice.enabled ? 1 : .5
        Row {
            x: 4; y: 4; spacing: 4
            Repeater {
                model: choice.options
                Item {                                  // no Rectangle with properties of its own and a colour that is chosen: see carTile in main.qml
                    objectName: choice.objectName + index
                    property string label: modelData
                    property bool chosen: choice.current === index
                    width: (choice.width - 8 - 4 * Math.max(0, choice.options.length - 1)) / Math.max(1, choice.options.length); height: 50
                    Rectangle { anchors.fill: parent; radius: 14; visible: parent.chosen; color: theme.main }
                    Rectangle { anchors.fill: parent; radius: 14; visible: press.pressed && !parent.chosen; color: theme.raised }
                    Text { anchors.centerIn: parent; text: modelData; color: parent.chosen ? theme.mainText : theme.text2; font.pixelSize: 20; font.weight: parent.chosen ? Font.DemiBold : Font.Normal }
                    MouseArea { id: press; anchors.fill: parent; anchors.topMargin: -6; anchors.bottomMargin: -6; onClicked: choice.picked(index) }
                }
            }
        }
    }
    Rectangle { y: parent.height - 1; width: parent.width; height: 1; visible: !choice.last; color: theme.border }
}
