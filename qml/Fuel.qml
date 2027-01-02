// Lysview - the ceiling fuel prices of the chosen town's province, see Online.qml.
import QtQuick 2.0

Item {
    id: page
    signal placeAsked()
    property var chosenObj: online.currentFuelObj
    property bool isUp: chosenObj.delta > 0

    // Hero card
    Rectangle {
        x: 24; y: 92; width: parent.width - 48; height: 148; radius: 18
        color: theme.dialog; border.width: 1; border.color: theme.border

        Column {
            x: 26; anchors.verticalCenter: parent.verticalCenter; spacing: 5
            Row {
                spacing: 12
                Text { text: page.chosenObj.code + "#"; color: theme.main; font.pixelSize: 34; font.weight: Font.Bold }
                Text { y: 9; text: plane.zh ? page.chosenObj.zh : page.chosenObj.en; color: theme.text; font.pixelSize: 23; font.weight: Font.DemiBold }
            }
            Text { objectName: "fuelPlace"; width: 340; elide: Text.ElideRight; text: online.fuelPlace + plane.tr(" (Ceiling price)", "（最高零售限价）"); color: theme.text2; font.pixelSize: 19 }
            Text { text: plane.tr("Changed on ", "调价日期：") + (online.fuelData ? online.fuelData.date : "--"); color: theme.text2; opacity: 0.85; font.pixelSize: 17 }
        }

        Column {
            anchors.right: parent.right; anchors.rightMargin: 26; anchors.verticalCenter: parent.verticalCenter; spacing: 8
            Row {
                anchors.right: parent.right; spacing: 6
                Text {
                    text: (plane.zh ? "" : "¥") + online.money(page.chosenObj.price)
                    color: theme.text; font.pixelSize: 50; font.weight: Font.Light
                }
                Text {
                    y: 26
                    text: plane.tr("/L", "元/升")
                    color: theme.text2; font.pixelSize: 19
                }
            }
            Rectangle {
                anchors.right: parent.right
                width: deltaLabel.width + 24; height: 32; radius: 14
                color: theme.surface; border.width: 1
                border.color: page.isUp ? theme.danger : theme.good
                Text {
                    id: deltaLabel
                    anchors.centerIn: parent
                    text: plane.tr("vs prev ", "较上轮 ") + (page.isUp ? "+" : "") + online.money(page.chosenObj.delta)
                    color: page.isUp ? theme.danger : theme.good
                    font.pixelSize: 17
                }
            }
        }
    }

    // Grade list panel
    Panel {
        id: listPanel
        y: 258
        Repeater {
            model: online.cnPrices
            Item {
                objectName: "fuelRow" + index
                property bool chosen: modelData.code === online.fuel
                property bool rowUp: modelData.delta > 0
                width: parent ? parent.width : 0; height: 66
                Rectangle { x: 0; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: theme.main; visible: parent.chosen }
                Rectangle { anchors.fill: parent; radius: 10; color: theme.raised; opacity: 0.5; visible: rowPress.pressed }
                Text {
                    x: 18; anchors.verticalCenter: parent.verticalCenter; width: 300; elide: Text.ElideRight
                    text: plane.zh ? modelData.zh : modelData.en
                    color: parent.chosen ? theme.main : theme.text
                    font.pixelSize: 23; font.weight: parent.chosen ? Font.DemiBold : Font.Normal
                }
                Text {
                    anchors.right: priceText.left; anchors.rightMargin: 24; anchors.verticalCenter: parent.verticalCenter
                    text: (parent.rowUp ? "+" : "") + online.money(modelData.delta)
                    color: parent.rowUp ? theme.danger : theme.good
                    font.pixelSize: 20
                }
                Text {
                    id: priceText
                    anchors.right: unitText.left; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                    text: (plane.zh ? "" : "¥") + online.money(modelData.price)
                    color: parent.chosen ? theme.main : theme.text
                    font.pixelSize: 30
                }
                Text {
                    id: unitText
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    text: plane.tr("/L", "元/升")
                    color: theme.text2; font.pixelSize: 18
                }
                Rectangle { y: parent.height - 1; width: parent.width; height: 1; visible: index < online.cnPrices.length - 1; color: theme.border }
                MouseArea { id: rowPress; anchors.fill: parent; onClicked: online.setFuel(modelData.code) }
            }
        }
    }

    Key {
        objectName: "fuelKind"
        x: 24; y: 618; width: parent.width - 48; height: 68
        label: plane.zh ? ("首页显示：" + page.chosenObj.zh + "（点击切换）") : ("Home tile: " + page.chosenObj.en + " · Tap to cycle")
        onTapped: online.nextFuel()
    }

    Column {
        x: 34; y: 706; width: parent.width - 68; spacing: 8
        Text {
            objectName: "fuelState"
            width: parent.width; wrapMode: Text.WordWrap
            text: online.province === "" ? plane.tr("No prices for this place. Choose the town again under Weather.", "没有这个地区的油价。请在天气页重新选择城市。")
                : online.fuelOf > 0 && !online.fuelData ? plane.tr("The source has no prices for this province now.", "数据源暂时没有这个省份的油价。")
                : online.fuelFailed > 0 && !online.fuelData ? plane.tr("No prices yet. It is tried again by itself.", "暂未获取到这个省份的油价，稍后自动重试。")
                : online.fuelOf > 0 ? plane.tr("Updated online", "已联网更新")
                : online.fuelFailed > 0 ? plane.tr("Not updated: showing the last prices there were. It is tried again by itself.", "暂未更新成功，显示的是已保存的价格，稍后自动重试。")
                : plane.tr("Getting the prices...", "正在更新油价...")
            color: theme.text; font.pixelSize: 19
        }
        Text {
            width: parent.width; wrapMode: Text.WordWrap
            text: plane.tr("Source: Eastmoney data centre. The price at the pump is what counts.", "数据来源：东方财富数据中心。实际价格以加油站标价为准。")
            color: theme.text2; font.pixelSize: 16
        }
    }
}
