// Lysview - one key of the keyboard.
import QtQuick 2.0

Item {
    id: cap
    property string label: ""
    property bool strong: false
    property bool lit: false
    property bool repeats: false                  // as long as it is held
    signal tapped()
    height: 62

    Rectangle {
        anchors.fill: parent; radius: 12
        color: cap.strong ? (press.pressed ? theme.mainDown : theme.main) : (press.pressed || cap.lit ? theme.raised : theme.card)
        border.width: cap.strong ? 0 : 1
        border.color: (press.pressed || cap.lit) ? theme.borderStrong : theme.border
    }
    Text { anchors.centerIn: parent; text: cap.label; color: cap.strong ? theme.mainText : theme.text; font.pixelSize: cap.label.length > 1 ? 22 : 28; font.weight: cap.strong ? Font.DemiBold : Font.Normal }
    MouseArea { id: press; anchors.fill: parent; onPressed: cap.tapped() }
    Timer { interval: 150; repeat: true; running: cap.repeats && press.pressed && wait.done; onTriggered: cap.tapped() }
    Timer { id: wait; property bool done: false; interval: 500; running: cap.repeats && press.pressed; onRunningChanged: if (running) done = false; onTriggered: done = true }
}
