// Lysview - the colours of the whole app, by the role they play, for night and day. Change them here only. main.qml has it as `theme`,
// which every other file sees. Palettes match the 5 Volvo Sensus themes in the 2.2.0 simulator.
import QtQuick 2.0

QtObject {
    property bool day: false
    property string end: day ? "-day.png" : ".png"        // of a picture's name
    property int accent: 0                                 // 0 Midnight, 1 Silver, 2 Charcoal, 3 Amber, 4 Daylight

    // [enName, zhName, daySwatch, nightSwatch]
    property var accents: [
        ["Midnight", "午夜蓝", "#1d5b96", "#9bc4e8"],
        ["Silver",   "冰银灰", "#4a5f75", "#c0d0e0"],
        ["Charcoal", "炭黑",   "#2a4e64", "#8ab8d0"],
        ["Amber",    "暖铜",   "#8a5324", "#dfb07a"],
        ["Daylight", "白昼",   "#1d5b96", "#8fc7d8"]
    ]

    property var nightPalettes: [
        ({ surface: "#0b121a", card: "#141f2d", dialog: "#1c2b3d", raised: "#26394f", line: "#2e4258", border: "#29c0d0e0", borderStrong: "#529bc4e8", text: "#eef3f8", text2: "#9aaaba", main: "#9bc4e8", mainDown: "#7aa8d2", mainText: "#0b121a", good: "#62c494", warn: "#dfb07a", danger: "#e06c75" }),
        ({ surface: "#0b121a", card: "#141f2d", dialog: "#1c2b3d", raised: "#26394f", line: "#2f4154", border: "#29c0d0e0", borderStrong: "#59c0d0e0", text: "#eef3f8", text2: "#9aaaba", main: "#c0d0e0", mainDown: "#9eb2c6", mainText: "#0b121a", good: "#62c494", warn: "#dfb07a", danger: "#e06c75" }),
        ({ surface: "#0e1013", card: "#171b20", dialog: "#20252c", raised: "#2b323b", line: "#333c46", border: "#24c8d0d8", borderStrong: "#4f8ab8d0", text: "#eceff2", text2: "#939ca6", main: "#8ab8d0", mainDown: "#6e9db6", mainText: "#0e1013", good: "#62c494", warn: "#dfb07a", danger: "#e06c75" }),
        ({ surface: "#14110e", card: "#1f1a15", dialog: "#2a231c", raised: "#382f25", line: "#43382c", border: "#24e2d0bc", borderStrong: "#52dfb07a", text: "#f3ede6", text2: "#a99d90", main: "#dfb07a", mainDown: "#c1915b", mainText: "#14110e", good: "#70be8e", warn: "#eab464", danger: "#e0726b" }),
        ({ surface: "#0c1419", card: "#142028", dialog: "#1c2c37", raised: "#263a48", line: "#304859", border: "#29c2dce8", borderStrong: "#548fc7d8", text: "#edf4f8", text2: "#95acb9", main: "#8fc7d8", mainDown: "#70abbd", mainText: "#0c1419", good: "#62c494", warn: "#e2b270", danger: "#e06c75" })
    ]

    property var dayPalettes: [
        ({ surface: "#e8eef4", card: "#f7f9fc", dialog: "#ffffff", raised: "#dce5ef", line: "#c7d4e2", border: "#21132030", borderStrong: "#541d5b96", text: "#132030", text2: "#526478", main: "#1d5b96", mainDown: "#164675", mainText: "#ffffff", good: "#1f7a53", warn: "#b56914", danger: "#b83238" }),
        ({ surface: "#e9edf2", card: "#f7f9fb", dialog: "#ffffff", raised: "#dde3ea", line: "#cad2dc", border: "#211e2b38", borderStrong: "#523c5064", text: "#18232f", text2: "#556474", main: "#3c5064", mainDown: "#2c3c4c", mainText: "#ffffff", good: "#1f7a53", warn: "#b56914", danger: "#b83238" }),
        ({ surface: "#eaecef", card: "#f6f7f9", dialog: "#ffffff", raised: "#dfe4e9", line: "#cbd1d8", border: "#211b222a", borderStrong: "#522a4e64", text: "#171d23", text2: "#56616c", main: "#2a4e64", mainDown: "#1e3a4b", mainText: "#ffffff", good: "#1f7a53", warn: "#b56914", danger: "#b83238" }),
        ({ surface: "#efeae4", card: "#faf7f3", dialog: "#ffffff", raised: "#e5ddd3", line: "#d4c9bc", border: "#244a3a2a", borderStrong: "#548a5324", text: "#221b15", text2: "#66584b", main: "#8a5324", mainDown: "#6c3f19", mainText: "#ffffff", good: "#1f7a53", warn: "#b56914", danger: "#b83238" }),
        ({ surface: "#e8eef4", card: "#f7f9fc", dialog: "#ffffff", raised: "#dce5ef", line: "#c7d4e2", border: "#21132030", borderStrong: "#541d5b96", text: "#132030", text2: "#526478", main: "#1d5b96", mainDown: "#164675", mainText: "#ffffff", good: "#1f7a53", warn: "#b56914", danger: "#b83238" })
    ]

    property var palette: (day ? dayPalettes : nightPalettes)[accent >= 0 && accent < 5 ? accent : 0]

    property color surface: palette.surface
    property color card: palette.card
    property color dialog: palette.dialog
    property color raised: palette.raised
    property color line: palette.line
    property color border: palette.border
    property color borderStrong: palette.borderStrong
    property color text: palette.text
    property color text2: palette.text2
    property color main: palette.main
    property color mainDown: palette.mainDown
    property color mainText: palette.mainText
    property color mainText2: day ? "#e4ebf2" : "#223040"
    property color good: palette.good
    property color warn: palette.warn
    property color danger: palette.danger
    property color hudBg: day ? "#b8ffffff" : "#850b121a"
}
