// Lysview - the car stage of the home page, as in the 2.2.0 simulator. The head unit cannot draw 3D, so the pictures in car3d/ were
// rendered from the simulator's model (art/stage3d.py): 24 views, each for day and night, and what changes on top of them:
// two more wheel positions, six moments of the airflow, and the front and rear lamps switched off.
// For Qt 5.1 only the Drive view moves (airflow, wheels, a little shake, and the turn to the side when it starts). Every other
// button shows a still picture, so nothing runs on this page unless Drive is on.
import QtQuick 2.0

Item {
    id: stage
    width: 700; height: 350

    property bool zh: true
    property bool custom: own.status === Image.Ready     // a picture from the USB stick takes the model's place
    property string ownSource: ""
    function tr(en, cn) { return zh ? cn : en }

    property int view: 3                                  // 0..23, 15 degrees apart. 0 side, 3 front 3/4, 6 front, 18 rear, 21 rear 3/4
    property int target: 3
    property bool holo: false
    property bool drive: false
    property bool dark: false                             // Lights: the model's lamps switched off
    property bool beamOn: false                           // Lights: the beam over a picture of one's own
    property int flow: 0
    property int wheel: 0
    property string t: theme.day ? "d" : "n"
    property bool flowing: (drive || holo) && !custom     // airflow shown: moving in Drive, one still frame in Holo

    function turnTo(v) { turning.stop(); target = v; view = v }                       // at once, no animation
    function toggleDrive() { drive = !drive; wheel = 0; flow = 0; if (drive) { target = 0; if (view !== 0) turning.restart() } else turning.stop() }
    function toggleLights() { if (custom) beamOn = !beamOn; else dark = !dark }

    Timer {                                               // Drive only: to the side view, the short way round
        id: turning
        interval: 45; repeat: true
        onTriggered: {
            var d = (stage.target - stage.view + 24) % 24
            if (d === 0) { stop(); return }
            stage.view = (stage.view + (d <= 12 ? 1 : 23)) % 24
        }
    }
    Timer {                                               // the Drive view: the only loop on this page
        interval: 80; repeat: true; running: stage.drive && !stage.custom && stage.visible
        onTriggered: { stage.flow = (stage.flow + 1) % 6; stage.wheel = (stage.wheel + 1) % 3 }
    }

    Image { anchors.fill: parent; source: theme.day ? "stage-day.png" : "stage-night.png" }
    Shot { visible: !stage.custom; name: "floor-" + stage.t }

    Item {                                                // the car, shaking a little while it drives
        objectName: "vehicle"
        width: parent.width; height: parent.height
        visible: !stage.custom
        y: stage.drive && stage.wheel === 1 ? 1 : 0
        Shot { name: "c" + stage.t + stage.view }
        Shot { visible: stage.drive && stage.wheel === 1; name: stage.drive ? "w" + stage.t + stage.view + "_1" : "" }
        Shot { visible: stage.drive && stage.wheel === 2; name: stage.drive ? "w" + stage.t + stage.view + "_2" : "" }
        Shot { id: frontOff; objectName: "lamps"; visible: stage.dark; name: stage.dark ? "f" + stage.t + stage.view : "" }
        Shot { id: rearOff; visible: stage.dark; name: stage.dark ? "r" + stage.t + stage.view : "" }
    }
    Repeater {                                            // Drive: all six stay loaded, so nothing flickers. Holo: only the first, still
        model: 6
        Shot {
            opacity: stage.drive ? 1 : 0.4
            visible: stage.flowing && stage.flow === index
            name: stage.flowing && (stage.drive || index === 0) ? "a" + stage.t + stage.view + "_" + index : ""
        }
    }

    Image {
        id: own
        objectName: "own"
        x: 140; y: 24; width: 420; height: 420 * 450 / 640; smooth: true; cache: false
        source: stage.ownSource
    }
    Image { id: beam; anchors.fill: own; smooth: true; visible: stage.custom && stage.beamOn; source: "lamps.png" }

    MouseArea {                                           // drag to turn the car
        anchors.fill: parent
        enabled: !stage.custom
        property real from: 0
        onPressed: { from = mouse.x; turning.stop() }
        onPositionChanged: {
            var steps = (mouse.x - from) / 18
            steps = steps > 0 ? Math.floor(steps) : Math.ceil(steps)
            if (steps !== 0) { stage.view = ((stage.view - steps) % 24 + 24) % 24; from += steps * 18 }
        }
    }

    // ---- what lies over the picture ----
    Rectangle { anchors.fill: parent; radius: 18; color: "transparent"; border.width: 1; border.color: theme.border }
    Item {                                                // four corner brackets
        anchors.fill: parent; opacity: 0.6
        Rectangle { x: 10; y: 10; width: 16; height: 2; color: theme.main }
        Rectangle { x: 10; y: 10; width: 2; height: 16; color: theme.main }
        Rectangle { x: parent.width - 26; y: 10; width: 16; height: 2; color: theme.main }
        Rectangle { x: parent.width - 12; y: 10; width: 2; height: 16; color: theme.main }
        Rectangle { x: 10; y: parent.height - 12; width: 16; height: 2; color: theme.main }
        Rectangle { x: 10; y: parent.height - 26; width: 2; height: 16; color: theme.main }
        Rectangle { x: parent.width - 26; y: parent.height - 12; width: 16; height: 2; color: theme.main }
        Rectangle { x: parent.width - 12; y: parent.height - 26; width: 2; height: 16; color: theme.main }
    }

    Rectangle {
        x: 20; y: 16; height: 28; width: badge.width + 24; radius: 14
        color: theme.hudBg; border.width: 1; border.color: theme.borderStrong
        Row {
            id: badge
            anchors.centerIn: parent; spacing: 7
            Rectangle { width: 6; height: 6; radius: 3; color: theme.main; anchors.verticalCenter: parent.verticalCenter }
            Text { text: stage.custom ? "VOLVO SENSUS" : "3D · VOLVO S60 B4"; color: theme.main; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
    }

    Row {
        anchors.right: parent.right; anchors.rightMargin: 20; y: 16; spacing: 7
        Chip { objectName: "studioKey"; visible: !stage.custom; label: stage.tr("Real", "写实"); on: !stage.holo; onTapped: stage.holo = false }
        Chip { objectName: "holoKey"; visible: !stage.custom; label: stage.tr("Holo", "全息"); on: stage.holo; onTapped: stage.holo = true }
        Chip { objectName: "driveKey"; visible: !stage.custom; label: stage.tr("Drive", "行驶"); on: stage.drive; onTapped: stage.toggleDrive() }
        Chip { objectName: "lightsKey"; label: stage.tr("Lights", "灯光"); on: stage.custom ? stage.beamOn : !stage.dark; onTapped: stage.toggleLights() }
        Chip {                                            // turns the car 45 degrees at once, in place of spinning round
            objectName: "spinKey"; visible: !stage.custom; label: ""; width: 36
            onTapped: { turning.stop(); stage.view = (stage.view + 3) % 24; stage.target = stage.view }
            Image { anchors.centerIn: parent; width: 14; height: 14; source: "forward" + theme.end }
        }
    }

    Text {
        x: 20; y: parent.height - 30
        text: "VOLVO S60 B4 · " + stage.tr("Grey", "海盐灰")
        color: theme.text; opacity: 0.85; font.pixelSize: 12; font.weight: Font.DemiBold
        visible: !stage.custom
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 38; width: views.width + 8; height: 30; radius: 15
        visible: !stage.custom
        color: theme.hudBg; border.width: 1; border.color: theme.border
        Row {
            id: views
            anchors.centerIn: parent
            Repeater {
                model: [[3, "3/4 F", "前3/4"], [0, "Side", "正侧"], [6, "Front", "正前"], [21, "3/4 R", "后3/4"], [18, "Rear", "正后"]]
                Chip {
                    objectName: "view" + modelData[0]
                    flat: true; height: 22
                    label: stage.tr(modelData[1], modelData[2])
                    on: stage.view === modelData[0]
                    onTapped: stage.turnTo(modelData[0])
                }
            }
        }
    }

    Text {
        anchors.right: parent.right; anchors.rightMargin: 20; y: parent.height - 30
        visible: !stage.custom
        text: stage.tr("Drag to turn", "拖拽旋转")
        color: theme.text2; font.pixelSize: 12
    }
}
