#!/bin/bash
# 在 Linux 电脑上预览界面：bash preview.sh
# 按键：D 白天/夜间，L 中文/英文，W 全屏/主页小窗
# 依赖：sudo apt install qmlscene qml-module-qtquick2 qml-module-qtquick-window2 python3-pil
cd "$(dirname "$0")"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/app" "$T/data" && cp -r qml "$T/app/qml"
python3 -I - "$T/app/qml" <<'PY'
import glob, os, sys
from PIL import Image
for p in glob.glob("art/icons/*.png"):
    im, n = Image.open(p).convert("RGBA"), os.path.basename(p)[:-4]
    im.save(os.path.join(sys.argv[1], n + ".png"))
    day = Image.new("RGBA", im.size, "#14161a"); day.putalpha(im.getchannel("A"))
    day.save(os.path.join(sys.argv[1], n + "-day.png"))
PY
cat > "$T/shell.qml" <<'QML'
import QtQuick 2.0
import QtQuick.Window 2.0
Window {
    id: win; visible: true; title: "CarPlay+"; color: "black"
    property real fit: Math.min(1, (Screen.desktopAvailableHeight - 60) / 1024)
    width: 768 * fit; height: 1024 * fit
    Item {
        width: 768; height: 1024; focus: true
        transformOrigin: Item.TopLeft; scale: Math.min(win.width / 768, win.height / 1024)
        Loader {
            id: page; source: "app/qml/main.qml"
            onLoaded: {
                item.safeX = 10; item.safeY = 56; item.safeWidth = 748; item.safeHeight = 856; item.freeY = 56
                item.car = 1; item.look = 2; item.layoutState = 4
                item.command.connect(function(what, value) {
                    if (what === 20) page.item.look = value
                    else if (what === 22) page.item.accent = value
                    else if (what === 41) page.item.granted = value   // 车机会放行联网（view/online.c），这里代为回应，否则天气和油价取不到数据
                })
            }
        }
        Keys.onPressed: {
            var p = page.item
            if (event.key === Qt.Key_D) p.look = p.look === 1 ? 2 : 1
            else if (event.key === Qt.Key_L) p.choose(4, p.zh ? "en" : "zh")
            else if (event.key === Qt.Key_W) p.layoutState = p.layoutState === 4 ? 3 : 4
        }
    }
}
QML
Q=/usr/lib/qt5/bin/qmlscene; [ -x "$Q" ] || Q=qmlscene
"$Q" "$T/shell.qml"
