#!/bin/sh
for d in /sys/class/power_supply/hidpp_battery_*; do
    [ -r "$d/capacity" ] || continue
    model=$(cat "$d/model_name") || continue
    status=$(cat "$d/status") || continue
    capacity=$(cat "$d/capacity") || continue

    serial=$(tr -d ':-' 2>/dev/null < "$d/serial_number")
    printf '%s\t%s\t%s\t%s\n' "$model" "$status" "$capacity" "$serial"
# USB and receiver entries may have different serials. Show one per model.
done | awk -F '\t' '
    {
        rank = ($2 == "Charging" || $2 == "Full") ? 2 : ($2 == "Discharging")
        if (!($1 in best)) models[++n] = $1
        if (!($1 in best) || rank > best[$1]) {
            best[$1] = rank
            row[$1] = $0
        }
    }
    END { for (i = 1; i <= n; i++) print row[models[i]] }
' | while IFS="$(printf '\t')" read -r model status capacity serial; do
    # The receiver can cache both status and capacity across cable changes.
    if [ -n "$serial" ]; then
        live=$(LC_ALL=C timeout -k 1s 8s solaar show "$serial" 2>/dev/null |
            awk -F, '
                /^ *Battery: [0-9]+%([ ,]|$)/ {
                    sub(/^ *Battery: /, "", $1)
                    if ($1+0 > 100) next
                    state = tolower($2)
                    sub(/^ *(batterystatus[.])?/, "", state)
                    sub(/[. ]+$/, "", state)
                    if (state == "discharging") mode = "Discharging"
                    else if (state == "full") mode = "Full"
                    else if (state ~ /^(recharging|charging|almost[ _]full|slow[ _]recharge)$/) mode = "Charging"
                    else if (state == "offline") next
                    else mode = ""
                    result = ($1+0) ":" mode
                }
                END { print result }')
        if [ -n "$live" ]; then
            capacity=${live%:*}
            mode=${live#*:}
            status=${mode:-$status}
        fi
    fi
    printf '%s\t%s\t%s\n' "$model" "$status" "$capacity"
done
