// Lysview - a list on one card; its lines are Stops, Choices, or Toggles.
import QtQuick 2.0

Rectangle {
    default property alias lines: column.children
    x: 24; width: parent.width - 48; height: column.height + 12; radius: 18
    color: theme.dialog
    border.width: 1; border.color: theme.border
    Column { id: column; x: 26; y: 6; width: parent.width - 52 }
}
