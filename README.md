# Quickshell Battery Indicators

Three custom battery widgets for the [Illogical Impulse](https://github.com/end-4/dots-hyprland) Quickshell bar on Linux. They display a percentage and charging indicator, highlight low battery, show device details in a tooltip, and hide when no corresponding device is detected.

| Widget | Supported devices | Battery source |
| --- | --- | --- |
| MouseBattery | Logitech HID++ wireless mice | Kernel power supply and Solaar (live readings) |
| HeadsetBattery | HyperX Cloud III S Wireless | Vendor HID reports via Python |
| ControllerBattery | PlayStation DualSense (PS5) and UPower gaming inputs | Kernel power supply and UPower |

Widgets listen for relevant udev events and use periodic polling as a fallback.

## Requirements

- Quickshell with Illogical Impulse's `ii` panel, including its theme, Material Symbols, styled widgets and translation service.
- Linux with the `hid-logitech-hidpp` and `hid-playstation` drivers for the relevant devices.
- Solaar (optional for live mouse readings), UPower, Python 3.8+, udev, POSIX shell, awk and GNU coreutils.

The Python reader uses only the standard library.

## Installation

Run these commands from the repository root. If your Illogical Impulse configuration uses a different directory, set `qs_dir` accordingly.

```sh
qs_dir="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/ii"
mkdir -p "$qs_dir/modules/ii/bar" "$qs_dir/scripts" "$HOME/.local/bin"

install -m 644 quickshell/ii/modules/ii/bar/*.qml "$qs_dir/modules/ii/bar/"
install -m 644 quickshell/ii/scripts/*.sh "$qs_dir/scripts/"
install -m 755 bin/hyperx-battery "$HOME/.local/bin/hyperx-battery"
```

For the HyperX reader, install the udev rule granting the active local user access to the matching HID devices. Reconnect the headset or receiver after reloading the rules.

```sh
sudo install -m 644 udev/70-hyperx-cloud-iii-s.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules
```

Solaar ships its own Logitech udev rules. Install the distribution's Solaar package if live mouse readings are needed.

### Bar integration

In `modules/ii/bar/BarContent.qml`, add the following inside the desired bar group. The original setup places these in the right-center `BarGroup` (after `BatteryIndicator`).

```qml
ControllerBattery {
    Layout.alignment: Qt.AlignVCenter
}

MouseBattery {
    Layout.alignment: Qt.AlignVCenter
}

HeadsetBattery {
    Layout.alignment: Qt.AlignVCenter
}
```

Ensure each component is present only once. Reload Quickshell.

## Run the readers directly

```sh
sh quickshell/ii/scripts/mouse-battery.sh
sh quickshell/ii/scripts/controller-battery.sh
./bin/hyperx-battery
```

The mouse and controller readers print tab-separated rows containing the device name or identifier, battery status and percentage. An empty result means no matching battery was found. The headset reader prints JSON with presence, connection, battery and charging information or an error.

## Attribution

The QML widgets use Illogical Impulse's existing components. The HyperX HID protocol is based on the open-source HyperHeadset project (`src/devices/cloud_iii_s_wireless.rs`).
