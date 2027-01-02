// Lysview - Android Auto's page: how the phone stands, and the settings. Its picture comes over this page (view/screen.c).
import QtQuick 2.0

Item {
    id: aa
    property int state_: 0                        // of its program: 0 off, 1 on, 2 it ends, -1 it has ended by itself
    property int stage: 0                         // 0 no phone, 1 to 5 the phone is asked, 6 it runs, 7 and 8 it is over
    property int bad: 0                           // 1: no decoder, 2: left alone, as the last start ended with it
    property int fps: 30
    property int size: 100
    property string head: ""
    property string detail: ""
    property string phone: ""
    property bool asked: false                    // its picture is waited for
    signal command(int what, int value)           // see main.qml
    signal showAsked()
    property bool on: state_ === 1

    property string line: state_ === 0 ? plane.tr("Off", "已关闭")
                        : state_ === 2 ? plane.tr("Turning off", "正在关闭")
                        : state_ === -1 ? plane.tr("It has ended. Turn it on again.", "已退出，请重新开启。")
                        : bad === 1 ? plane.tr("Connected, but there is no picture", "已连接，但无画面")
                        : bad === 2 ? plane.tr("The picture is off, as the last start failed", "上次启动失败，画面已暂停")
                        : stage === 6 ? (asked ? plane.tr("Asking the phone for its picture", "正在请求手机画面") : plane.tr("Connected", "已连接"))
                        : head === "" ? plane.tr("Starting", "正在启动") : head
    property string note: !on ? plane.tr("For Android phones, by cable. Turn it on, then connect the phone. It is remembered for the next start of the car.", "通过数据线连接安卓手机。开启后插入手机即可自动连接，并会在下次启动时记住状态。")
                        : bad ? plane.tr("The rest of CarPlay+ works all the same. Tap Try the picture again to have it tried once more.", "CarPlay+ 其余功能不受影响，可点击下方按钮重试。")
                        : stage === 6 ? plane.tr("Leave the picture with the car's home button.", "按车机实体 Home 键可退出画面。") : detail

    Panel {
        id: panel
        y: 104
        Stop {
            objectName: "aaStop"
            name: aa.stage === 6 && aa.phone !== "" ? aa.phone : "Android Auto"; detail: aa.line
            reached: aa.stage === 6 && !aa.bad; warn: aa.on && aa.bad > 0 || aa.state_ === -1
            last: !aa.on
            action: aa.state_ === 2 ? "" : aa.on ? plane.tr("Turn off", "关闭") : plane.tr("Turn on", "开启")
            onTapped: aa.command(30, aa.on ? 0 : 1)
        }
        Stop {
            objectName: "aaSize"
            visible: aa.on; height: visible ? 82 : 0
            name: plane.tr("Text and buttons", "文字与图标缩放")
            detail: aa.size + " % · " + plane.tr("From the next connection on.", "下次连接生效。")
            action: plane.tr("Change", "切换")
            onTapped: aa.command(34, aa.size >= 140 ? 80 : Math.floor(aa.size / 10) * 10 + 10)
        }
        Stop {
            objectName: "aaFps"
            visible: aa.on; height: visible ? 82 : 0
            name: plane.tr("Pictures per second", "帧率")
            detail: aa.fps + " fps · " + plane.tr("From the next connection on.", "下次连接生效。"); last: true
            action: plane.tr("Change", "切换")
            onTapped: aa.command(33, aa.fps === 60 ? 30 : 60)
        }
    }
    Text {
        objectName: "aaNote"
        x: 34; y: panel.y + panel.height + 18; width: parent.width - 68
        text: aa.note; textFormat: Text.PlainText; color: theme.text2; font.pixelSize: 18; wrapMode: Text.WordWrap
    }
    Key {
        objectName: "aaKey"
        x: 24; width: parent.width - 48; anchors.bottom: parent.bottom; anchors.bottomMargin: 24
        visible: aa.on && !aa.asked; strong: aa.stage === 6
        label: aa.bad ? plane.tr("Try the picture again", "重试画面") : aa.stage === 6 ? plane.tr("Show Android Auto", "显示 Android Auto") : plane.tr("Try again", "重试")
        onTapped: if (aa.bad) aa.command(36, 1); else if (aa.stage === 6) aa.showAsked(); else aa.command(32, 1)
    }
}
