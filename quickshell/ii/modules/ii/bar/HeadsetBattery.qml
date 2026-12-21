// Custom widget (not part of upstream illogical-impulse): shows the battery of a
// HyperX Cloud III S Wireless headset. Reads it with ~/.local/bin/hyperx-battery,
// which talks to the headset's HID interface. Hidden when the headset is off or unplugged.
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

MouseArea {
    id: root
    property var info: ({})
    property bool refreshPending: false
    readonly property bool connected: info.connected === true && typeof info.battery === "number"
    readonly property bool charging: info.charging === "charging"
    readonly property bool full: info.charging === "full"
    readonly property bool low: connected && info.battery <= 20 && !charging && !full
    readonly property color fg: low ? Appearance.m3colors.m3error : Appearance.colors.colOnSurfaceVariant

    visible: connected
    implicitWidth: row.implicitWidth
    implicitHeight: Appearance.sizes.barHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    Process {
        id: reader
        command: [Quickshell.env("HOME") + "/.local/bin/hyperx-battery"]
        onExited: {
            if (root.refreshPending) {
                root.refreshPending = false;
                eventRefresh.restart();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.info = JSON.parse(text);
                } catch (e) {
                    root.info = {};
                }
            }
        }
    }

    // Refresh when the HyperX HID interface appears or disappears.
    Process {
        id: headsetMonitor
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--kernel", "--subsystem-match=hidraw"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (/\/0003:03F0:(02CC|06BE)\./i.test(line))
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
        // Wireless battery and power state changes may not produce kernel events.
        interval: root.charging ? 10000 : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!headsetMonitor.running) headsetMonitor.running = true;
            if (!reader.running) reader.running = true;
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 2

        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            text: "headphones"
            fill: 1
            iconSize: Appearance.font.pixelSize.larger
            color: root.fg
        }
        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: -3
            visible: root.charging
            text: "bolt"
            fill: 1
            iconSize: Appearance.font.pixelSize.smaller
            color: root.fg
        }
        StyledText {
            Layout.alignment: Qt.AlignVCenter
            text: `${root.info.battery ?? 0}%`
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.fg
        }
    }

    StyledPopup {
        hoverTarget: root

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4

            StyledPopupHeaderRow {
                icon: "headphones"
                label: root.info.name ?? Translation.tr("Headset")
            }
            StyledPopupValueRow {
                icon: root.charging ? "battery_charging_full" : (root.low ? "battery_alert" : "battery_android_full")
                label: Translation.tr("Battery:")
                value: root.full ? Translation.tr("Full") : (root.charging ? `${root.info.battery}% · ${Translation.tr("charging")}` : `${root.info.battery}%`)
            }
        }
    }
}
