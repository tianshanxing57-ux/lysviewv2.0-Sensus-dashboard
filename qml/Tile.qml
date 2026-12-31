// Lysview - a tile with a picture, a name and a line below it.
import QtQuick 2.0

Item {
    id: tile
    property string name: ""
    property string detail: ""
    property string picture: ""
    signal tapped()

    Rectangle {
        anchors.fill: parent; radius: 18
        color: press.pressed ? theme.raised : theme.card
        border.width: 1
        border.color: press.pressed ? theme.borderStrong : theme.border
    }
    Image { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; source: tile.picture + theme.end }
    Text { id: title; x: 88; y: (parent.height - height - detail.height - 2) / 2; width: parent.width - x - 16; text: tile.name; color: theme.text; font.pixelSize: 26; font.weight: Font.DemiBold; elide: Text.ElideRight }
    Text { id: detail; x: 88; y: title.y + title.height + 2; width: parent.width - x - 16; text: tile.detail; color: theme.text2; font.pixelSize: 20; elide: Text.ElideRight }
    MouseArea { id: press; anchors.fill: parent; onClicked: tile.tapped() }
}
