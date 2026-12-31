// Lysview - one line of a Panel: a name and how it stands, below it or, `aside`, at the right. A dot is green when it is as it should be, amber
// when it is to be looked at. `action` puts a button at the right.
import QtQuick 2.0

Item {
    id: stop
    property string name: ""
    property string detail: ""
    property bool reached: false
    property bool warn: false
    property bool aside: false
    property bool last: false
    property string action: ""
    signal tapped()
    width: parent ? parent.width : 0; height: aside ? 52 : 82

    Text {
        id: title
        y: stop.aside ? (parent.height - height) / 2 : 14
        width: stop.aside ? implicitWidth : words.width
        text: stop.name; color: theme.text; font.pixelSize: stop.aside ? 21 : 24; elide: Text.ElideRight
    }
    Text {
        id: words
        y: stop.aside ? (parent.height - height) / 2 : 46
        x: stop.aside ? parent.width - width : 0
        width: stop.aside ? Math.min(implicitWidth, parent.width - title.width - 42) : parent.width - (stop.action ? 148 : 34)
        text: stop.detail; color: theme.text2; font.pixelSize: stop.aside ? 19 : 18; elide: Text.ElideRight
        horizontalAlignment: stop.aside ? Text.AlignRight : Text.AlignLeft
    }
    Rectangle {
        width: 10; height: 10; radius: 5; visible: stop.reached || stop.warn
        color: stop.warn ? theme.warn : theme.good
        x: stop.aside ? words.x - 20 : parent.width - 12 - (stop.action ? 136 : 0)
        y: (parent.height - height) / 2
    }
    Item {
        visible: stop.action !== ""
        width: 118; height: 50
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        Rectangle {
            anchors.fill: parent; radius: 14
            color: press.pressed ? theme.raised : theme.card
            border.width: 1
            border.color: press.pressed ? theme.borderStrong : theme.border
        }
        Text { anchors.centerIn: parent; text: stop.action; color: theme.text; font.pixelSize: 19; font.weight: Font.Normal }
        MouseArea { id: press; objectName: stop.objectName + "Key"; anchors.fill: parent; anchors.margins: -8; enabled: stop.action !== ""; onClicked: stop.tapped() }
    }
    Rectangle { y: parent.height - 1; width: parent.width; height: 1; visible: !stop.last; color: theme.border }
}
