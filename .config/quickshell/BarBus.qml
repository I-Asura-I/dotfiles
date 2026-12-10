pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Shared state between the per-edge Bar instances (see Bar.qml).
Singleton {
    id: bus
    property bool visible: true
    property bool dragging: false
    property string hoverEdge: ""
    property var bars: ({})            // "edge:screenName" -> bar window
    property bool batTest: false
    property int batTestPct: 60
    property bool batTestCharging: false
    function startDrag() { endTimer.stop(); safetyTimer.restart(); hoverEdge = ""; dragging = true; }
    function endDrag() { hoverEdge = ""; endTimer.restart(); }
    // keep empty edges alive briefly after a drop so no window is destroyed mid-event
    Timer { id: endTimer; interval: 600; onTriggered: bus.dragging = false }
    Timer { id: safetyTimer; interval: 4000; onTriggered: bus.dragging = false }   // safety net
    // Скриншот: пока он делается, всплывающие окна бара (плеер, устройства, серверы) прячутся,
    // чтобы не попасть в кадр. Скрипты скриншота зовут `qs ipc call capture start` / `stop`.
    property bool capturing: false
    Timer { id: captureSafety; interval: 30000; onTriggered: bus.capturing = false }   // если скрипт не позвал stop
    IpcHandler {
        target: "capture"
        function start(): void { bus.capturing = true; captureSafety.restart() }
        function stop(): void { bus.capturing = false; captureSafety.stop() }
    }
}
