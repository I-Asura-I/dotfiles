// DevicesCard.qml - всплывающий список устройств с зарядом (модуль «Устройства» в баре).
// Полоска белая, ниже порога - красная. Цвета и шрифт - из Theme.
import QtQuick

Rectangle {
    id: card
    property real k: 1
    readonly property int pad: Math.round(14 * k)
    implicitWidth: Math.round(260 * k)
    implicitHeight: col.implicitHeight + pad * 2
    radius: Theme.radius
    color: Theme.bg
    border.width: 1
    border.color: Theme.accent

    Column {
        id: col
        x: card.pad; y: card.pad
        width: card.width - card.pad * 2
        spacing: Math.round(12 * card.k)

        // заголовок
        Item {
            width: parent.width; height: hdr.implicitHeight
            Text {
                id: hdr
                text: "УСТРОЙСТВА"
                color: Theme.text; font.family: Theme.fontFamily
                font.pixelSize: Math.round(10 * card.k); font.bold: true; font.letterSpacing: 2
            }
            Text {
                anchors.right: parent.right
                text: DeviceBatt.items.length
                color: Theme.textFaint; font.family: Theme.fontFamily
                font.pixelSize: Math.round(10 * card.k)
            }
        }

        Repeater {
            model: DeviceBatt.items
            delegate: Column {
                id: row
                required property var modelData
                readonly property bool low: DeviceBatt.isLow(modelData)
                readonly property color tone: low ? Theme.danger : Theme.text
                width: col.width
                spacing: Math.round(5 * card.k)
                opacity: modelData.asleep ? 0.5 : 1

                Item {
                    width: parent.width; height: Math.max(ico.implicitHeight, nm.implicitHeight)
                    // клик - следующий значок (наушники → гарнитура → колонка → ...)
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DeviceBatt.cycleKind(row.modelData.name, row.modelData.kind)
                    }
                    Text {
                        id: ico
                        anchors.verticalCenter: parent.verticalCenter
                        text: DeviceBatt.glyph(row.modelData.kind)
                        color: row.tone; font.family: Theme.iconFont
                        font.pixelSize: Math.round(14 * card.k)
                    }
                    Text {
                        id: nm
                        anchors.left: ico.right; anchors.leftMargin: Math.round(8 * card.k)
                        anchors.right: pctT.left; anchors.rightMargin: Math.round(8 * card.k)
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: row.modelData.name
                        color: Theme.text; font.family: Theme.fontFamily
                        font.pixelSize: Math.round(11 * card.k)
                    }
                    Text {
                        id: pctT
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.asleep ? "спит"
                            : (row.modelData.charging ? "⚡ " : "") + row.modelData.pct + "%"
                        color: row.low ? Theme.danger : Theme.textDim
                        font.family: Theme.fontFamily; font.pixelSize: Math.round(10 * card.k)
                    }
                }
                // полоска заряда
                Item {
                    width: parent.width; height: Math.max(2, Math.round(3 * card.k))
                    Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.trackBg }
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, row.modelData.pct / 100))
                        height: parent.height; radius: height / 2
                        color: row.tone
                    }
                }
            }
        }

        // подсказка, если ничего не подключено (модуль в баре тогда скрыт, но на всякий)
        Text {
            visible: DeviceBatt.items.length === 0
            text: "Нет устройств с зарядом"
            color: Theme.textFaint; font.family: Theme.fontFamily
            font.pixelSize: Math.round(10 * card.k)
        }
    }
}
