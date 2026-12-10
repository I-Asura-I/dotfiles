// ServersCard.qml - всплывающее окно модуля «Серверы».
// Список (узкий, квадратные «скобки» по бокам) -> клик -> подробно в этом же окне.
// Красные скобки - сервер потерян, серые - выключен.
import QtQuick

Rectangle {
    id: card
    property real k: 1
    property string sel: ""            // имя выбранного сервера ("" - список)
    readonly property var cur: GiatHub.servers.find(s => s.name === sel) ?? null
    onCurChanged: if (sel !== "" && cur === null) sel = ""

    readonly property int pad: Math.round(14 * k)
    implicitWidth: Math.round((sel === "" ? 250 : 320) * k)
    implicitHeight: (sel === "" ? listCol.implicitHeight : detail.implicitHeight) + pad * 2
    radius: Theme.radius
    color: Theme.bg
    border.width: 1
    border.color: Theme.accent

    function isOn(s) { return s.state === "on" }
    function toneOf(s) {
        return s.state === "lost" ? Theme.danger
             : s.state === "on" ? Theme.text
             : s.state === "starting" || s.state === "rebooting" ? Theme.textDim
             : Theme.textFaint
    }
    function pct(v) { return Math.round(Number(v ?? 0)) }

    // «[ ]» - вертикальная черта с короткими усиками сверху и снизу, с обеих сторон
    component Brackets: Item {
        property color c: Theme.borderAccent
        readonly property int t: Math.max(4, Math.round(5 * card.k))
        anchors.fill: parent
        Rectangle { x: 0; y: 0; width: 1; height: parent.height; color: parent.c }
        Rectangle { x: 0; y: 0; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: 0; y: parent.height - 1; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: parent.width - 1; y: 0; width: 1; height: parent.height; color: parent.c }
        Rectangle { x: parent.width - parent.t; y: 0; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: parent.width - parent.t; y: parent.height - 1; width: parent.t; height: 1; color: parent.c }
    }
    // уголки по четырём углам (как у графиков на странице «Система»)
    component Corners: Item {
        property color c: Theme.borderAccent
        readonly property int t: Math.max(5, Math.round(7 * card.k))
        anchors.fill: parent
        Rectangle { x: 0; y: 0; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: 0; y: 0; width: 1; height: parent.t; color: parent.c }
        Rectangle { x: parent.width - parent.t; y: 0; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: parent.width - 1; y: 0; width: 1; height: parent.t; color: parent.c }
        Rectangle { x: 0; y: parent.height - 1; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: 0; y: parent.height - parent.t; width: 1; height: parent.t; color: parent.c }
        Rectangle { x: parent.width - parent.t; y: parent.height - 1; width: parent.t; height: 1; color: parent.c }
        Rectangle { x: parent.width - 1; y: parent.height - parent.t; width: 1; height: parent.t; color: parent.c }
    }
    component Label: Text {
        color: Theme.textFaint; font.family: Theme.fontFamily
        font.pixelSize: Math.round(9 * card.k); font.letterSpacing: 2
    }

    // ================= СПИСОК =================
    Column {
        id: listCol
        visible: card.sel === ""
        x: card.pad; y: card.pad
        width: card.width - card.pad * 2
        spacing: Math.round(7 * card.k)

        Item {
            width: parent.width; height: hdr.implicitHeight + Math.round(3 * card.k)
            Text {
                id: hdr
                text: "СЕРВЕРЫ"
                color: Theme.text; font.family: Theme.fontFamily
                font.pixelSize: Math.round(10 * card.k); font.bold: true; font.letterSpacing: 2
            }
            Text {
                anchors.right: parent.right
                text: GiatHub.ok ? GiatHub.online + " / " + GiatHub.servers.length : "нет связи с Hub"
                color: GiatHub.ok ? Theme.textFaint : Theme.danger
                font.family: Theme.fontFamily; font.pixelSize: Math.round(10 * card.k)
            }
        }

        Repeater {
            model: GiatHub.servers
            delegate: Item {
                id: srow
                required property var modelData
                readonly property bool up: card.isOn(modelData)
                readonly property bool lost: modelData.state === "lost"
                width: listCol.width
                height: Math.round(34 * card.k) + (alertT.visible ? alertT.implicitHeight + 2 : 0)
                opacity: up || lost ? 1 : 0.55

                Rectangle {   // подсветка при наведении
                    anchors.fill: parent; anchors.margins: 1
                    color: rowArea.containsMouse ? Theme.bgCard : "transparent"
                }
                Brackets { c: srow.lost ? Theme.danger : rowArea.containsMouse ? Theme.text : Theme.borderAccent }

                Rectangle {   // точка статуса
                    id: dot
                    x: Math.round(10 * card.k); y: Math.round(17 * card.k) - height / 2
                    width: Math.round(6 * card.k); height: width; radius: width / 2
                    color: card.toneOf(srow.modelData)
                }
                Text {
                    anchors.left: dot.right; anchors.leftMargin: Math.round(8 * card.k)
                    anchors.right: rings.left; anchors.rightMargin: 6
                    anchors.verticalCenter: dot.verticalCenter
                    elide: Text.ElideRight
                    text: srow.modelData.label || srow.modelData.name
                    color: srow.up ? Theme.text : Theme.textDim
                    font.family: Theme.fontFamily; font.pixelSize: Math.round(11 * card.k); font.bold: srow.up
                }
                Text {   // короткая тревога от Хаба, если она есть
                    id: alertT
                    visible: typeof srow.modelData.alert === "string" && srow.modelData.alert !== ""
                    x: dot.x + dot.width + Math.round(8 * card.k)
                    y: Math.round(28 * card.k)
                    width: parent.width - x - 8; elide: Text.ElideRight
                    text: srow.modelData.alert ?? ""
                    color: Theme.danger; font.family: Theme.fontFamily; font.pixelSize: Math.round(9 * card.k)
                }
                Row {
                    id: rings
                    anchors.right: parent.right; anchors.rightMargin: Math.round(10 * card.k)
                    anchors.verticalCenter: dot.verticalCenter
                    spacing: Math.round(6 * card.k)
                    visible: srow.up
                    RingGauge {
                        diameter: Math.round(20 * card.k)
                        level: card.pct(srow.modelData.cpu) / 100
                        warning: card.pct(srow.modelData.cpu) >= 90
                        glyph: "\uEF8E"; glyphFont: Theme.tablerFont   // тот же значок CPU, что в баре
                    }
                    RingGauge {
                        diameter: Math.round(20 * card.k)
                        level: card.pct(srow.modelData.memory) / 100
                        warning: card.pct(srow.modelData.memory) >= 90
                        glyph: "\uD800\uDEB7"; glyphFont: Theme.tablerFont   // тот же значок RAM, что в баре
                    }
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: card.sel = srow.modelData.name
                }
            }
        }
    }

    // ================= ПОДРОБНО =================
    Column {
        id: detail
        visible: card.sel !== "" && card.cur !== null
        x: card.pad; y: card.pad
        width: card.width - card.pad * 2
        spacing: Math.round(12 * card.k)

        // назад + имя
        Item {
            width: parent.width; height: Math.round(22 * card.k)
            Text {
                id: back
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(0xF004D)
                color: backArea.containsMouse ? Theme.text : Theme.textDim
                font.family: Theme.iconFont; font.pixelSize: Math.round(14 * card.k)
                MouseArea {
                    id: backArea
                    anchors.fill: parent; anchors.margins: -6
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: card.sel = ""
                }
            }
            Rectangle {
                id: ddot
                anchors.left: back.right; anchors.leftMargin: Math.round(10 * card.k)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(7 * card.k); height: width; radius: width / 2
                color: card.cur ? card.toneOf(card.cur) : Theme.textFaint
            }
            Text {
                anchors.left: ddot.right; anchors.leftMargin: Math.round(8 * card.k)
                anchors.verticalCenter: parent.verticalCenter
                text: card.cur ? (card.cur.label || card.cur.name) : ""
                color: Theme.text; font.family: Theme.fontFamily
                font.pixelSize: Math.round(14 * card.k); font.bold: true
            }
        }

        // CPU и RAM: большая цифра + график / полоска, в уголках
        Row {
            width: parent.width
            spacing: Math.round(10 * card.k)
            Repeater {
                model: [
                    { key: "cpu", title: "CPU" },
                    { key: "memory", title: "RAM" }
                ]
                delegate: Item {
                    id: box
                    required property var modelData
                    readonly property int v: card.cur ? card.pct(card.cur[modelData.key]) : 0
                    readonly property bool hot: v >= 90
                    width: (detail.width - Math.round(10 * card.k)) / 2
                    height: Math.round(78 * card.k)
                    Corners { c: box.hot ? Theme.danger : Theme.borderAccent }
                    Label { x: Math.round(9 * card.k); y: Math.round(8 * card.k); text: box.modelData.title }
                    Text {
                        x: Math.round(9 * card.k); y: Math.round(20 * card.k)
                        text: card.cur && card.isOn(card.cur) ? box.v + "%" : "-"
                        color: box.hot ? Theme.danger : Theme.text
                        font.family: Theme.fontFamily; font.pixelSize: Math.round(20 * card.k); font.bold: true
                    }
                    // CPU - график из spark, RAM - полоска
                    Canvas {
                        id: spark
                        visible: box.modelData.key === "cpu"
                        x: Math.round(9 * card.k); width: parent.width - 2 * x
                        y: parent.height - height - Math.round(8 * card.k); height: Math.round(20 * card.k)
                        readonly property var vals: card.cur && Array.isArray(card.cur.spark) ? card.cur.spark : []
                        onValsChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            if (vals.length < 2) return
                            ctx.strokeStyle = box.hot ? Theme.danger : Theme.text
                            ctx.lineWidth = 1
                            ctx.beginPath()
                            for (let i = 0; i < vals.length; i++) {
                                const px = i / (vals.length - 1) * width
                                const py = height - Math.max(0, Math.min(100, Number(vals[i]))) / 100 * (height - 1) - 0.5
                                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
                            }
                            ctx.stroke()
                        }
                    }
                    Item {
                        visible: box.modelData.key !== "cpu"
                        x: Math.round(9 * card.k); width: parent.width - 2 * x
                        y: parent.height - Math.round(16 * card.k); height: Math.max(2, Math.round(3 * card.k))
                        Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.trackBg }
                        Rectangle {
                            width: parent.width * box.v / 100; height: parent.height; radius: height / 2
                            color: box.hot ? Theme.danger : Theme.text
                        }
                    }
                }
            }
        }

        // кнопки
        Row {
            id: btns
            width: parent.width
            spacing: Math.round(6 * card.k)
            property bool confirm: false   // первый клик по «Перезагрузить» - спросить ещё раз
            Timer { id: confirmT; interval: 3000; onTriggered: btns.confirm = false }
            readonly property var list: [
                { id: "ssh", g: String.fromCodePoint(0xF018D), t: "SSH", show: true },
                { id: "hub", g: String.fromCodePoint(0xF03CC), t: "HUB", show: GiatHub.web !== "" },
                { id: "reboot", g: String.fromCodePoint(0xF0709), t: btns.confirm ? "ТОЧНО?" : "РЕБУТ", show: true }
            ].filter(b => b.show)
            Repeater {
                model: btns.list
                delegate: Item {
                    id: btn
                    required property var modelData
                    readonly property bool danger: modelData.id === "reboot" && btns.confirm
                    width: (btns.width - btns.spacing * (btns.list.length - 1)) / btns.list.length
                    height: Math.round(30 * card.k)
                    Rectangle { anchors.fill: parent; anchors.margins: 1; color: bArea.containsMouse ? Theme.bgCard : "transparent" }
                    Brackets { c: btn.danger ? Theme.danger : bArea.containsMouse ? Theme.text : Theme.borderAccent }
                    Row {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * card.k)
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: btn.modelData.g; color: btn.danger ? Theme.danger : Theme.text
                            font.family: Theme.iconFont; font.pixelSize: Math.round(12 * card.k)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: btn.modelData.t; color: btn.danger ? Theme.danger : Theme.text
                            font.family: Theme.fontFamily; font.pixelSize: Math.round(10 * card.k)
                            font.bold: true; font.letterSpacing: 1
                        }
                    }
                    MouseArea {
                        id: bArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const id = btn.modelData.id
                            if (id === "ssh") GiatHub.ssh(card.sel)
                            else if (id === "hub") GiatHub.openWeb()
                            else if (!btns.confirm) { btns.confirm = true; confirmT.restart() }
                            else { btns.confirm = false; GiatHub.reboot(card.sel) }
                        }
                    }
                }
            }
        }
    }
}
