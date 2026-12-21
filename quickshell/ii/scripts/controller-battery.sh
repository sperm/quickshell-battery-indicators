#!/bin/sh
for d in /sys/class/power_supply/ps-controller-battery-*; do
    [ -r "$d/capacity" ] || continue
    read -r capacity < "$d/capacity" || continue
    read -r status < "$d/status" || continue
    printf '%s\t%s\t%s\n' "${d##*/}" "$status" "$capacity"
done
