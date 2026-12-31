// Lysview - the last line of the pages Weather and Fuel: which place they are for, who the numbers are from, and the way to another town.
import QtQuick 2.0

Item {
    id: line
    property string credit: ""
    property string actionLabel: ""
    signal changeAsked()
    x: 32; y: 748; width: parent.width - 64; height: 76
    Text { x: 0; y: 8; width: 456; elide: Text.ElideRight; text: online.where || plane.tr("No town yet", "尚未选择城市"); color: theme.text; font.pixelSize: 26; font.weight: Font.DemiBold }
    Text { x: 0; y: 44; width: 456; elide: Text.ElideRight; text: line.credit; color: theme.text2; font.pixelSize: 17 }
    Key {
        objectName: "changePlace"
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 200; height: 62; fontSize: 21
        label: line.actionLabel !== "" ? line.actionLabel : (online.placed ? plane.tr("Change town", "切换城市") : plane.tr("Choose town", "选择城市"))
        strong: !online.placed
        onTapped: line.changeAsked()
    }
}
