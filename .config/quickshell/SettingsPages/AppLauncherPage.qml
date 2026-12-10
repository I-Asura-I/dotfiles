import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: page

    property real marginLeft: 0
    property real marginRight: 10
    property real marginTop: 0
    property real marginBottom: 0
    // Settings.qml listens for this and gives keyboard focus back to the window (so Esc works)
    signal searchFocusReleased()
    signal closeRequested()
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    // Launcher config (shared with AppLauncher.qml through state/launcher-state.json)
    // Keep in sync with `defaults` in AppLauncher.qml
    readonly property var defaults: ({
        width: 420, lines: 3, typingLines: 4, itemH: 44, iconSize: 24, radius: 10, inputH: 38, scale: 1, borderWidth: 1, dim: 0,
        inputAlpha: 0, iconAlpha: 1, iconColor: "accent", dragEnabled: true, syncOpacity: false, offX: 0, offY: 0,
        startMode: "apps", matching: "prefix", sortMode: "recent",
        showWindows: true, showIcons: true, showTabs: false, centerInput: false,
        hoverSelect: true, clickToExit: true, wrapNav: true, animate: true, placeholder: "",
        clipMax: 200, opacityMin: 20, opacityStep: 10,
        opacityScript: "~/.config/hypr/scripts/opacity.sh"
    })
    readonly property var startModes: ["apps", "clipboard", "opacity"]
    readonly property var startModeLabels: ({ apps: "ПРИЛОЖЕНИЯ", clipboard: "БУФЕР", opacity: "ПРОЗРАЧНОСТЬ" })
    readonly property var matchModes: ["prefix", "words", "contains", "fuzzy"]
    readonly property var matchLabels: ({ prefix: "ПРЕФИКС", words: "НАЧАЛО СЛОВА", contains: "СОДЕРЖИТ", fuzzy: "НЕЧЁТКИЙ" })
    readonly property var sortModes: ["recent", "alpha", "none"]
    readonly property var iconColorModes: ["original", "accent"]
    readonly property var iconColorLabels: ({ original: "ОРИГИНАЛ", accent: "АКЦЕНТ" })
    readonly property var sortLabels: ({ recent: "НЕДАВНИЕ", alpha: "A-Z", none: "ПОРЯДОК .DESKTOP" })

    // values changed from their defaults (reassigned on every change so bindings update)
    property var s: ({})
    property bool selfWrite: false
    property bool ready: false
    property bool wipe: false

    function val(k) { return s[k] !== undefined ? s[k] : defaults[k] }
    function set(k, v) {
        const o = {}
        o[k] = v
        setMany(o)
    }
    function setMany(o) {
        if (!ready) return
        s = Object.assign({}, s, o)
        saveTimer.restart()
    }
    function resetAll() {
        s = ({})
        wipe = true
        saveTimer.restart()
    }

    readonly property bool modified: Object.keys(defaults).some(k => val(k) !== defaults[k])

    // ------------------------------------------------------------------
    // Persistence
    // ------------------------------------------------------------------

    FileView {
        id: settingsFile
        path: page.stateDir + "/launcher-state.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: if (!page.selfWrite) page.loadSettings()
        onLoadFailed: page.ready = true
    }

    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", page.stateDir]
    }

    function loadSettings() {
        try {
            const j = JSON.parse(settingsFile.text())
            const o = {}
            for (const k in defaults)
                if (j[k] !== undefined && typeof j[k] === typeof defaults[k]) o[k] = j[k]
            s = o
            ready = true
        } catch (error) {}
    }

    Timer {
        id: saveTimer
        interval: 150
        onTriggered: {
            page.selfWrite = true
            selfTimer.restart()
            try {
                let base = {}
                try { base = JSON.parse(settingsFile.text()) } catch (e) {}
                const out = page.wipe ? Object.assign({}, page.defaults)
                                      : Object.assign({}, page.defaults, base, page.s)
                page.wipe = false
                settingsFile.setText(JSON.stringify(out, null, 2))
            } catch (error) {}
        }
    }

    // ignore the file-change echo of our own write
    Timer { id: selfTimer; interval: 600; onTriggered: page.selfWrite = false }

    // ---- collapsed sections (remembered between sessions) ----
    property var collapsed: ({})
    function isCollapsed(k) { return collapsed[k] === true }
    function toggleSection(k) {
        const o = Object.assign({}, collapsed)
        if (o[k]) delete o[k]; else o[k] = true
        collapsed = o
        uiSaveTimer.restart()
    }
    FileView {
        id: uiFile
        path: page.stateDir + "/launcher-page-ui.json"
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(uiFile.text())
                page.collapsed = (j && typeof j === "object") ? j : ({})
            } catch (error) {}
        }
    }
    Timer {
        id: uiSaveTimer
        interval: 300
        onTriggered: { try { uiFile.setText(JSON.stringify(page.collapsed)) } catch (error) {} }
    }

    // ------------------------------------------------------------------
    // Reusable inline components (same as BarPage.qml)
    // ------------------------------------------------------------------

    component Cols: Grid {
        property int cols: 2
        readonly property real cellWidth: Math.floor((width - (cols - 1) * columnSpacing) / cols)
        width: parent.width
        columns: cols
        columnSpacing: 12
        rowSpacing: 6
    }

    component SectionTitle: Text {
        color: Theme.text
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSection; font.bold: true; font.letterSpacing: 2
    }

    // Section title + minimal chevron. Folds the Card(s) next to it.
    component SectionHeader: Item {
        id: sh
        property string title: ""
        property string key: ""
        readonly property bool folded: page.isCollapsed(key)
        width: parent.width
        height: 24

        function apply() {
            for (const c of parent.children)
                if (c !== sh && c.isCard === true) c.visible = !folded
        }
        onFoldedChanged: apply()
        Component.onCompleted: apply()

        SectionTitle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: sh.title
        }
        Text {
            id: chev
            anchors.right: parent.right
            anchors.rightMargin: 30
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf077"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody
            color: hdrMouse.containsMouse ? Theme.accent : Theme.textDim
            rotation: sh.folded ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
        MouseArea {
            id: hdrMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: page.toggleSection(sh.key)
        }
    }

    component GroupLabel: Text {
        color: Theme.accent2
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeGroup; font.bold: true; font.letterSpacing: 1
    }

    // small grey explanation under a section title
    component Note: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Theme.textDim
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSmall
    }

    component Divider: Rectangle {
        width: parent.width; height: 1
        color: Theme.border
        opacity: 0.5
    }

    component Card: Rectangle {
        id: card
        readonly property bool isCard: true
        default property alias contentData: cardColumn.data
        width: parent.width
        height: cardColumn.implicitHeight + 20
        radius: Theme.radius
        color: "#00000000"; border.width: 1; border.color: Theme.border

        Column {
            id: cardColumn
            x: 10; y: 10
            width: parent.width - 20
            spacing: 8
        }
    }

    component SmallButton: Rectangle {
        id: sb
        property string label: ""
        property bool current: false
        property bool buttonEnabled: true
        property string labelFont: Theme.fontFamily
        signal clicked()
        height: 26; radius: Theme.radius
        opacity: buttonEnabled ? 1.0 : 0.35
        color: current ? Theme.alpha(Theme.accent, 0.10) : (sbMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: current || sbMouse.containsMouse ? Theme.accent : Theme.border

        Text {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, sb.width - 8)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: sb.label
            color: sb.current ? Theme.accent : Theme.text
            font.family: sb.labelFont; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
        }

        MouseArea {
            id: sbMouse
            anchors.fill: parent; hoverEnabled: true
            enabled: sb.buttonEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: sb.clicked()
        }
    }

    // On/off switch as a single button: filled dot + highlight = on.
    component ToggleRow: Item {
        id: tg
        property string label: ""
        property bool checked: false
        property bool locked: false
        signal toggled(bool v)

        width: parent.cellWidth ?? parent.width
        height: 26
        opacity: enabled ? 1.0 : 0.4

        SmallButton {
            y: tg.height - 26
            width: tg.width; height: 26
            label: (tg.checked ? "● " : "○ ") + tg.label
            current: tg.checked
            buttonEnabled: !tg.locked
            onClicked: tg.toggled(!tg.checked)
        }
    }

    component LSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }

    // Label on top, one button per option side by side (wraps after `maxCols`).
    component LChoice: Item {
        id: ch
        property string label: ""
        property var options: []
        property string current: ""
        property int maxCols: 4
        property var labels: ({})
        signal picked(string v)

        readonly property int cols: Math.max(1, Math.min(options.length, maxCols))

        width: parent.cellWidth ?? parent.width
        height: lbl.implicitHeight + 3 + flow.implicitHeight
        opacity: enabled ? 1.0 : 0.4

        Text {
            id: lbl
            text: ch.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        Flow {
            id: flow
            y: lbl.implicitHeight + 3
            width: parent.width
            spacing: 6

            Repeater {
                model: ch.options
                delegate: SmallButton {
                    required property string modelData
                    width: Math.floor((ch.width - (ch.cols - 1) * 6) / ch.cols)
                    label: ch.labels[modelData] ?? modelData.toUpperCase()
                    current: modelData === ch.current
                    buttonEnabled: ch.enabled
                    onClicked: ch.picked(modelData)
                }
            }
        }
    }

    // Label on top, ONE button that shows the current option; click = next option.
    component CycleChoice: Item {
        id: cy
        property string label: ""
        property var options: []
        property string current: ""
        property var labels: ({})
        signal picked(string v)

        width: parent.cellWidth ?? parent.width
        property string valueFont: Theme.fontFamily
        height: cyLabel.implicitHeight + 3 + 26
        opacity: enabled ? 1.0 : 0.4

        Text {
            id: cyLabel
            text: cy.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        SmallButton {
            y: cyLabel.implicitHeight + 3
            width: cy.width
            labelFont: cy.valueFont
            label: (cy.labels[cy.current] ?? cy.current.toUpperCase()) + "  ›"
            buttonEnabled: cy.enabled
            onClicked: {
                const i = cy.options.indexOf(cy.current)
                cy.picked(cy.options[(i + 1) % cy.options.length])
            }
        }
    }

    // ------------------------------------------------------------------
    // UI
    //
    // Sections: Layout & appearance · Behavior · Search · Clipboard · Opacity · Usage
    // ------------------------------------------------------------------

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: page.marginLeft
        anchors.rightMargin: 0
        anchors.topMargin: page.marginTop
        anchors.bottomMargin: page.marginBottom
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            id: scrollBar
            implicitWidth: 8
            leftPadding: 4
            rightPadding: 0
            topPadding: 35
            bottomPadding: 8
            background: Rectangle { color: "transparent" }
            contentItem: Rectangle {
                implicitWidth: 4
                radius: width / 2
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
            }
        }

        Column {
            id: content
            width: flick.width
            spacing: 8

            // ---------------- TITLE + RESET ----------------
            Item {
                width: parent.width; height: 26

                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: "ЛАУНЧЕР"; color: Theme.text
                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeTitle; font.letterSpacing: 3
                }

                SmallButton {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 130; height: 22
                    label: "СБРОСИТЬ ВСЁ"
                    buttonEnabled: page.modified
                    onClicked: page.resetAll()
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            // ---------------- LAYOUT & APPEARANCE ----------------
            Column {
                id: secLayout
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "РАСПОЛОЖЕНИЕ И ВИД"; key: "layout" }

                Card {
                    Cols {
                        LSlider {
                            label: "ШИРИНА"
                            from: 300; to: 900; step: 10; unit: " px"
                            value: page.val("width")
                            onMoved: v => page.set("width", v)
                        }
                        LSlider {
                            label: "ВИДИМЫХ СТРОК (ПОКОЙ)"
                            from: 0; to: 12; step: 1; unit: ""
                            value: page.val("lines")
                            onMoved: v => page.set("lines", v)
                        }
                        LSlider {
                            label: "ВИДИМЫХ СТРОК (ВВОД)"
                            from: 0; to: 12; step: 1; unit: ""
                            value: page.val("typingLines")
                            onMoved: v => page.set("typingLines", v)
                        }
                        LSlider {
                            label: "ВЫСОТА СТРОКИ"
                            from: 28; to: 72; step: 2; unit: " px"
                            value: page.val("itemH")
                            onMoved: v => page.set("itemH", v)
                        }
                        LSlider {
                            label: "ВЫСОТА ПОЛЯ ВВОДА"
                            from: 26; to: 60; step: 2; unit: " px"
                            value: page.val("inputH")
                            onMoved: v => page.set("inputH", v)
                        }
                        LSlider {
                            label: "РАЗМЕР ЗНАЧКОВ"
                            enabled: page.val("showIcons")
                            from: 16; to: 56; step: 2; unit: " px"
                            value: page.val("iconSize")
                            onMoved: v => page.set("iconSize", v)
                        }
                        LSlider {
                            label: "РАДИУС УГЛОВ"
                            from: 0; to: 30; step: 1; unit: " px"
                            value: page.val("radius")
                            onMoved: v => page.set("radius", v)
                        }
                        LSlider {
                            label: "МАСШТАБ"
                            from: 0.8; to: 1.4; step: 0.05; unit: "×"; decimals: 2
                            value: page.val("scale")
                            onMoved: v => page.set("scale", v)
                        }
                        LSlider {
                            label: "ТОЛЩИНА ОБВОДКИ"
                            from: 0; to: 4; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("borderWidth")
                            onMoved: v => page.set("borderWidth", v)
                        }
                        LSlider {
                            label: "НЕПРОЗРАЧНОСТЬ ПОЛЯ ВВОДА"
                            from: 0; to: 0.5; step: 0.02; unit: "%"; displayScale: 100
                            value: page.val("inputAlpha")
                            onMoved: v => page.set("inputAlpha", v)
                        }
                        LSlider {
                            label: "НЕПРОЗРАЧНОСТЬ ЗНАЧКОВ"
                            from: 0.1; to: 1; step: 0.05; unit: "%"; displayScale: 100
                            value: page.val("iconAlpha")
                            onMoved: v => page.set("iconAlpha", v)
                        }
                    }

                    Divider {}

                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "ЗНАЧКИ"; checked: page.val("showIcons")
                            onToggled: v => page.set("showIcons", v)
                        }
                        ToggleRow {
                            label: "ВКЛАДКИ РЕЖИМОВ"; checked: page.val("showTabs")
                            onToggled: v => page.set("showTabs", v)
                        }
                        ToggleRow {
                            label: "СИНХР. ПРОЗРАЧНОСТЬ ФОНА"; checked: page.val("syncOpacity")
                            onToggled: v => page.set("syncOpacity", v)
                        }
                        ToggleRow {
                            label: "ПОЛЕ ПО ЦЕНТРУ"; checked: page.val("centerInput")
                            onToggled: v => page.set("centerInput", v)
                        }
                        ToggleRow {
                            label: "АНИМАЦИЯ"; checked: page.val("animate")
                            onToggled: v => page.set("animate", v)
                        }
                        CycleChoice {
                            label: "ЦВЕТ ЗНАЧКОВ"
                            options: page.iconColorModes; labels: page.iconColorLabels
                            current: page.val("iconColor")
                            onPicked: v => page.set("iconColor", v)
                        }
                    }
                }
            }

            // ---------------- BEHAVIOR ----------------
            Column {
                id: secBehavior
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "ПОВЕДЕНИЕ"; key: "behavior" }

                Card {
                    LChoice {
                        label: "ОТКРЫВАТЬ В (ЕСЛИ РЕЖИМ НЕ УКАЗАН)"
                        options: page.startModes; labels: page.startModeLabels
                        maxCols: 3
                        current: page.val("startMode")
                        onPicked: v => page.set("startMode", v)
                    }
                    Cols {
                        cols: 2
                        ToggleRow {
                            label: "ВЫБОР НАВЕДЕНИЕМ"; checked: page.val("hoverSelect")
                            onToggled: v => page.set("hoverSelect", v)
                        }
                        ToggleRow {
                            label: "ПО КРУГУ"; checked: page.val("wrapNav")
                            onToggled: v => page.set("wrapNav", v)
                        }
                        ToggleRow {
                            label: "ПЕРЕТАСКИВАЕМЫЙ"; checked: page.val("dragEnabled")
                            onToggled: v => page.set("dragEnabled", v)
                        }
                        SmallButton {
                            width: parent.cellWidth
                            label: "СБРОСИТЬ ПОЛОЖЕНИЕ"
                            buttonEnabled: page.val("offX") !== 0 || page.val("offY") !== 0
                            onClicked: page.setMany({ offX: 0, offY: 0 })
                        }
                    }
                }
            }

            // ---------------- APPS & WINDOWS ----------------
            Column {
                id: secSearch
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "ПРИЛОЖЕНИЯ И ОКНА"; key: "search" }

                Card {
                    Cols {
                        CycleChoice {
                            label: "ПОИСК"
                            options: page.matchModes; labels: page.matchLabels
                            current: page.val("matching")
                            onPicked: v => page.set("matching", v)
                        }
                        CycleChoice {
                            label: "СОРТИРОВКА"
                            options: page.sortModes; labels: page.sortLabels
                            current: page.val("sortMode")
                            onPicked: v => page.set("sortMode", v)
                        }
                    }
                    Note { text: "Начни запрос с >, чтобы выполнить его как команду." }
                }
            }

            // ---------------- CLIPBOARD ----------------
            Column {
                id: secClip
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "БУФЕР"; key: "clipboard" }

                Card {
                    Cols {
                        LSlider {
                            label: "МАКС. ЗАПИСЕЙ"
                            from: 20; to: 1000; step: 20; unit: ""
                            value: page.val("clipMax")
                            onMoved: v => page.set("clipMax", v)
                        }
                    }
                    Note { text: "Нужны cliphist + wl-clipboard (запускай `wl-paste --watch cliphist store` при старте). Del удаляет выбранную запись, Ctrl+Shift+Del очищает историю, ПКМ тоже удаляет." }
                }
            }

            // ---------------- OPACITY ----------------
            Column {
                id: secOpacity
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "ПРОЗРАЧНОСТЬ"; key: "opacity" }

                Card {
                    Cols {
                        LSlider {
                            label: "МИН. ЗНАЧЕНИЕ"
                            from: 10; to: 50; step: 10; unit: "%"
                            value: page.val("opacityMin")
                            onMoved: v => page.set("opacityMin", v)
                        }
                        LSlider {
                            label: "ШАГ"
                            from: 5; to: 25; step: 5; unit: "%"
                            value: page.val("opacityStep")
                            onMoved: v => page.set("opacityStep", v)
                        }
                    }
                    Note { text: "Запускает скрипт прозрачности с выбранным процентом. Путь к скрипту: opacityScript в state/launcher-state.json." }
                }
            }
        }
    }

    Component.onCompleted: {
        stateDirProcess.running = true
        loadSettings()
    }
}
