pragma Singleton
// GiatHub.qml - состояние серверов из Giat Hub для модуля «Серверы» в баре.
// Раз в N секунд спрашивает API Хаба (тот же, что у Giat Wall) и хранит список серверов.
//
// Токен НЕ хранится в репозитории: он лежит в ~/.config/quickshell/state/hub-token
// (папка state/ в .gitignore). Нет файла - модуль просто не показывается.
// Адрес API, адрес веб-панели, SSH-имена и интервал - в настройках бара (state/bar-state.json).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"
    readonly property string tokenPath: stateDir + "/hub-token"

    // ---- настройки ----
    property string api: "http://10.8.0.1:8090/wall/api/state"
    property string web: ""                 // веб-панель Хаба (кнопка «Открыть в Hub»)
    property string sshMap: "local=bridge"  // имя=ssh-хост через запятую; кого нет - ssh по имени
    property int interval: 5                // секунд

    FileView {
        path: root.stateDir + "/bar-state.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (typeof j.hubApi === "string" && j.hubApi !== "") root.api = j.hubApi
                if (typeof j.hubWeb === "string") root.web = j.hubWeb
                if (typeof j.hubSsh === "string") root.sshMap = j.hubSsh
                if (typeof j.hubInterval === "number") root.interval = Math.max(2, j.hubInterval)
            } catch (e) {}
        }
    }

    // есть ли токен (сам токен в QML не читаем - его подставляет sh)
    property bool hasToken: false
    FileView {
        path: root.tokenPath
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: root.hasToken = text().trim() !== ""
        onLoadFailed: root.hasToken = false
    }

    // ---- данные ----
    property var servers: []        // [{ name, label, state, cpu, memory, spark, ... }]
    property bool ok: false         // последний запрос удался
    property bool everOk: false     // хоть раз получили данные
    property bool failed: false     // последний запрос НЕ удался (до первого ответа - false)
    readonly property int online: servers.filter(s => s.state === "on").length
    readonly property bool alert: hasToken && failed || servers.some(s => s.state === "lost")

    Process {
        id: proc
        // $1 - файл с токеном, $2 - адрес API. Токен не попадает в командную строку QML.
        command: ["sh", "-c", "curl -s --max-time 4 --cookie \"giat_wall=$(cat \"$1\")\" \"$2\"",
                  "sh", root.tokenPath, root.api]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    root.servers = data.servers ?? []
                    root.ok = true
                    root.everOk = true
                    root.failed = false
                } catch (e) {
                    root.ok = false
                    root.failed = true
                }
            }
        }
    }
    Timer {
        interval: root.interval * 1000
        running: root.hasToken
        repeat: true; triggeredOnStart: true
        onTriggered: if (!proc.running) proc.running = true
    }

    // ---- действия ----
    function sshHost(name) {
        for (const pair of sshMap.split(",")) {
            const p = pair.split("=")
            if (p.length === 2 && p[0].trim() === name) return p[1].trim()
        }
        return name
    }
    function ssh(name) { Quickshell.execDetached(["kitty", "-e", "ssh", sshHost(name)]) }
    // перезагрузка через ssh: sudo спросит пароль в окне kitty
    function reboot(name) { Quickshell.execDetached(["kitty", "-e", "ssh", "-t", sshHost(name), "sudo reboot"]) }
    function openWeb() { if (web !== "") Quickshell.execDetached(["xdg-open", web]) }
}
