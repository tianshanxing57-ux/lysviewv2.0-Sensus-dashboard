// Lysview - Volvo Sensus IHU 3.2 dashboard UI aligned with the 2.2.0 simulator.
//
// The window covers all 768 x 1024 pixels, see-through; view/shell.cpp sets the properties below. 748 x 856 of it are the app's in
// full view. view/screen.c draws the phone's picture over this page.
import QtQuick 2.0

Item {
    id: plane
    width: 768; height: 1024

    // ---- properties driven by view/shell.cpp (do not rename) ----
    property int safeX: 0
    property int safeY: 0
    property int safeWidth: 0
    property int safeHeight: 0
    property int freeY: 0                         // on the home screen a banner of the unit covers what is above
    property int layoutState: 0                   // 3: a place on the home screen, 4: full view
    property int car: 0                           // -2: unknown CarPlay, -1: out of reach, 0: not found yet, 1: ready, 2: iPhone connected
    property int size: 0                          // 0: car's own, 1: full after unplug, 2: full, 3: car's own after unplug
    property int live: 0                          // 0: no, 1: asking iPhone, 2: picture shown, <0: error
    property int pictureHeight: 0
    signal fullScreenAsked()
    signal command(int what, int value)           // 1: picture size, 2: show CarPlay, 3: touch, 8: all shut, 20: look, 22: accent, 30..37: Android Auto, 40..46: kept/chosen/fuel, 60..63: Android touch
    property int android: 0
    property int androidStage: 0
    property int androidPicture: 0
    property bool androidShown: false
    property int androidBad: 0
    property int androidFps: 30
    property int androidSize: 100
    property string androidHead: ""
    property string androidDetail: ""
    property string androidName: ""
    property string carSays: ""
    property int look: 0                          // 0: follow car, 1: light, 2: dark
    property int picture: 0                       // 1: custom USB car picture present
    property int accent: 0                        // 0..4 (see Theme.qml)
    property int granted: 0
    property string at: ""
    property string kept: ""
    property string fuelKept: ""                  // the last fuel prices that came
    // chosen format: apps(unused)|weatherPill|fuelPill|unused|lang(en/zh)|carInfo|fuelCode
    property string chosen: ""
    property var choices: chosen === "" ? [] : chosen.split("|")
    function wants(which) { return choices.length <= which || choices[which] !== "0" } // 1 weather, 2 fuel, 5 carInfo
    property bool zh: choices.length <= 4 || choices[4] !== "en"                       // default: Chinese
    property string fuelCode: (choices.length > 6 && online.isCnFuel(choices[6])) ? choices[6] : "95"
    function tr(en, cn) { return zh ? cn : en }
    function choose(which, value) {
        var c = [
            choices.length > 0 ? choices[0] : "",
            wants(1) ? "1" : "0",
            wants(2) ? "1" : "0",
            wants(3) ? "1" : "0",
            zh ? "zh" : "en",
            wants(5) ? "1" : "0",
            fuelCode
        ]
        c[which] = String(value)
        var s = c.join("|")
        command(45, 0)
        for (var i = 0; i < s.length; i++) command(45, s.charCodeAt(i))
        command(45, -1)
        chosen = s
    }

    property int tab: 0                           // 0 look, 1 home, 2 phones, 3 car
    property var tabs: zh ? ["外观", "首页", "手机", "车辆"] : ["Look", "Home", "Phones", "Car"]
    function openTab(which) { tab = which; page = "setup" }
    property int pace: 220

    Theme {
        id: theme
        accent: plane.accent >= 0 && plane.accent < accents.length ? plane.accent : 0
        day: plane.look === 1 || (plane.look === 0 && carPage.day)
    }

    Online {
        id: online
        objectName: "online"
        granted: plane.granted; at: plane.at
        zh: plane.zh
        selectedFuel: plane.fuelCode
        fuelWanted: plane.wants(2)
        awake: plane.full && !plane.showing && !plane.androidShown && (plane.page === "home" || plane.page === "weather" || plane.page === "fuel" || plane.page === "town")
        page: plane.page
        onCommand: plane.command(what, value)
        onFuelPicked: plane.choose(6, code)
    }
    onKeptChanged: online.kept = kept
    onFuelKeptChanged: online.fuelKept = fuelKept
    property string townFor: "home"

    property bool large: size === 1 || size === 2
    property bool full: layoutState === 4
    property bool showing: full && live === 2
    property date now: new Date()
    Timer { interval: 2000; repeat: true; triggeredOnStart: true; running: true; onTriggered: plane.now = new Date() }

    property var zhWeekdays: ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
    property string homeDate: zh
        ? ((now.getMonth() + 1) + "月" + now.getDate() + "日 " + zhWeekdays[now.getDay()])
        : Qt.formatDate(now, "ddd d MMM")

    property string page: "home"
    onPageChanged: {
        if (mirrors !== (page === "aa")) { mirrors = !mirrors; if (mirrors) fresh = false; command(31, mirrors ? 1 : 0) }
    }
    property bool mirrors: false
    property bool fresh: false
    function offer() { if (fresh && full && !showing && (page === "home" || page === "android")) page = "aa" }
    onAndroidStageChanged: { fresh = androidStage === 6; offer(); if (androidStage !== 6 && page === "aa") page = "android" }
    onAndroidPictureChanged: if (!androidPicture && page === "aa") page = "android"
    onShowingChanged: if (showing) page = "home"
    onFullChanged: { if (!full) { page = "home"; command(2, 0) } else { offer(); ready.restart() } }

    // Non-blocking toast message
    property string toastText: ""
    function notify(msg) { toastText = msg; toastTimer.restart() }
    Timer { id: toastTimer; interval: 2200; onTriggered: plane.toastText = "" }

    // Alarm banner on top of every page except car status
    property string alarm: carPage.alarm
    onAlarmChanged: if (alarm !== "") away.restart(); else away.stop()
    property int told: 9000
    Timer { id: away; interval: plane.told }

    property string why: live === -1 ? tr("The car's CarPlay picture was not found.", "未找到车机 CarPlay 画面。")
                       : live === -2 ? tr("The car's CarPlay program did not answer.", "车机 CarPlay 服务未响应。")
                       : live === -3 ? tr("The iPhone sent no picture.", "iPhone 未发送画面。")
                       : live === -4 ? tr("The car has no second video decoder free.", "车机无空闲的第二路视频解码器。") : ""
    property string note: {
        if (car === -2) return tr("This car has another CarPlay program. Nothing was changed.", "此车机 CarPlay 版本不匹配，未做任何更改。")
        if (car === -1) return tr("The car's CarPlay program is out of reach. Nothing was changed.", "无法访问车机 CarPlay 服务，未做任何更改。")
        if (live === 1) return tr("Asking the iPhone for its picture.", "正在请求 iPhone 画面...")
        if (live < 0) return why
        if (car === 1 && waiting) return tr("Connect the iPhone. CarPlay opens here by itself.", "请连接 iPhone，CarPlay 将自动打开。")
        return car === 2 && size !== 2 && size !== 3 ? tr("Opens small for now. Unplug and reconnect iPhone for full view.", "当前为原厂尺寸，重插 iPhone 可启用全屏显示。") : ""
    }
    property string carplay: car < 0 ? tr("Not available", "不可用")
                           : live === 1 ? tr("Tap to stop", "点击停止")
                           : live < 0 ? tr("Tap to try again", "点击重试")
                           : car === 0 ? tr("One moment", "请稍候")
                           : car === 2 ? tr("iPhone connected", "iPhone 已连接")
                           : waiting ? tr("Waiting for iPhone", "等待连接 iPhone")
                           : tr("Connect iPhone", "连接 iPhone")
    property bool waiting: false
    onCarChanged: { if (car !== 1) waiting = false; ready.restart() }
    onLargeChanged: ready.restart()
    // In full view the next iPhone that connects opens here by itself: otherwise the car's own CarPlay page takes the place of this app
    Timer {
        id: ready; interval: 1000
        onTriggered: if (plane.full && plane.car === 1 && plane.large && plane.live <= 0 && plane.androidStage !== 6 && plane.page !== "aa") plane.command(2, 1)
    }
    property string androidLine: android === 2 ? tr("Turning off", "正在关闭")
                               : android === -1 ? tr("Ended. Tap to start", "已退出，点击重开")
                               : android !== 1 ? tr("Tap to turn on", "点击开启")
                               : androidBad ? tr("No picture", "无画面，点击查看")
                               : androidStage === 6 ? tr("Phone connected", "手机已连接")
                               : androidStage > 0 && androidStage < 6 ? tr("Connecting", "正在连接")
                               : tr("Connect phone", "连接安卓手机")
    function openAndroid() {
        if (androidStage === 6 && !androidBad) { page = "aa"; return }
        if (android === 0 || android === -1) command(30, 1)
        page = "android"
    }

    property string next: {
        if (car < 0) return tr("Nothing was changed. CarPlay goes on as the car has it.", "未作任何修改，CarPlay 保持原厂行为。")
        if (live < 0) return tr("If it stays like this, unplug the iPhone and connect it again.", "若持续如此，请拔下并重新连接 iPhone。")
        if (size === 1) return tr("Leave CarPlay+ open, unplug the iPhone and connect it again for full size.", "保持 CarPlay+ 打开，重插 iPhone 后将切换为全屏尺寸。")
        if (size === 3) return tr("Leave CarPlay+ open, unplug the iPhone and connect it again for the car's size.", "保持 CarPlay+ 打开，重插 iPhone 后将恢复原厂尺寸。")
        if (size === 2) return tr("Use CarPlay only in CarPlay+ now. The car's own CarPlay view may be black or green until the iPhone is connected again.", "请仅在 CarPlay+ 内使用 CarPlay。原厂 CarPlay 界面可能黑屏或绿屏，重插 iPhone 可恢复。")
        return tr("Full size is remembered each time CarPlay+ starts, until you choose the car's size.", "全屏尺寸将被记住并在每次启动 CarPlay+ 时自动启用。")
    }

    // On the home screen the unit keeps the top of the place for its banner, which is see-through and empty while this app is open. Nothing to press: taps there are the unit's
    Rectangle {
        objectName: "banner"
        visible: !plane.full && plane.safeWidth > 0 && plane.freeY > plane.safeY
        x: plane.safeX; y: plane.safeY; width: plane.safeWidth; height: plane.freeY - plane.safeY
        color: theme.surface
        Rectangle { anchors.fill: parent; color: theme.raised; opacity: theme.day ? 0.16 : 0.12 }
        Image { id: badge; x: 40; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 72; fillMode: Image.PreserveAspectFit; smooth: true; source: "../tile_icon.png" }
        Column {
            x: badge.status === Image.Ready ? 140 : 40; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Text { text: "CarPlay+"; color: theme.text; font.pixelSize: 34; font.weight: Font.DemiBold }
            Text {
                objectName: "bannerLine"
                text: [carPage.reach > 0 ? plane.tr("Range ", "续航 ") + carPage.reach + " " + carPage.far : "",
                       online.weather ? (online.townLabel + " " + online.degrees + " " + online.sky[1]).trim() : ""].filter(function(s) { return s !== "" }).join("  ·  ") || plane.homeDate
                color: theme.text2; font.pixelSize: 22
            }
        }
    }

    Rectangle {
        id: box
        objectName: "box"
        visible: plane.safeWidth > 0
        x: plane.safeX; y: plane.freeY
        width: plane.safeWidth; height: plane.safeY + plane.safeHeight - plane.freeY
        clip: true
        color: theme.surface

        Item {
            anchors.fill: parent
            visible: !plane.showing && !plane.androidShown

            // Subtle ambient tint matching theme
            Rectangle {
                anchors.fill: parent
                color: theme.raised
                opacity: theme.day ? 0.16 : 0.12
            }

            // Collapsed home-screen tile (when not in full view)
            Item {
                anchors.fill: parent
                visible: !plane.full
                Image { x: 336; y: 36; width: 396; fillMode: Image.PreserveAspectFit; smooth: true; visible: ownMini.status !== Image.Ready; source: "car3d/c" + (theme.day ? "d" : "n") + "3.png" }
                Image { id: ownMini; x: 352; y: 0; width: 396; height: 396 * 450 / 640; cache: false; source: plane.picture ? "../../data/car" + theme.end : "" }
                Text { objectName: "clock"; x: 36; y: 26; text: Qt.formatTime(plane.now, "hh:mm"); color: theme.text; font.pixelSize: 64 }
                Text {
                    x: 40; y: 116; width: 320; wrapMode: Text.WordWrap; color: theme.text2; font.pixelSize: 26
                    text: plane.car === 2 ? plane.tr("The iPhone is connected.", "iPhone 已连接")
                        : plane.car < 0 ? plane.tr("CarPlay cannot be used on this unit.", "此车机不支持当前 CarPlay 模式")
                        : plane.androidStage === 6 ? plane.tr("Android Auto is connected.", "Android Auto 已连接")
                        : plane.tr("Connect the iPhone for CarPlay.", "连接 iPhone 以开启 CarPlay")
                }
                Key { objectName: "open"; x: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 24; width: box.width - 48; label: plane.tr("Open full view", "进入全屏视图"); strong: true; onTapped: plane.fullScreenAsked() }
            }

            // Full view pages (748 x 856)
            Item {
                id: pages
                objectName: "pages"
                anchors.fill: parent
                visible: plane.full

                // Sub-page shared header (hidden on home)
                Item {
                    width: parent.width; height: 82
                    visible: plane.page !== "home"
                    Round {
                        objectName: "back"
                        x: 18; y: 12; bare: true; iconSize: 30; name: "Dashboard"; picture: "back"
                        onTapped: plane.page = plane.page === "town" ? plane.townFor : "home"
                    }
                    Text {
                        objectName: "heading"
                        x: 88; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2
                        text: ({
                            "setup": plane.tr("Settings", "系统设置"),
                            "android": "Android Auto",
                            "aa": "Android Auto",
                            "weather": plane.tr("Weather", "天气") + (online.townLabel ? (" · " + online.townLabel) : ""),
                            "fuel": plane.tr("Fuel · " + (online.townLabel || online.provinceName), (online.townLabel || online.province) + "油价"),
                            "town": plane.tr("Your town", "选择城市"),
                            "car": plane.tr("The car", "车辆状态")
                        })[plane.page] || ""
                        color: theme.text; font.pixelSize: 29; font.weight: Font.DemiBold
                    }
                    Text {
                        objectName: "dateSmall"
                        anchors.right: parent.right; anchors.rightMargin: 34; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2
                        text: Qt.formatTime(plane.now, "hh:mm"); color: theme.text2; font.pixelSize: 23
                    }
                }

                // =============================================================
                // HOME PAGE (748 x 856)
                // =============================================================
                Item {
                    id: board
                    anchors.fill: parent
                    visible: plane.page === "home"

                    // 1. Top header: status dot + date on left, settings button on right
                    Item {
                        width: parent.width; height: 76
                        Row {
                            objectName: "status"
                            x: 30; y: 26; spacing: 10
                            Rectangle {
                                width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter
                                color: carPage.wrong ? theme.warn : carPage.known ? theme.good : theme.text2   // grey: nothing is known of the car
                            }
                            Text {
                                objectName: "date"
                                text: (carPage.known && carPage.wrong) ? carPage.summary : plane.homeDate
                                color: theme.text; font.pixelSize: 25; font.weight: Font.DemiBold
                            }
                        }
                        Round {
                            objectName: "setupKey"
                            anchors.right: parent.right; anchors.rightMargin: 24; y: 14
                            bare: false; iconSize: 26; name: "Settings"; picture: "setup"
                            onTapped: plane.openTab(plane.tab)
                        }
                    }

                    // 2. Weather & Fuel Pills Row
                    Item {
                        x: 24; y: 78; width: parent.width - 48; height: 54
                        // Weather pill (left)
                        Item {
                            objectName: "weatherTile"
                            visible: plane.wants(1)
                            x: 0; height: 54; width: weatherRow.width + 32
                            Rectangle {
                                anchors.fill: parent; radius: 16
                                color: weatherPress.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: weatherPress.pressed ? theme.borderStrong : theme.border
                            }
                            Row {
                                id: weatherRow
                                x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 9
                                Image { anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; source: (online.weather ? online.sky[0] : "partly") + theme.end }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter; visible: online.townLabel !== ""
                                    text: online.townLabel; color: theme.main; font.pixelSize: 22; font.weight: Font.DemiBold
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter; visible: online.townLabel !== ""
                                    text: "·"; color: theme.text2; opacity: 0.6; font.pixelSize: 22
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: online.weather ? (online.degrees + "  " + online.sky[1]) : plane.tr("Weather", "天气")
                                    color: theme.text; font.pixelSize: 22; font.weight: Font.DemiBold
                                }
                            }
                            MouseArea { id: weatherPress; anchors.fill: parent; anchors.margins: -6; onClicked: plane.page = "weather" }
                        }

                        // Fuel pill (right)
                        Item {
                            objectName: "fuelTile"
                            visible: plane.wants(2)
                            anchors.right: parent.right; height: 54; width: fuelRow.width + 32
                            Rectangle {
                                anchors.fill: parent; radius: 16
                                color: fuelPress.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: fuelPress.pressed ? theme.borderStrong : theme.border
                            }
                            Row {
                                id: fuelRow
                                x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 9
                                Image { anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; source: "pump" + theme.end }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: online.currentFuelObj.code + "# " + (plane.zh ? (online.money(online.currentFuelObj.price) + "元") : ("¥" + online.money(online.currentFuelObj.price)))
                                    color: theme.text; font.pixelSize: 22; font.weight: Font.DemiBold
                                }
                            }
                            MouseArea { id: fuelPress; anchors.fill: parent; anchors.margins: -6; onClicked: plane.page = "fuel" }
                        }
                    }

                    // 3. Car stage: the simulator's 3D model as pictures (Stage.qml), or one's own picture from the USB stick
                    Stage {
                        id: stage
                        objectName: "carStage"
                        x: 24; y: 146
                        zh: plane.zh
                        ownSource: plane.picture ? "../../data/car" + theme.end : ""

                        // Contextual status note, below the stage's top buttons (if CarPlay needs attention)
                        Rectangle {
                            objectName: "note"
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 52
                            visible: plane.note !== ""
                            width: 652; height: noteText.height + 16; radius: 12
                            color: theme.hudBg; border.width: 1; border.color: theme.borderStrong
                            Text {
                                id: noteText
                                anchors.centerIn: parent; width: 620
                                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                text: plane.note; color: theme.text; font.pixelSize: 16
                            }
                        }
                    }

                    // 4. Primary Tiles Row (CarPlay + Android Auto + Range)
                    Item {
                        x: 24; y: 510; width: 700; height: 134

                        // CarPlay tile (left)
                        Item {
                            objectName: "carplayTile"
                            x: 0; y: 0; width: 226; height: 134
                            enabled: plane.car > 0
                            opacity: enabled ? 1 : 0.55
                            Rectangle {
                                anchors.fill: parent; radius: 18
                                color: carplayPress.pressed ? theme.mainDown : theme.main
                            }
                            Column {
                                x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Text { text: "CarPlay"; color: theme.mainText; font.pixelSize: 30; font.weight: Font.DemiBold }
                                Text { text: plane.carplay; color: theme.mainText; opacity: 0.86; font.pixelSize: 17 }
                            }
                            Image { anchors.right: parent.right; anchors.rightMargin: 14; y: 16; width: 20; height: 20; opacity: 0.7; source: "forward" + (theme.day ? ".png" : "-day.png") }
                            MouseArea {
                                id: carplayPress
                                anchors.fill: parent
                                onClicked: {
                                    if (plane.live === 1) { plane.command(2, 0); return }
                                    if (!plane.large) plane.command(1, 1)
                                    plane.waiting = plane.car === 1
                                    plane.command(2, 1)
                                }
                            }
                        }

                        // Android Auto tile (middle)
                        Item {
                            objectName: "androidTile"
                            x: 237; y: 0; width: 226; height: 134
                            Rectangle {
                                anchors.fill: parent; radius: 18
                                color: androidPress.pressed ? theme.raised : theme.card
                                border.width: plane.androidStage === 6 ? 2 : 1
                                border.color: plane.androidStage === 6 ? theme.main : androidPress.pressed ? theme.borderStrong : theme.border
                            }
                            Column {
                                x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Text { text: "Android Auto"; color: theme.text; font.pixelSize: 27; font.weight: Font.DemiBold }
                                Text { objectName: "androidLine"; width: 190; elide: Text.ElideRight; text: plane.androidLine; color: theme.text2; font.pixelSize: 17 }
                            }
                            Image { anchors.right: parent.right; anchors.rightMargin: 14; y: 16; width: 20; height: 20; opacity: 0.7; source: "forward" + theme.end }
                            MouseArea { id: androidPress; anchors.fill: parent; onClicked: plane.openAndroid() }
                        }

                        // Range / The car tile (right)
                        Item {
                            objectName: "carTile"
                            x: 474; y: 0; width: 226; height: 134
                            Rectangle {
                                anchors.fill: parent; radius: 18
                                color: carPress.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: carPress.pressed ? theme.borderStrong : theme.border
                            }
                            Row {
                                x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 9
                                Text {
                                    id: miles; objectName: "miles"
                                    text: carPage.reach > 0 ? carPage.reach : "--"
                                    color: theme.text; font.pixelSize: carPage.reach > 999 ? 40 : 50; font.weight: Font.Light
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                    Text {
                                        text: carPage.reach > 0 ? carPage.far : "km"
                                        color: theme.main; font.pixelSize: 20; font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: carPage.reach > 0
                                            ? (carPage.far === "mi" ? plane.tr("to empty", "续航里程") : plane.tr("to empty", "续航里程"))
                                            : plane.tr("The car", "车辆状态")
                                        color: theme.text2; font.pixelSize: 17
                                    }
                                }
                            }
                            Image {
                                anchors.right: parent.right; anchors.rightMargin: 14; y: 16
                                width: 20; height: 20; opacity: 0.7; source: "forward" + theme.end
                            }
                            MouseArea { id: carPress; anchors.fill: parent; onClicked: plane.page = "car" }
                        }
                    }

                    // 5. Bottom 3-Card Car Status Overview Grid (replaces shortcut dock)
                    Item {
                        id: homeCarInfo
                        objectName: "homeCarInfo"
                        x: 24; y: 658; width: 700; height: 174
                        visible: plane.wants(5)

                        // Card 1: Doors & Glass (with dynamic QML car diagram)
                        Item {
                            x: 0; y: 0; width: 212; height: 174
                            Rectangle {
                                anchors.fill: parent; radius: 18
                                color: c1Press.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: c1Press.pressed ? theme.borderStrong : theme.border
                            }
                            // Header
                            Text { x: 14; y: 12; text: plane.tr("Doors & Glass", "车身与门窗"); color: theme.text; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Rectangle {
                                anchors.right: parent.right; anchors.rightMargin: 12; y: 10
                                height: 22; width: dBadgeText.width + 16; radius: 11
                                color: theme.surface; border.width: 1
                                border.color: !carPage.known ? theme.border : (carPage.doors.length > 0 || carPage.windows.length > 0) ? theme.warn : theme.good
                                Text {
                                    id: dBadgeText; anchors.centerIn: parent; font.pixelSize: 11; font.weight: Font.DemiBold
                                    text: !carPage.there ? plane.tr("Wait", "待连") : !carPage.known ? plane.tr("Setup", "待设") : (carPage.doors.length > 0 || carPage.windows.length > 0) ? plane.tr("Open", "未关") : plane.tr("OK", "正常")
                                    color: !carPage.known ? theme.text2 : (carPage.doors.length > 0 || carPage.windows.length > 0) ? theme.warn : theme.good
                                }
                            }
                            // Top-down car outline (pure QML Rectangles)
                            Item {
                                x: 16; y: 44; width: 46; height: 112
                                Rectangle { x: 5; y: 4; width: 36; height: 104; radius: 14; color: theme.surface; border.width: 2; border.color: theme.borderStrong }
                                // Windshield & rear glass
                                Rectangle { x: 11; y: 24; width: 24; height: 16; radius: 5; color: theme.raised }
                                Rectangle { x: 12; y: 74; width: 22; height: 12; radius: 4; color: theme.raised }
                                // FL door
                                Rectangle { x: 3; y: 38; width: carPage.doorFL ? 5 : 3; height: 22; radius: 2; color: !carPage.known ? theme.borderStrong : carPage.doorFL ? theme.warn : theme.good }
                                // FR door
                                Rectangle { x: 38; y: 38; width: carPage.doorFR ? 5 : 3; height: 22; radius: 2; color: !carPage.known ? theme.borderStrong : carPage.doorFR ? theme.warn : theme.good }
                                // RL door
                                Rectangle { x: 3; y: 63; width: carPage.doorRL ? 5 : 3; height: 19; radius: 2; color: !carPage.known ? theme.borderStrong : carPage.doorRL ? theme.warn : theme.good }
                                // RR door
                                Rectangle { x: 38; y: 63; width: carPage.doorRR ? 5 : 3; height: 19; radius: 2; color: !carPage.known ? theme.borderStrong : carPage.doorRR ? theme.warn : theme.good }
                                // Boot
                                Rectangle { x: 14; y: 105; width: 18; height: carPage.bootOpen ? 5 : 3; radius: 2; color: !carPage.known ? theme.borderStrong : carPage.bootOpen ? theme.warn : theme.good }
                            }
                            // KV list
                            Column {
                                x: 70; y: 54; width: 128; spacing: 14
                                Item {
                                    width: parent.width; height: 18
                                    Text { text: plane.tr("Doors", "车门"); color: theme.text2; font.pixelSize: 13 }
                                    Text {
                                        anchors.right: parent.right; font.pixelSize: 13; font.weight: Font.DemiBold
                                        text: !carPage.known ? "--" : (carPage.onlyDoorsOpen ? plane.tr("Open", "未关") : plane.tr("All shut", "全关"))
                                        color: !carPage.known ? theme.text2 : (carPage.onlyDoorsOpen ? theme.warn : theme.good)
                                    }
                                }
                                Item {
                                    width: parent.width; height: 18
                                    Text { text: plane.tr("Glass", "窗/天窗"); color: theme.text2; font.pixelSize: 13 }
                                    Text {
                                        anchors.right: parent.right; font.pixelSize: 13; font.weight: Font.DemiBold
                                        text: !carPage.known ? "--" : (carPage.windows.length > 0 ? plane.tr("Open", "未关") : plane.tr("All shut", "全关"))
                                        color: !carPage.known ? theme.text2 : (carPage.windows.length > 0 ? theme.warn : theme.good)
                                    }
                                }
                                Item {
                                    width: parent.width; height: 18
                                    Text { text: plane.tr("Boot", "后备箱"); color: theme.text2; font.pixelSize: 13 }
                                    Text {
                                        anchors.right: parent.right; font.pixelSize: 13; font.weight: Font.DemiBold
                                        text: !carPage.known ? "--" : (carPage.bootOpen ? plane.tr("Open", "未关") : plane.tr("Shut", "已关"))
                                        color: !carPage.known ? theme.text2 : (carPage.bootOpen ? theme.warn : theme.good)
                                    }
                                }
                            }
                            MouseArea { id: c1Press; anchors.fill: parent; onClicked: plane.page = "car" }
                        }

                        // Card 2: Tyre Status (real car.c warning flags; no fake bar numbers)
                        Item {
                            x: 224; y: 0; width: 212; height: 174
                            Rectangle {
                                anchors.fill: parent; radius: 18
                                color: c2Press.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: c2Press.pressed ? theme.borderStrong : theme.border
                            }
                            Text { x: 14; y: 12; text: plane.tr("Tyre Status", "四轮胎压"); color: theme.text; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Rectangle {
                                anchors.right: parent.right; anchors.rightMargin: 12; y: 10
                                height: 22; width: tBadgeText.width + 16; radius: 11
                                color: theme.surface; border.width: 1
                                border.color: !carPage.known ? theme.border : carPage.tyres.length > 0 ? theme.warn : theme.good
                                Text {
                                    id: tBadgeText; anchors.centerIn: parent; font.pixelSize: 11; font.weight: Font.DemiBold
                                    text: !carPage.known ? plane.tr("TPMS", "状态") : carPage.tyres.length > 0 ? plane.tr("Check", "告警") : plane.tr("OK", "正常")
                                    color: !carPage.known ? theme.text2 : carPage.tyres.length > 0 ? theme.warn : theme.good
                                }
                            }
                            Grid {
                                x: 14; y: 44; columns: 2; spacing: 8
                                Repeater {
                                    model: [
                                        { lbl: plane.tr("FL", "左前"), warn: carPage.tyreFLWarn },
                                        { lbl: plane.tr("FR", "右前"), warn: carPage.tyreFRWarn },
                                        { lbl: plane.tr("RL", "左后"), warn: carPage.tyreRLWarn },
                                        { lbl: plane.tr("RR", "右后"), warn: carPage.tyreRRWarn }
                                    ]
                                    Rectangle {
                                        width: 88; height: 54; radius: 10
                                        color: theme.surface; border.width: 1
                                        border.color: (carPage.known && modelData.warn) ? theme.warn : theme.border
                                        Column {
                                            x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                            Text { text: modelData.lbl; color: theme.text2; font.pixelSize: 11 }
                                            Text {
                                                text: !carPage.known ? "--" : (modelData.warn ? plane.tr("Check", "异常") : plane.tr("OK", "正常"))
                                                color: !carPage.known ? theme.text2 : (modelData.warn ? theme.warn : theme.good)
                                                font.pixelSize: 17; font.weight: Font.DemiBold
                                            }
                                        }
                                    }
                                }
                            }
                            MouseArea { id: c2Press; anchors.fill: parent; onClicked: plane.page = "car" }
                        }

                        // Card 3: Live Telemetry (real car.c + Open-Meteo temp)
                        Item {
                            x: 448; y: 0; width: 252; height: 174
                            Rectangle {
                                anchors.fill: parent; radius: 18
                                color: c3Press.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: c3Press.pressed ? theme.borderStrong : theme.border
                            }
                            Text { x: 14; y: 12; text: plane.tr("Live Telemetry", "行车与车况"); color: theme.text; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Rectangle {
                                anchors.right: parent.right; anchors.rightMargin: 12; y: 10
                                height: 22; width: mBadgeText.width + 16; radius: 11
                                color: theme.surface; border.width: 1; border.color: theme.border
                                Text { id: mBadgeText; anchors.centerIn: parent; text: "Sensus"; color: theme.text2; font.pixelSize: 11; font.weight: Font.DemiBold }
                            }
                            Grid {
                                x: 14; y: 44; columns: 2; spacing: 8
                                // Fuel now
                                Rectangle {
                                    width: 108; height: 48; radius: 10; color: theme.surface; border.width: 1; border.color: theme.border
                                    Column {
                                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                        Text { text: plane.tr("Fuel now", "瞬时油耗"); color: theme.text2; font.pixelSize: 11 }
                                        Row {
                                            spacing: 3
                                            Text { text: carPage.fuelNowNum || "--"; color: theme.text; font.pixelSize: 18; font.weight: Font.DemiBold }
                                            Text { y: 5; visible: carPage.fuelNowUnit !== ""; text: carPage.fuelNowUnit === "l/100 km" ? "L" : carPage.fuelNowUnit; color: theme.text2; font.pixelSize: 11 }
                                        }
                                    }
                                }
                                // Avg fuel
                                Rectangle {
                                    width: 108; height: 48; radius: 10; color: theme.surface; border.width: 1; border.color: theme.border
                                    Column {
                                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                        Text { text: plane.tr("Avg fuel", "平均油耗"); color: theme.text2; font.pixelSize: 11 }
                                        Row {
                                            spacing: 3
                                            Text { text: carPage.fuelNum || "--"; color: theme.text; font.pixelSize: 18; font.weight: Font.DemiBold }
                                            Text { y: 5; visible: carPage.fuelUnit !== ""; text: carPage.fuelUnit === "l/100 km" ? "L" : carPage.fuelUnit; color: theme.text2; font.pixelSize: 11 }
                                        }
                                    }
                                }
                                // Avg speed
                                Rectangle {
                                    width: 108; height: 48; radius: 10; color: theme.surface; border.width: 1; border.color: theme.border
                                    Column {
                                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                        Text { text: plane.tr("Avg speed", "平均车速"); color: theme.text2; font.pixelSize: 11 }
                                        Row {
                                            spacing: 3
                                            Text { text: carPage.speedNum || "--"; color: theme.text; font.pixelSize: 18; font.weight: Font.DemiBold }
                                            Text { y: 5; visible: carPage.speedUnit !== ""; text: carPage.speedUnit; color: theme.text2; font.pixelSize: 11 }
                                        }
                                    }
                                }
                                // Temperature of the town, from the weather
                                Rectangle {
                                    width: 108; height: 48; radius: 10; color: theme.surface; border.width: 1; border.color: theme.border
                                    Column {
                                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                        Text { text: plane.tr("Local temp", "当地气温"); color: theme.text2; font.pixelSize: 11 }
                                        Row {
                                            spacing: 2
                                            Text { text: online.hasTemp ? online.tempValue : "--"; color: theme.text; font.pixelSize: 18; font.weight: Font.DemiBold }
                                            Text { y: 5; visible: online.hasTemp; text: "°C"; color: theme.text2; font.pixelSize: 11 }
                                        }
                                    }
                                }
                            }
                            Item {
                                x: 14; y: 150; width: 224; height: 16
                                Text {
                                    text: carPage.there ? (carPage.day ? plane.tr("Signal: Day", "信号：日间") : plane.tr("Signal: Night", "信号：夜间")) : plane.tr("Waiting for car bus", "等待车机总线数据")
                                    color: theme.text2; font.pixelSize: 11
                                }
                                Text {
                                    anchors.right: parent.right
                                    text: carPage.known ? plane.tr("Baseline OK", "基准已设") : plane.tr("Tap for details", "点击详情")
                                    color: carPage.known ? theme.good : theme.text2; font.pixelSize: 11; font.weight: Font.DemiBold
                                }
                            }
                            MouseArea { id: c3Press; anchors.fill: parent; onClicked: plane.page = "car" }
                        }
                    }
                }

                // =============================================================
                // SETTINGS PAGE (4 Tabs: Look / Home / Phones / Car)
                // =============================================================
                Row {
                    objectName: "tabs"
                    x: 24; y: 88; spacing: 10; visible: plane.page === "setup"
                    Repeater {
                        model: plane.tabs
                        Item {
                            objectName: "tab" + index
                            property string label: modelData
                            width: (700 - 30) / 4; height: 58
                            Rectangle {
                                anchors.fill: parent; radius: 16
                                visible: plane.tab !== index
                                color: tabPress.pressed ? theme.raised : theme.card
                                border.width: 1
                                border.color: tabPress.pressed ? theme.borderStrong : theme.border
                            }
                            Rectangle {
                                anchors.fill: parent; radius: 16
                                visible: plane.tab === index
                                color: theme.main
                            }
                            Text {
                                anchors.centerIn: parent; text: modelData
                                color: plane.tab === index ? theme.mainText : theme.text
                                font.pixelSize: 22; font.weight: plane.tab === index ? Font.DemiBold : Font.Normal
                            }
                            MouseArea { id: tabPress; anchors.fill: parent; anchors.margins: -4; onClicked: plane.openTab(index) }
                        }
                    }
                }

                // Tab 0: Look / 外观
                Panel {
                    y: 164; visible: plane.page === "setup" && plane.tab === 0
                    Choice {
                        objectName: "look"
                        name: plane.tr("Appearance", "明暗外观")
                        options: plane.zh ? ["跟随车机", "日间浅色", "夜间深色"] : ["Like the car", "Light", "Dark"]
                        current: plane.look
                        onPicked: plane.command(20, which)
                    }
                    Item {
                        objectName: "accent"
                        width: parent.width; height: 148
                        Text { y: 16; text: plane.tr("Sensus theme", "Sensus 主题配色"); color: theme.text; font.pixelSize: 24 }
                        Row {
                            y: 54; width: parent.width
                            Repeater {
                                model: theme.accents
                                Item {
                                    objectName: "accent" + index
                                    width: parent.width / 5; height: 88
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 58; height: 58; radius: 29
                                        color: "transparent"
                                        border.width: theme.accent === index ? 3 : 1
                                        border.color: theme.accent === index ? theme.main : theme.border
                                    }
                                    Image {
                                        anchors.horizontalCenter: parent.horizontalCenter; y: 6
                                        width: 46; height: 46; smooth: true
                                        source: "swatch" + index + ".png"
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter; y: 66
                                        text: plane.zh ? modelData[1] : modelData[0]
                                        color: theme.accent === index ? theme.main : theme.text2
                                        font.pixelSize: 16; font.weight: theme.accent === index ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: plane.command(22, index) }
                                }
                            }
                        }
                        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: theme.border }
                    }
                    Choice {
                        objectName: "lang"; last: true
                        name: plane.tr("Language", "语言")
                        options: ["English", "中文"]
                        current: plane.zh ? 1 : 0
                        onPicked: plane.choose(4, which === 1 ? "zh" : "en")
                    }
                }

                // Tab 1: Home / 首页
                Panel {
                    id: homeTabPanel
                    y: 164; visible: plane.page === "setup" && plane.tab === 1
                    Toggle {
                        objectName: "wantWeather"
                        name: plane.tr("Weather", "天气磁贴")
                        detail: plane.tr("Above the car", "显示在车辆上方")
                        on: plane.wants(1)
                        onTapped: plane.choose(1, on ? 0 : 1)
                    }
                    Toggle {
                        objectName: "wantFuel"
                        name: plane.tr("Fuel prices", "油价磁贴")
                        detail: plane.tr("Above the car", "显示在车辆上方")
                        on: plane.wants(2)
                        onTapped: plane.choose(2, on ? 0 : 1)
                    }
                    Toggle {
                        objectName: "wantCarInfo"; last: true
                        name: plane.tr("Home car status panel", "首页车况概览")
                        detail: plane.tr("Doors, tyres & live telemetry", "显示门窗、四轮胎压与实时车况")
                        on: plane.wants(5)
                        onTapped: plane.choose(5, on ? 0 : 1)
                    }
                }
                Text {
                    objectName: "homeNote"
                    x: 36; y: homeTabPanel.y + homeTabPanel.height + 16; width: parent.width - 72
                    visible: plane.page === "setup" && plane.tab === 1
                    color: theme.text2; font.pixelSize: 17; wrapMode: Text.WordWrap
                    text: plane.tr("Tap any car status card on the home page to view full vehicle details.", "点击首页底部任意车况卡片可查看完整的车辆状态信息。")
                }

                // Tab 2: Phones / 手机
                Panel {
                    y: 164; visible: plane.page === "setup" && plane.tab === 2
                    Choice {
                        objectName: "resize"
                        name: plane.tr("Picture size", "CarPlay 画面尺寸")
                        options: plane.zh ? ["全屏显示", "原厂尺寸"] : ["Full view", "The car's size"]
                        current: plane.large ? 0 : 1
                        enabled: plane.car > 0 && plane.live !== 1
                        onPicked: if (which !== current) plane.command(1, which ? 0 : 1)
                    }
                    Stop {
                        id: sizeStop
                        objectName: "sizeStop"
                        name: plane.tr("Now", "当前状态"); reached: plane.size === 2
                        detail: plane.car === -2 ? plane.tr("This car has another CarPlay program.", "此车机 CarPlay 版本不匹配。")
                              : plane.car === -1 ? plane.tr("The car's CarPlay program is out of reach.", "无法访问车机 CarPlay 服务。")
                              : plane.size === 2 ? plane.tr("Full view", "全屏显示")
                              : plane.size === 1 ? plane.tr("Full view after the iPhone is unplugged", "重插 iPhone 后启用全屏")
                              : plane.size === 3 ? plane.tr("Full view until the iPhone is unplugged", "重插 iPhone 后恢复原厂")
                              : plane.tr("Small, as the car sets it", "原厂小窗尺寸")
                    }
                    Stop {
                        objectName: "phoneStop"
                        name: "iPhone"; reached: plane.car === 2
                        detail: plane.car === 2 ? plane.tr("Connected with CarPlay", "已连接 CarPlay") : plane.tr("Not connected", "未连接")
                    }
                    Stop {
                        objectName: "liveStop"
                        name: plane.tr("Live CarPlay", "实时 CarPlay")
                        detail: plane.live === 1 ? plane.tr("Asking the iPhone for its picture", "正在请求画面") : plane.live < 0 ? plane.why : plane.car === 2 ? plane.tr("Ready", "已就绪") : plane.tr("Needs the iPhone", "需连接 iPhone")
                    }
                    Stop {
                        objectName: "androidStop"; last: true
                        name: "Android Auto"; reached: plane.androidStage === 6
                        detail: plane.androidStage === 6 ? plane.tr("Connected", "已连接") : plane.android > 0 ? plane.tr("On", "已开启") : plane.tr("Off", "已关闭")
                        action: plane.tr("Open", "打开"); onTapped: plane.page = "android"
                    }
                }
                Text {
                    objectName: "next"
                    x: 36; width: parent.width - 72; visible: plane.page === "setup" && plane.tab === 2
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 36
                    color: theme.text2; font.pixelSize: 18; wrapMode: Text.WordWrap
                    text: plane.next
                }

                // Tab 3: Car / 车辆
                Panel {
                    y: 164; visible: plane.page === "setup" && plane.tab === 3
                    Stop {
                        objectName: "learn"
                        name: plane.tr("Doors, windows and tyres", "车门、车窗与胎压")
                        detail: !carPage.there ? plane.tr("No word from the car yet", "未收到车机总线信号") : carPage.known ? plane.tr("Known. Wrong? Shut all, set again.", "已记录基准；如有误请全关后重设。") : plane.tr("Shut everything first, then set it.", "请先关闭所有门窗后再设定基准。")
                        action: carPage.there ? (carPage.known ? plane.tr("Set again", "重设") : plane.tr("Set", "设定")) : ""
                        onTapped: { plane.command(8, 1); plane.notify(plane.tr("Baseline saved", "已记录全关基准")) }
                    }
                    Stop {
                        objectName: "townStop"
                        name: plane.tr("Your town", "天气城市")
                        detail: online.townLabel || plane.tr("Not chosen. For weather.", "尚未选择，用于天气查询。")
                        action: online.townLabel ? plane.tr("Change", "切换") : plane.tr("Choose", "选择")
                        onTapped: { plane.townFor = "setup"; plane.page = "town" }
                    }
                    Stop {
                        objectName: "pictureStop"; last: true
                        name: plane.tr("Picture of the car", "车辆外观图片"); reached: plane.picture > 0
                        detail: plane.picture ? plane.tr("Custom image from USB", "已使用 U 盘自定义图片") : plane.tr("Default car image (or custom from USB).", "默认车辆图片（可通过 U 盘自定义）")
                    }
                }

                // Sub-pages
                Weather { objectName: "weatherPage"; anchors.fill: parent; visible: plane.page === "weather"; onPlaceAsked: { plane.townFor = "weather"; plane.page = "town" } }
                Fuel { objectName: "fuelPage"; anchors.fill: parent; visible: plane.page === "fuel"; onPlaceAsked: { plane.townFor = "fuel"; plane.page = "town" } }
                Town { objectName: "townPage"; anchors.fill: parent; visible: plane.page === "town"; onDone: plane.page = plane.townFor }
                Car {
                    id: carPage
                    objectName: "carPage"
                    anchors.fill: parent
                    visible: plane.page === "car"
                    says: plane.carSays
                    onLearn: plane.command(8, 1)
                }
                Android {
                    id: androidPage
                    objectName: "androidPage"
                    anchors.fill: parent
                    visible: plane.page === "android" || plane.page === "aa"
                    state_: plane.android; stage: plane.androidStage; bad: plane.androidBad; fps: plane.androidFps; size: plane.androidSize
                    head: plane.androidHead; detail: plane.androidDetail; phone: plane.androidName; asked: plane.page === "aa"
                    onCommand: plane.command(what, value)
                    onShowAsked: plane.page = "aa"
                }
            }

            // Alarm Banner (simulator style: dialog surface + borderStrong + warn dot)
            Rectangle {
                objectName: "alarm"
                property string text: plane.alarm
                x: 24; y: 14; width: parent.width - 48; height: 70; radius: 16
                visible: plane.full && away.running && plane.alarm !== "" && plane.page !== "car"
                color: theme.dialog; border.width: 1; border.color: theme.borderStrong
                Rectangle { x: 22; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: theme.warn }
                Text { x: 50; width: parent.width - 104; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: plane.alarm; color: theme.text; font.pixelSize: 24; font.weight: Font.DemiBold }
                Image { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; opacity: 0.8; source: "forward" + theme.end }
                MouseArea { anchors.fill: parent; onClicked: { away.stop(); plane.page = "car" } }
            }

            // Non-blocking toast
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 24
                visible: plane.toastText !== ""
                height: 48; width: toastLabel.width + 52; radius: 24
                color: "#eb0b121a"; border.width: 1; border.color: theme.borderStrong
                Text { id: toastLabel; anchors.centerIn: parent; text: plane.toastText; color: "#eef3f8"; font.pixelSize: 19; font.weight: Font.DemiBold }
            }
        }

        // CarPlay full-screen touch & unplug hint
        Text {
            objectName: "again"
            x: 40; width: parent.width - 80
            anchors.bottom: parent.bottom; anchors.bottomMargin: 36
            visible: plane.showing && plane.large && plane.pictureHeight > 0 && plane.pictureHeight < 600
            color: theme.text2; font.pixelSize: 24; wrapMode: Text.WordWrap
            text: plane.tr("Unplug the iPhone and connect it again for the full size.", "请拔下并重新连接 iPhone 以启用全屏画面。")
        }
        MouseArea { objectName: "touch"; anchors.fill: parent; enabled: plane.showing; onPressed: plane.command(3, 1) }
        MultiPointTouchArea {
            objectName: "fingers"
            property var ids: []
            anchors.fill: parent; enabled: plane.androidShown; visible: enabled
            function tell(kind, points) {
                for (var i = 0; i < points.length; i++) {
                    var p = points[i], n = ids.indexOf(p.pointId)
                    if (n < 0) { if (kind !== 0) continue; n = ids.indexOf(null); if (n < 0) n = ids.length; ids[n] = p.pointId }
                    if (kind === 1) ids[n] = null
                    if (n < 10) plane.command(60 + kind, n << 26 | at(p.x, width) << 13 | at(p.y, height))
                }
                if (kind === 2) plane.command(63, 0)
            }
            function at(v, most) { return Math.max(0, Math.min(8191, Math.round(v * 8191 / most))) }
            onEnabledChanged: ids = []
            onPressed: tell(0, touchPoints)
            onUpdated: tell(2, touchPoints)
            onReleased: tell(1, touchPoints)
            onCanceled: tell(1, touchPoints)
        }
        Item {
            focus: plane.androidStage === 6
            Keys.onPressed: { var n = ({ 0x01000080: 1, 0x01000085: 1, 0x01000086: 1, 0x01000083: 2, 0x01000082: 3 })[event.key]; if (n && !event.isAutoRepeat) { plane.command(37, n); event.accepted = true } }
        }
    }
}
