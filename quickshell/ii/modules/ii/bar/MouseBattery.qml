// Custom widget (not part of upstream illogical-impulse): shows the battery of Logitech
// wireless mice (hid-logitech-hidpp). Reads /sys/class/power_supply/hidpp_battery_* directly
// because UPower drops the device while it charges (the driver reports ONLINE=0 then).
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

MouseArea {
    id: root
    property var mice: [] // [{ model, status, capacity }]
    property bool refreshPending: false
    readonly property bool anyCharging: mice.some(m => isCharging(m))

    visible: mice.length > 0
    implicitWidth: row.implicitWidth
    implicitHeight: Appearance.sizes.barHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    function isCharging(m) { return m.status === "Charging"; }
    function isFull(m) { return m.status === "Full"; }
    function isLow(m) { return m.capacity <= 20 && !isCharging(m) && !isFull(m); }

    Process {
        id: reader
        command: ["sh", Quickshell.shellPath("scripts/mouse-battery.sh")]
        onExited: {
            if (root.refreshPending) {
                root.refreshPending = false;
                eventRefresh.restart();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.mice = text.split("\n").filter(l => l.length > 0).map(l => {
                    const [model, status, capacity] = l.split("\t");
                    return { model: model, status: status, capacity: parseInt(capacity) };
                }).filter(m => !isNaN(m.capacity));
            }
        }
    }

    // Listen for battery changes rather than increasing the Solaar polling rate.
    Process {
        id: batteryMonitor
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--kernel", "--subsystem-match=power_supply"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("/power_supply/hidpp_battery_"))
                    eventRefresh.restart();
            }
        }
    }

    Timer {
        id: eventRefresh
        interval: 250
        onTriggered: {
            if (reader.running) {
                root.refreshPending = true;
            } else {
                reader.running = true;
                fallbackPoll.restart();
            }
        }
    }

    Timer {
        id: fallbackPoll
        interval: root.anyCharging ? 10000 : 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!batteryMonitor.running) batteryMonitor.running = true;
            if (!reader.running) reader.running = true;
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: root.mice

            RowLayout {
                required property var modelData
                readonly property color fg: root.isLow(modelData) ? Appearance.m3colors.m3error : Appearance.colors.colOnSurfaceVariant
                spacing: 2

                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    text: "mouse"
                    fill: 1
                    iconSize: Appearance.font.pixelSize.larger
                    color: parent.fg
                }
                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.leftMargin: -3
                    visible: root.isCharging(modelData)
                    text: "bolt"
                    fill: 1
                    iconSize: Appearance.font.pixelSize.smaller
                    color: parent.fg
                }
                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    text: `${modelData.capacity}%`
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: parent.fg
                }
            }
        }
    }

    StyledPopup {
        hoverTarget: root

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4

            StyledPopupHeaderRow {
                icon: "mouse"
                label: root.mice.length > 1 ? Translation.tr("Mice") : Translation.tr("Mouse")
            }

            Repeater {
                model: root.mice

                StyledPopupValueRow {
                    required property var modelData
                    icon: root.isCharging(modelData) ? "battery_charging_full" : (root.isLow(modelData) ? "battery_alert" : "battery_android_full")
                    label: `Logitech ${modelData.model}`
                    value: root.isFull(modelData) ? Translation.tr("Full")
                         : (root.isCharging(modelData) ? `${modelData.capacity}% · ${Translation.tr("charging")}` : `${modelData.capacity}%`)
                }
            }
        }
    }
}
