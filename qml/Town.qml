// Lysview - where the town is chosen that Weather is for.
import QtQuick 2.0

Item {
    id: page
    property string typed: ""
    property var found: []
    property string says: plane.tr("Type your town, then tap Find.", "请用拼音输入城市名称（如 Changzhou），然后点击查找。")
    signal done()
    onVisibleChanged: if (visible) { typed = ""; found = []; says = plane.tr("Type your town, then tap Find.", "请用拼音输入城市名称（如 Changzhou），然后点击查找。") }

    function find() {
        var name = typed.trim()
        if (name.length < 2) return
        found = []; says = plane.tr("Looking for ", "正在查找：") + name
        online.fetch(2, "/v1/search?name=" + encodeURIComponent(name) + "&count=4&language=" + (plane.zh ? "zh" : "en") + "&format=json", function(o) {
            found = o && o.results || []
            says = !o ? plane.tr("No answer. Check that the car is online.", "无响应，请检查车机网络连接。")
                : found.length ? "" : plane.tr("No town with that name was found.", "未找到该城市，请重试。")
        })
    }
    Rectangle {
        x: 24; y: 100; width: parent.width - 48; height: 66; radius: 16
        color: theme.card; border.width: 2; border.color: theme.main
        Text {
            objectName: "townTyped"; x: 24; width: parent.width - 48; anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideLeft; font.pixelSize: 25
            color: page.typed ? theme.text : theme.text2
            text: page.typed || plane.tr("City / Town", "城市名称")
        }
    }
    Text { objectName: "townSays"; x: 34; y: 188; width: parent.width - 68; visible: text !== ""; wrapMode: Text.WordWrap; text: page.says; color: theme.text2; font.pixelSize: 22 }
    Panel {
        y: 182; visible: page.found.length > 0
        Repeater {
            model: page.found
            Item {
                objectName: "town" + index
                width: parent.width; height: 64
                Rectangle { anchors.fill: parent; radius: 10; color: theme.raised; visible: townPress.pressed }
                Text { x: 4; width: 270; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: theme.text; font.pixelSize: 24 }
                Text { x: 282; width: parent.width - 286; elide: Text.ElideRight; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: [modelData.admin2, modelData.admin1, modelData.country_code === "CN" && modelData.admin1 ? "" : modelData.country].filter(Boolean).join(", "); color: theme.text2; font.pixelSize: 19 }
                Rectangle { y: parent.height - 1; width: parent.width; height: 1; visible: index < page.found.length - 1; color: theme.border }
                MouseArea { id: townPress; anchors.fill: parent; onClicked: { online.choose(modelData); page.done() } }
            }
        }
    }
    // Quick preset cities (Jiangsu / Changzhou area matching simulator)
    Row {
        x: 24; y: 394; spacing: 10; visible: page.found.length === 0
        Repeater {
            model: [
                { name: "常州", en: "Changzhou", latitude: 31.81, longitude: 119.97, admin1_id: 1806260 },
                { name: "无锡", en: "Wuxi",      latitude: 31.49, longitude: 120.31, admin1_id: 1806260 },
                { name: "苏州", en: "Suzhou",    latitude: 31.30, longitude: 120.58, admin1_id: 1806260 },
                { name: "南京", en: "Nanjing",   latitude: 32.06, longitude: 118.80, admin1_id: 1806260 }
            ]
            Key {
                width: (page.width - 48 - 30) / 4; height: 54; fontSize: 20
                label: plane.zh ? modelData.name : modelData.en
                onTapped: { online.choose({ name: plane.zh ? modelData.name : modelData.en, latitude: modelData.latitude, longitude: modelData.longitude, admin1_id: modelData.admin1_id }); page.done() }
            }
        }
    }
    Keyboard {
        objectName: "townBoard"
        width: parent.width; anchors.bottom: parent.bottom; enter: plane.tr("Find", "查找")
        onKey: if (code === 13) page.find(); else if (code === 8) page.typed = page.typed.slice(0, -1); else if (page.typed.length < 40) page.typed += String.fromCharCode(code)
    }
}
