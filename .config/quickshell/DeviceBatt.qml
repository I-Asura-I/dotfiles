pragma Singleton
// DeviceBatt.qml - заряд внешних устройств для модуля «Устройства» в баре.
// Источники:
//   1. Bluetooth (наушники, колонки и всё, что BlueZ отдаёт с зарядом);
//   2. UPower (геймпад DualSense и прочее, что ядро показывает как батарею);
//   3. мышь Attack Shark через 2.4G-донгл (scripts/mouse-battery.py).
// Настройки (порог красного, мышь вкл/выкл) берутся из state/bar-state.json -
// их меняет страница «Бар» в настройках.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.UPower

Singleton {
    id: root

    // ---- настройки ----
    property int low: 10          // ниже этого процента - красный
    property bool mouseOn: true   // слушать донгл мыши

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/bar-state.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (typeof j.devicesLow === "number") root.low = j.devicesLow
                if (typeof j.devicesMouse === "boolean") root.mouseOn = j.devicesMouse
            } catch (e) {}
        }
    }

    // ---- свои значки устройств: { "имя": "speaker" } в state/devices-icons.json ----
    // Bluetooth часто врёт о типе (колонка называет себя гарнитурой), поэтому
    // клик по устройству в списке переключает значок, и выбор запоминается.
    property var custom: ({})
    readonly property var kindOrder: ["headphones", "headset", "speaker", "mouse", "keyboard", "gamepad", "phone", "other"]
    FileView {
        id: customFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/devices-icons.json"
        printErrors: false
        onLoaded: { try { root.custom = JSON.parse(text()) } catch (e) { root.custom = ({}) } }
    }
    function cycleKind(name, cur) {
        const next = kindOrder[(kindOrder.indexOf(cur) + 1) % kindOrder.length]
        const o = Object.assign({}, custom)
        o[name] = next
        custom = o
        customFile.setText(JSON.stringify(o, null, 2))
    }
    function finalKind(name, auto) { return custom[name] ?? auto }

    // ---- значки (Nerd Font) ----
    readonly property var glyphs: ({
        headphones: String.fromCodePoint(0xF02CB),
        headset:    String.fromCodePoint(0xF02CE),
        speaker:    String.fromCodePoint(0xF04C3),
        mouse:      String.fromCodePoint(0xF037D),
        keyboard:   String.fromCodePoint(0xF030C),
        gamepad:    String.fromCodePoint(0xF02B4),
        phone:      String.fromCodePoint(0xF011C),
        other:      String.fromCodePoint(0xF00AF),
        many:       String.fromCodePoint(0xF0FB0)   // «устройства» - общий значок для 2+
    })
    function glyph(kind) { return glyphs[kind] ?? glyphs.other }

    // Bluetooth отдаёт тип строкой-иконкой: "audio-headset", "input-gaming" и т.п.
    function kindOf(s) {
        s = String(s || "").toLowerCase()
        if (s.indexOf("headset") >= 0) return "headset"
        if (s.indexOf("headphone") >= 0) return "headphones"
        if (s.indexOf("speaker") >= 0 || s.indexOf("audio") >= 0) return "speaker"
        if (s.indexOf("mouse") >= 0) return "mouse"
        if (s.indexOf("keyboard") >= 0) return "keyboard"
        if (s.indexOf("gaming") >= 0 || s.indexOf("joystick") >= 0 || s.indexOf("gamepad") >= 0) return "gamepad"
        if (s.indexOf("phone") >= 0) return "phone"
        return "other"
    }
    // UPower отдаёт тип числом
    function upKind(t) {
        if (t === UPowerDeviceType.Mouse) return "mouse"
        if (t === UPowerDeviceType.Keyboard) return "keyboard"
        if (t === UPowerDeviceType.GamingInput) return "gamepad"
        if (t === UPowerDeviceType.Headset) return "headset"
        if (t === UPowerDeviceType.Headphones) return "headphones"
        if (t === UPowerDeviceType.Speakers) return "speaker"
        if (t === UPowerDeviceType.Phone) return "phone"
        return ""
    }

    // ---- мышь через донгл ----
    property int mouseLevel: 0
    property string mouseStatus: "absent"   // battery / charging / asleep / absent / noaccess
    Process {
        command: ["python3", Quickshell.shellDir + "/scripts/mouse-battery.py"]
        running: root.mouseOn
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim().split(" ")
                root.mouseLevel = parseInt(p[0]) || 0
                root.mouseStatus = p[1] ?? "absent"
            }
        }
    }

    // ---- общий список: [{ key, name, kind, pct, charging, asleep }] ----
    function btList() {
        const a = Bluetooth.defaultAdapter
        if (!a || !a.enabled || !a.devices) return []
        return a.devices.values !== undefined ? a.devices.values : a.devices
    }
    readonly property var items: {
        const out = []
        for (const d of btList()) {
            if (d.state !== BluetoothDeviceState.Connected || !d.batteryAvailable) continue
            out.push({ key: "bt:" + d.address, name: d.name || d.deviceName || d.address,
                       kind: finalKind(d.name || d.deviceName || d.address, kindOf(d.icon)), pct: Math.round(d.battery * 100), charging: false, asleep: false })
        }
        for (const u of UPower.devices.values) {
            if (u.isLaptopBattery || !u.isPresent) continue
            const k = upKind(u.type)
            if (k === "") continue
            if (String(u.nativePath).indexOf("bluez") >= 0) continue   // уже есть из Bluetooth
            out.push({ key: "up:" + u.nativePath, name: u.model || "Устройство",
                       kind: finalKind(u.model || "Устройство", k), pct: Math.round(u.percentage * 100),
                       charging: u.state === UPowerDeviceState.Charging, asleep: false })
        }
        if (mouseOn && (mouseStatus === "battery" || mouseStatus === "charging" || mouseStatus === "asleep"))
            out.push({ key: "mouse", name: "Attack Shark", kind: finalKind("Attack Shark", "mouse"), pct: mouseLevel,
                       charging: mouseStatus === "charging", asleep: mouseStatus === "asleep" })
        return out
    }
    function isLow(it) { return !it.charging && it.pct < low }
    readonly property bool anyLow: items.some(it => isLow(it))
    // значок в баре: одно устройство - его значок, несколько - общий
    readonly property string barGlyph: items.length === 1 ? glyph(items[0].kind) : glyphs.many
}
