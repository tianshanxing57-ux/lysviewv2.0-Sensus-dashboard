// Lysview - one picture of the car, put where it belongs on the 700 x 350 stage (car3d/frames.js)
import QtQuick 2.0
import "car3d/frames.js" as Frames

Image {
    property string name: ""
    property var at: name !== "" ? Frames.at[name] : [0, 0]
    x: at[0]; y: at[1]
    source: name !== "" ? "car3d/" + name + ".png" : ""
}
