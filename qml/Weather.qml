// Lysview - the weather: now, the next hours, the next days.
import QtQuick 2.0

Item {
    id: page
    signal placeAsked()
    property var now: online.weather ? online.weather.current : null

    Text {
        objectName: "weatherSays"
        x: 60; width: parent.width - 120; y: 310; visible: !page.now
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: theme.text2; font.pixelSize: 26
        text: !online.placed ? plane.tr("Choose your town once. After that the weather follows the car, if the car tells where it is.", "请先选择所在城市；若车机提供定位，之后天气将自动跟随车辆位置。")
            : online.failed ? plane.tr("The weather did not come. Check that the car is online. It is tried again by itself.", "暂未获取到天气数据，请检查车机网络连接，稍后将自动重试。")
            : plane.tr("Getting the weather...", "正在获取天气...")
    }

    Item {
        anchors.fill: parent; visible: page.now !== null

        // Hero row
        Row {
            x: 34; y: 102; spacing: 24
            Image { anchors.verticalCenter: parent.verticalCenter; width: 92; height: 92; source: online.sky[0] + "-big" + theme.end }
            Text {
                objectName: "degrees"
                anchors.verticalCenter: parent.verticalCenter
                text: online.degrees; color: theme.text; font.pixelSize: 88; font.weight: Font.Light
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Text { objectName: "sky"; width: 320; text: online.sky[1]; color: theme.text; font.pixelSize: 28; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Text { objectName: "feels"; color: theme.text2; font.pixelSize: 20; text: page.now && online.known(page.now.apparent_temperature) ? plane.tr("Feels like ", "体感 ") + Math.round(page.now.apparent_temperature) + "°" : "" }
                Text { color: theme.text2; font.pixelSize: 20; text: page.now && online.known(page.now.wind_speed_10m) ? plane.tr("Wind ", "风速 ") + Math.round(page.now.wind_speed_10m) + " km/h" : "" }
            }
        }

        // Next 7 hours
        Rectangle {
            x: 24; y: 244; width: parent.width - 48; height: 196; radius: 18
            color: theme.card; border.width: 1; border.color: theme.border
            Row {
                x: 14; width: parent.width - 28; height: parent.height
                Repeater {
                    model: online.hours
                    Item {
                        objectName: "hour" + index
                        width: (parent.width) / Math.max(1, online.hours.length); height: parent.height
                        Column {
                            anchors.centerIn: parent; spacing: 10
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData[0]; color: theme.text2; font.pixelSize: 18 }
                            Image { anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 38; source: modelData[1] + theme.end }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData[2]; color: theme.text; font.pixelSize: 22; font.weight: Font.DemiBold }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData[3]; color: theme.main; font.pixelSize: 16 }
                        }
                    }
                }
            }
        }

        // Next 3 days
        Panel {
            y: 462
            Repeater {
                model: online.days
                Item {
                    objectName: "day" + index
                    width: parent.width; height: 70
                    Text { x: 0; width: 150; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: theme.text; font.pixelSize: 21; font.weight: Font.DemiBold }
                    Row {
                        x: 156; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                        Image { width: 28; height: 28; anchors.verticalCenter: parent.verticalCenter; source: modelData[1][0] + theme.end }
                        Text { width: 156; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: modelData[1][1]; color: theme.text2; font.pixelSize: 21 }
                    }
                    Text { x: 356; anchors.verticalCenter: parent.verticalCenter; text: modelData[2]; color: theme.main; font.pixelSize: 19 }
                    Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: modelData[3]; color: theme.text; font.pixelSize: 21 }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; visible: index < online.days.length - 1; color: theme.border }
                }
            }
        }
    }

    Place { credit: plane.tr("CMA model, via Open-Meteo.com", "中国气象局模型 · Open-Meteo.com"); onChangeAsked: page.placeAsked() }
}
