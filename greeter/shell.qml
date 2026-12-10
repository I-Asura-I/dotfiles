// Giat Greeter - экран входа после включения ПК (вместо SDDM и т.п.).
// Работает через greetd: greetd запускает этот экран в маленьком композиторе cage
// от системного пользователя «greeter», а после ввода пароля запускает Hyprland.
//
// Чёрный экран, время, выбор пользователя, пароль - в стиле экрана блокировки райса.
//
// Предпросмотр в обычной сессии (войти так нельзя, только посмотреть):
//     qs -p ~/dotfiles/greeter
// Установка: sudo ~/dotfiles/greeter/install.sh
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    // ---- настройки (config.json рядом, его пишет install.sh) ----
    property var session: ["start-hyprland"]   // чем запускать сессию после входа
    FileView {
        path: Quickshell.shellDir + "/config.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (Array.isArray(j.session) && j.session.length > 0) root.session = j.session
            } catch (e) {}
        }
    }

    // ---- пользователи: обычные (UID 1000+) из /etc/passwd ----
    property var users: []
    property int idx: 0
    readonly property string user: users.length > 0 ? users[idx % users.length].name : ""
    FileView {
        path: "/etc/passwd"
        onLoaded: {
            const out = []
            for (const line of text().split("\n")) {
                const f = line.split(":")
                if (f.length < 7) continue
                const uid = parseInt(f[2])
                const shell = f[6]
                if (uid < 1000 || uid >= 60000) continue
                if (shell.indexOf("nologin") >= 0 || shell.indexOf("/false") >= 0) continue
                out.push({ name: f[0] })
            }
            root.users = out
            root.pickLast()
        }
    }

    // ---- последний вошедший пользователь (чтобы не выбирать каждый раз) ----
    property string lastUser: ""
    FileView {
        id: lastFile
        path: "/var/cache/giat-greeter/last-user"
        printErrors: false
        onLoaded: { root.lastUser = text().trim(); root.pickLast() }
    }
    function pickLast() {
        const i = users.findIndex(u => u.name === lastUser)
        if (i >= 0) idx = i
    }
    function switchUser(d) {
        if (busy || users.length < 2) return
        idx = (idx + d + users.length) % users.length
        status = ""
    }

    // ---- вход ----
    readonly property bool live: Greetd.available   // false - предпросмотр в обычной сессии
    property bool busy: false
    property string status: ""
    property string pending: ""

    function login(pw) {
        if (busy || user === "") return
        if (!live) { status = "Предпросмотр: вход отключён"; return }
        busy = true
        status = ""
        pending = pw
        Greetd.createSession(user)
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                Greetd.respond(root.pending)   // greetd спрашивает пароль - отдаём
                root.pending = ""
            } else if (error) {
                root.status = message
            }
        }
        function onAuthFailure(message) {
            root.busy = false
            root.status = "Неверный пароль"
            root.shake()
        }
        function onError(error) {
            root.busy = false
            root.status = error
            Greetd.cancelSession()
        }
        function onReadyToLaunch() {
            lastFile.setText(root.user)
            Greetd.launch(root.session)
        }
    }

    signal shake()

    // ---- окно: cage растягивает его на весь экран ----
    FloatingWindow {
        id: win
        visible: true
        color: "black"
        implicitWidth: 1280; implicitHeight: 800

        readonly property string font: "JetBrainsMono Nerd Font"
        readonly property real u: Math.max(0.6, stage.height / 1080)   // масштаб под высоту экрана

        SystemClock { id: clock; precision: SystemClock.Minutes }

        // Где рисовать. cage с несколькими мониторами растягивает окно на все сразу,
        // поэтому всё ставим по центру самого большого монитора, остальные просто чёрные.
        // В предпросмотре (обычная сессия) - по центру окна.
        readonly property var mainScreen: {
            let best = null
            for (const sc of Quickshell.screens)
                if (!best || sc.width * sc.height > best.width * best.height) best = sc
            return best
        }
        readonly property bool spread: root.live && Quickshell.screens.length > 1 && mainScreen !== null
        readonly property real minX: Math.min(...Quickshell.screens.map(sc => sc.x))
        readonly property real minY: Math.min(...Quickshell.screens.map(sc => sc.y))

        Item {
            id: stage
            x: win.spread ? win.mainScreen.x - win.minX : 0
            y: win.spread ? win.mainScreen.y - win.minY : 0
            width: win.spread ? win.mainScreen.width : parent.width
            height: win.spread ? win.mainScreen.height : parent.height

            // время
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.12)
                text: Qt.formatTime(clock.date, "HH:mm")
                color: "white"
                font.family: win.font
                font.pixelSize: Math.round(70 * win.u)
                renderType: Text.CurveRendering
            }

            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: Math.round(60 * win.u)
                spacing: Math.round(18 * win.u)

                // выбор пользователя: ‹ имя ›  (стрелки - только если пользователей больше одного)
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Math.round(6 * win.u)
                    Item {   // стрелка назад
                        visible: root.users.length > 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(44 * win.u); height: width
                        Text {
                            anchors.centerIn: parent
                            text: "‹"
                            color: areaL.containsMouse ? "white" : "#6a6a6a"
                            font.family: win.font; font.pixelSize: Math.round(26 * win.u)
                        }
                        MouseArea {
                            id: areaL
                            anchors.fill: parent
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.switchUser(-1); pw.forceActiveFocus() }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        // клик по имени - следующий пользователь
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -8
                            cursorShape: root.users.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: { root.switchUser(1); pw.forceActiveFocus() }
                        }
                        text: root.user
                        color: "white"
                        font.family: win.font; font.pixelSize: Math.round(18 * win.u); font.letterSpacing: 2
                        renderType: Text.CurveRendering
                    }
                    Item {   // стрелка вперёд
                        visible: root.users.length > 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(44 * win.u); height: width
                        Text {
                            anchors.centerIn: parent
                            text: "›"
                            color: areaR.containsMouse ? "white" : "#6a6a6a"
                            font.family: win.font; font.pixelSize: Math.round(26 * win.u)
                        }
                        MouseArea {
                            id: areaR
                            anchors.fill: parent
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.switchUser(1); pw.forceActiveFocus() }
                        }
                    }
                }

                // поле пароля - как в экране блокировки райса: скруглённая белая обводка, точки
                Rectangle {
                    id: field
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.round(380 * win.u); height: Math.round(52 * win.u)
                    radius: Math.round(25 * win.u)
                    color: "black"
                    border.width: 3
                    border.color: root.status !== "" && root.live ? "#ff003c" : (root.busy ? "#6a6a6a" : "white")
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    property real dx: 0
                    transform: Translate { x: field.dx }
                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: field; property: "dx"; to: 12; duration: 50 }
                        NumberAnimation { target: field; property: "dx"; to: -12; duration: 70 }
                        NumberAnimation { target: field; property: "dx"; to: 8; duration: 60 }
                        NumberAnimation { target: field; property: "dx"; to: 0; duration: 50 }
                    }
                    Connections { target: root; function onShake() { shakeAnim.restart(); pw.text = "" } }

                    // точки вместо букв
                    Row {
                        anchors.centerIn: parent
                        spacing: Math.round(10 * win.u)
                        Repeater {
                            model: Math.min(pw.text.length, 20)
                            Rectangle {
                                width: Math.round(10 * win.u); height: width; radius: width / 2
                                color: "white"
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: pw.text.length === 0
                        text: root.busy ? "Вход…" : "Пароль"
                        color: "#4a4a4a"
                        font.family: win.font; font.pixelSize: Math.round(13 * win.u)
                    }

                    TextInput {
                        id: pw
                        anchors.fill: parent
                        opacity: 0                 // невидимый: показываем точки выше
                        focus: true
                        enabled: !root.busy
                        echoMode: TextInput.Password
                        onTextChanged: if (text.length > 0 && !root.busy) root.status = ""
                        onAccepted: { root.login(text); if (!root.live) text = "" }
                        // Tab / ↑ / ↓ - сменить пользователя
                        Keys.onTabPressed: root.switchUser(1)
                        Keys.onBacktabPressed: root.switchUser(-1)
                        Keys.onUpPressed: root.switchUser(-1)
                        Keys.onDownPressed: root.switchUser(1)
                        Keys.onEscapePressed: text = ""
                    }
                    MouseArea { anchors.fill: parent; onClicked: pw.forceActiveFocus() }
                }

                // ошибка / подсказка
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.status !== "" ? root.status
                        : (root.users.length > 1 ? "Tab - сменить пользователя" : "")
                    color: root.status !== "" && root.live ? "#ff003c" : "#4a4a4a"
                    font.family: win.font; font.pixelSize: Math.round(12 * win.u)
                    height: Math.round(16 * win.u)
                }
            }
        }
    }
}
