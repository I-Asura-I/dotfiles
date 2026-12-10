// MediaCard.qml - мини-плеер для модуля «Медиа» в баре (открывается при наведении).
// Обложка, название, исполнитель, перемотка и три кнопки. Цвета и шрифт - из Theme.
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Rectangle {
    id: card
    property var player: null          // MprisPlayer, который сейчас показывает бар
    property real k: 1                 // масштаб (берётся из настроек бара)

    readonly property int pad: Math.round(16 * k)
    implicitWidth: Math.round(400 * k)
    implicitHeight: col.implicitHeight + pad * 2
    radius: Theme.radius
    color: Theme.bg
    border.width: 1
    border.color: Theme.accent

    // ---- время ----
    // Mpris не присылает позицию сам: пока трек играет, раз в полсекунды просим обновить
    Timer {
        interval: 500; repeat: true
        running: card.visible && card.player !== null && card.player.isPlaying
        onTriggered: card.player.positionChanged()
    }
    readonly property real len: player && player.lengthSupported ? player.length : 0
    readonly property real pos: dragging ? dragPos : (player && player.positionSupported ? player.position : 0)
    property bool dragging: false
    property real dragPos: 0
    function fmt(s) {
        s = Math.max(0, Math.floor(s))
        const m = Math.floor(s / 60), r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    Column {
        id: col
        x: card.pad; y: card.pad
        width: card.width - card.pad * 2
        spacing: Math.round(10 * card.k)

        // ---- обложка + текст ----
        Row {
            width: parent.width
            spacing: Math.round(14 * card.k)

            Rectangle {
                id: coverBox
                width: Math.round(84 * card.k); height: width
                radius: Math.round(8 * card.k)
                color: Theme.bgCard
                border.width: 1; border.color: Theme.borderAccent
                clip: true
                Image {
                    anchors.fill: parent; anchors.margins: 1
                    source: card.player ? (card.player.trackArtUrl ?? "") : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true; smooth: true
                    visible: status === Image.Ready
                }
                Text {   // нет обложки - значок ноты
                    anchors.centerIn: parent
                    visible: !card.player || (card.player.trackArtUrl ?? "") === ""
                    text: "󰝚"; color: Theme.textFaint
                    font.family: Theme.iconFont; font.pixelSize: Math.round(28 * card.k)
                }
            }

            Column {
                anchors.verticalCenter: coverBox.verticalCenter
                width: parent.width - coverBox.width - parent.spacing
                spacing: Math.round(5 * card.k)
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: (card.player ? (card.player.identity ?? "") : "").toUpperCase()
                    color: Theme.textFaint; font.family: Theme.fontFamily
                    font.pixelSize: Math.round(9 * card.k); font.letterSpacing: 2
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: card.player ? (card.player.trackTitle ?? "") : ""
                    color: Theme.text; font.family: Theme.fontFamily
                    font.pixelSize: Math.round(15 * card.k); font.bold: true
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: card.player ? (card.player.trackArtist ?? "") : ""
                    color: Theme.textDim; font.family: Theme.fontFamily
                    font.pixelSize: Math.round(11 * card.k)
                }
            }
        }

        // ---- перемотка: тянуть кружок или кликнуть по полосе ----
        Column {
            width: parent.width
            spacing: Math.round(4 * card.k)
            visible: card.len > 0

            Item {
                id: seek
                width: parent.width; height: Math.round(14 * card.k)
                readonly property real frac: card.len > 0 ? Math.min(1, card.pos / card.len) : 0
                Rectangle { y: (parent.height - height) / 2; width: parent.width; height: 2; radius: 1; color: Theme.borderAccent }
                Rectangle { y: (parent.height - height) / 2; width: parent.width * seek.frac; height: 2; radius: 1; color: Theme.text }
                Rectangle {
                    width: Math.round(12 * card.k); height: width; radius: width / 2
                    x: parent.width * seek.frac - width / 2; y: (parent.height - height) / 2
                    color: Theme.text
                    visible: seekArea.containsMouse || card.dragging
                }
                MouseArea {
                    id: seekArea
                    anchors.fill: parent; anchors.topMargin: -4; anchors.bottomMargin: -4
                    hoverEnabled: true
                    enabled: card.player !== null && card.player.canSeek
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    function at(mx) { return Math.max(0, Math.min(1, mx / seek.width)) * card.len }
                    onPressed: mouse => { card.dragging = true; card.dragPos = at(mouse.x) }
                    onPositionChanged: mouse => { if (card.dragging) card.dragPos = at(mouse.x) }
                    onReleased: {
                        if (card.player && card.player.canSeek) card.player.position = card.dragPos
                        card.dragging = false
                    }
                }
            }
            Item {
                width: parent.width; height: tNow.implicitHeight
                Text { id: tNow; text: card.fmt(card.pos); color: Theme.textFaint; font.family: Theme.fontFamily; font.pixelSize: Math.round(10 * card.k) }
                Text { anchors.right: parent.right; text: card.fmt(card.len); color: Theme.textFaint; font.family: Theme.fontFamily; font.pixelSize: Math.round(10 * card.k) }
            }
        }

        // ---- кнопки ----
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.round(8 * card.k)
            Repeater {
                model: [
                    { act: "prev", g: "󰒮", main: false },
                    { act: "toggle", g: "", main: true },
                    { act: "next", g: "󰒭", main: false }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool main: modelData.main
                    width: Math.round((main ? 44 : 34) * card.k); height: Math.round(34 * card.k)
                    radius: Math.round(9 * card.k)
                    color: main ? Theme.text : (btnArea.containsMouse ? Theme.bgCard : "transparent")
                    border.width: 1; border.color: main ? Theme.text : Theme.borderAccent
                    Text {
                        anchors.centerIn: parent
                        text: parent.main ? (card.player && card.player.isPlaying ? "󰏤" : "󰐊") : parent.modelData.g
                        color: parent.main ? Theme.bg : Theme.text
                        font.family: Theme.iconFont; font.pixelSize: Math.round(14 * card.k)
                    }
                    MouseArea {
                        id: btnArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const p = card.player
                            if (!p) return
                            if (parent.modelData.act === "toggle") { if (p.canTogglePlaying) p.togglePlaying() }
                            else if (parent.modelData.act === "next") { if (p.canGoNext) p.next() }
                            else if (p.canGoPrevious) p.previous()
                        }
                    }
                }
            }
        }
    }
}
