// Custom widget (not part of upstream illogical-impulse): shows the battery of
// connected game controllers via kernel battery events and UPower.
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

MouseArea {
    id: root
    property var playstationControllers: []
    readonly property var upowerControllers: UPower.devices.values.filter(d => d.type === UPowerDeviceType.GamingInput && d.isPresent)
    readonly property var controllers: playstationControllers.map(d => ({
        model: upowerControllers.find(u => u.nativePath.split("/").pop() === d.path)?.model || "PlayStation Controller",
        percentage: d.percentage,
        state: d.state
    })).concat(upowerControllers.filter(d => !d.nativePath.includes("ps-controller-battery-")))
    property bool refreshPending: false
    onUpowerControllersChanged: eventRefresh.restart()
    readonly property real lowThreshold: 0.2

    visible: controllers.length > 0
    implicitWidth: row.implicitWidth
    implicitHeight: Appearance.sizes.barHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    function isCharging(d) {
        return d.state === UPowerDeviceState.Charging || d.state === UPowerDeviceState.PendingCharge;
    }
    function isLow(d) {
        return d.percentage <= root.lowThreshold && !isCharging(d);
    }

    Process {
        id: reader
        command: ["sh", Quickshell.shellPath("scripts/controller-battery.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                root.playstationControllers = text.trim().split("\n").filter(line => line.length > 0).map(line => {
                    const [path, status, capacity] = line.split("\t");
                    const states = {
                        "Charging": UPowerDeviceState.Charging,
                        "Discharging": UPowerDeviceState.Discharging,
                        "Full": UPowerDeviceState.FullyCharged
                    };
                    return { path: path, percentage: Number(capacity) / 100, state: states[status] ?? UPowerDeviceState.Unknown };
                }).filter(d => Number.isFinite(d.percentage));
            }
        }
        onExited: {
            if (root.refreshPending) {
                root.refreshPending = false;
                eventRefresh.restart();
            }
        }
    }

    Process {
        id: controllerMonitor
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--kernel", "--subsystem-match=power_supply"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("/power_supply/ps-controller-battery-"))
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
        interval: root.playstationControllers.some(d => root.isCharging(d)) ? 10000 : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!controllerMonitor.running) controllerMonitor.running = true;
            if (!reader.running) reader.running = true;
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: root.controllers

            RowLayout {
                required property var modelData
                readonly property color fg: root.isLow(modelData) ? Appearance.m3colors.m3error : Appearance.colors.colOnSurfaceVariant
                spacing: 2

                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    text: "sports_esports"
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
                    text: `${Math.round(modelData.percentage * 100)}%`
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
                icon: "sports_esports"
                label: root.controllers.length > 1 ? Translation.tr("Controllers") : Translation.tr("Controller")
            }

            Repeater {
                model: root.controllers

                StyledPopupValueRow {
                    required property var modelData
                    icon: root.isCharging(modelData) ? "battery_charging_full" : (root.isLow(modelData) ? "battery_alert" : "battery_android_full")
                    label: modelData.model || Translation.tr("Controller")
                    value: {
                        const pct = `${Math.round(modelData.percentage * 100)}%`;
                        if (modelData.state === UPowerDeviceState.FullyCharged) return Translation.tr("Full");
                        return root.isCharging(modelData) ? `${pct} · ${Translation.tr("charging")}` : pct;
                    }
                }
            }
        }
    }
}
