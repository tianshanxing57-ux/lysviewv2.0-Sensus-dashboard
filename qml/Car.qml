// Lysview - what the car says about itself (view/car.c): doors, windows, tyres, fuel and trip.
import QtQuick 2.0

Item {
    id: car
    property string says: ""                      // any word, whether "all shut" was tapped, 14 numbers now, 14 when all was shut, 3 units, 4 values, night
    property var n: says === "" ? [] : says.split(" ").map(Number)
    property bool there: n.length === 38 && n[0] === 1
    property bool known: there && n[1] === 1
    property var units: [["l/100 km", "km/l", "mpg", "mpg (US)"], ["km/h", "mph"], ["km", "mi"]]

    // names of the parts from..to whose number is not the one it was when all was shut
    function other(from, names) {
        var o = [], heard = false, k
        for (k = 2; k < 12; k++) if (n[k] !== 0) heard = true      // all 0: nothing is known of them yet
        if (!heard) return o
        for (var i = 0; i < names.length; i++) if (n[2 + from + i] !== n[16 + from + i]) o.push(names[i])
        return o
    }
    property var doorNames: plane.zh ? ["主驾", "副驾", "左后", "右后", "后备箱"] : ["driver", "front passenger", "behind driver", "behind passenger", "boot"]
    property var windowNames: plane.zh ? ["主驾窗", "副驾窗", "左后窗", "右后窗", "天窗"] : ["driver", "front passenger", "behind driver", "behind passenger", "roof"]
    property var tyreNames: plane.zh ? ["左前", "右前", "左后", "右后"] : ["front left", "front right", "rear left", "rear right"]

    // raw boolean arrays for home card door diagram and tyre status grid
    function diffPart(from, idx) {
        if (!known) return false
        var heard = false
        for (var k = 2; k < 12; k++) if (n[k] !== 0) heard = true
        return heard && n[2 + from + idx] !== n[16 + from + idx]
    }
    property bool doorFL: diffPart(0, 0)
    property bool doorFR: diffPart(0, 1)
    property bool doorRL: diffPart(0, 2)
    property bool doorRR: diffPart(0, 3)
    property bool bootOpen: diffPart(0, 4)
    property bool tyreFLWarn: diffPart(10, 0)
    property bool tyreFRWarn: diffPart(10, 1)
    property bool tyreRLWarn: diffPart(10, 2)
    property bool tyreRRWarn: diffPart(10, 3)

    property var doors: known ? other(0, doorNames) : []
    property var windows: known ? other(5, windowNames) : []
    property var tyres: known ? other(10, tyreNames) : []
    property bool onlyDoorsOpen: diffPart(0, 0) || diffPart(0, 1) || diffPart(0, 2) || diffPart(0, 3)

    function tell(from, count, list, fine, bad) {
        if (!there) return plane.tr("No word from the car yet", "未获取")
        if (!known) return plane.tr("Raw: ", "原始值：") + n.slice(2 + from, 2 + from + count).join(" ")
        return list.length === 0 ? fine : (list.length > 2 ? bad + list.length + "/" + count : bad + list.join(plane.zh ? "、" : ", "))
    }

    property string summary: !there ? "" : !known ? ""
        : doors.length ? tell(0, 5, doors, "", plane.tr("Open: ", "未关："))
        : windows.length ? plane.tr("A window is open", "车窗未关")
        : tyres.length ? plane.tr("Check the tyres", "请检查胎压")
        : low ? plane.tr("Low fuel", "油量偏低")
        : plane.tr("All shut", "车辆状态正常")

    function amount(value, unit, scale) { return n[33 + value] > 0 && n[33 + value] < 10000 && units[unit][n[30 + unit]] ? (n[33 + value] / scale).toFixed(scale > 1 ? 1 : 0) + " " + units[unit][n[30 + unit]] : "" }
    function amountNum(value, unit, scale) { return n[33 + value] > 0 && n[33 + value] < 10000 && units[unit][n[30 + unit]] ? (n[33 + value] / scale).toFixed(scale > 1 ? 1 : 0) : "" }
    function amountUnit(value, unit) { return n[33 + value] > 0 && n[33 + value] < 10000 && units[unit][n[30 + unit]] ? units[unit][n[30 + unit]] : "" }

    // shortcut: whether the car sends tenths is not known, and seen from the average: nobody drives 30 L/100 km or 100 MPG.
    property int tenths: there && n[33] > (n[30] > 1 ? 100 : 30) ? 10 : 1
    property bool day: there && n[37] === 0
    property bool low: reach > 0 && reach < (far === "mi" ? 50 : 80)

    // what is worth a message; a window is not
    property string alarm: doors.length === 1 ? (plane.zh ? (doors[0] + "未关") : (({ "driver": "Driver's door is open", "front passenger": "Passenger's door is open", "behind driver": "Door behind you is open", "behind passenger": "Rear passenger's door is open", "boot": "Boot is open" })[doors[0]] || (doors[0] + " is open")))
                         : doors.length ? (plane.zh ? (doors.length + " 处车门/后备箱未关") : (doors.length + " doors are open"))
                         : tyres.length ? (plane.zh ? ("请检查" + tyres[0] + "胎压") : ("Check the " + tyres[0] + " tyre"))
                         : low ? plane.tr("Low fuel", "油量偏低") : ""
    property bool wrong: low || doors.length + windows.length + tyres.length > 0
    property int reach: amount(3, 2, 1) ? n[36] : 0
    property string far: reach ? units[2][n[32]] : ""
    property string fuelNow: there ? amount(2, 0, tenths) : ""
    property string fuelNowNum: there ? amountNum(2, 0, tenths) : ""
    property string fuelNowUnit: there ? amountUnit(2, 0) : ""
    property string fuel: there ? amount(0, 0, tenths) : ""
    property string fuelNum: there ? amountNum(0, 0, tenths) : ""
    property string fuelUnit: there ? amountUnit(0, 0) : ""
    // The average speed comes now as 28, now as 278, the same in tenths. An average does not jump tenfold, and none is above 130 km/h.
    property int avgPace: 0
    function paced(v, before, miles) {
        if (!(v > 0 && v < 10000)) return 0
        var tenth = Math.round(v / 10)
        if (v > (miles ? 80 : 130) || (before > 0 && v >= 20 && Math.abs(v / 10 - before) <= 1 && Math.abs(v - before) > 3)) return tenth
        return v
    }
    onNChanged: { var p = n.length === 38 && n[0] === 1 ? paced(n[34], avgPace, n[31] === 1) : 0; if (p !== avgPace) avgPace = p }
    property string speedUnit: there && avgPace > 0 && units[1][n[31]] ? units[1][n[31]] : ""
    property string speedNum: speedUnit !== "" ? String(avgPace) : ""
    property string speed: speedUnit !== "" ? avgPace + " " + speedUnit : ""
    property string rawTrip: there ? plane.tr("As the car sends it: ", "车机原始值：") + n.slice(33, 37).join(" / ") + plane.tr(" · units ", " · 单位 ") + n.slice(30, 33).join(" ") : ""
    property string outsideTemp: online.hasTemp ? (online.tempValue + "°C" + (online.townLabel ? " (" + online.townLabel + ")" : "")) : ""

    signal learn()

    // Hero row matching simulator
    Item {
        x: 32; y: 96; width: parent.width - 64; height: 118
        Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Text {
                objectName: "left"
                text: car.reach > 0 ? car.reach : "--"
                color: theme.text; font.pixelSize: 86; font.weight: Font.Light
            }
            Text {
                objectName: "leftUnit"
                color: theme.text2; font.pixelSize: 22
                text: car.reach > 0
                    ? (car.far === "mi" ? plane.tr("miles to empty", "英里续航") : plane.tr("km to empty", "公里续航"))
                    : plane.tr("Range unavailable", "未获取续航")
            }
        }
        Key {
            objectName: "allShut"
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 230; height: 64; fontSize: 21
            enabled: car.there
            label: plane.tr("Set as all shut", "设为全关基准")
            strong: true
            onTapped: { car.learn(); plane.notify(plane.tr("Baseline saved", "已记录全关基准")) }
        }
    }

    // Real vehicle facts panel (car.c + Open-Meteo outside temperature)
    Panel {
        id: factsPanel
        y: 236
        Stop {
            objectName: "doorStop"; aside: true
            name: plane.tr("Doors and boot", "车门与后备箱")
            reached: car.known; warn: car.doors.length > 0
            detail: car.tell(0, 5, car.doors, plane.tr("All shut", "全部关闭"), plane.tr("Open: ", "未关："))
        }
        Stop {
            objectName: "windowStop"; aside: true
            name: plane.tr("Windows and roof", "车窗与天窗")
            reached: car.known; warn: car.windows.length > 0
            detail: car.tell(5, 5, car.windows, plane.tr("All shut", "全部关闭"), plane.tr("Open: ", "未关："))
        }
        Stop {
            objectName: "tyreStop"; aside: true
            name: plane.tr("Tyre warning status", "四轮胎压告警")
            reached: car.known; warn: car.tyres.length > 0
            detail: car.tell(10, 4, car.tyres, plane.tr("No warning", "全部正常"), plane.tr("Check: ", "请检查："))
        }
        Stop {
            objectName: "fuelStop"; aside: true
            name: plane.tr("Fuel use now", "瞬时油耗")
            detail: car.fuelNow || plane.tr("Not told", "未获取")
        }
        Stop {
            objectName: "tripStop"; aside: true
            name: plane.tr("Average fuel / speed", "平均油耗 / 车速")
            detail: (car.fuel && car.speed) ? (car.fuel + " / " + car.speed) : (car.fuel || car.speed || plane.tr("Not told", "未获取"))
        }
        Stop {
            objectName: "outsideStop"; aside: true
            name: plane.tr("Local temperature (weather)", "当地气温（天气数据）")
            detail: car.outsideTemp || plane.tr("Not told", "未获取")
        }
        Stop {
            objectName: "lightStop"; aside: true
            name: plane.tr("Car light signal", "车辆明暗信号")
            detail: !car.there ? plane.tr("Not told", "未获取") : (car.day ? plane.tr("Day", "日间") : plane.tr("Night", "夜间"))
        }
        Stop {
            objectName: "baseStop"; aside: true; last: true
            name: plane.tr("Closed baseline", "全关基准状态")
            reached: car.known
            detail: !car.there ? plane.tr("Waiting for car", "等待车机信号") : car.known ? plane.tr("Saved", "已记录") : plane.tr("Not set yet", "未设定")
        }
    }

    Text {
        x: 34; y: factsPanel.y + factsPanel.height + 18; width: parent.width - 68
        wrapMode: Text.WordWrap; color: theme.text2; font.pixelSize: 17
        text: plane.tr(
            "Only signals exposed by Volvo QVICIFCarSignal are shown. Numeric tyre bar, 12V battery, coolant/oil level, and odometer are not provided by the head unit.",
            "仅显示车机 QVICIFCarSignal 实时提供的数据；数值胎压、12V 电瓶、水温/机油液位及总里程等字段车机接口暂未开放。"
        ) + (car.rawTrip !== "" ? "\n" + car.rawTrip : "")
    }
}
