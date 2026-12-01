#!/usr/bin/env bash
# Lenovo LOQ / Legion Power Profile Toggle with OSD Notification

current=$(powerprofilesctl get 2>/dev/null || cat /sys/firmware/acpi/platform_profile 2>/dev/null)

case "$current" in
    power-saver|low-power)
        next="balanced"
        icon="power-profile-balanced-symbolic"
        title="Balanced Mode ⚖️"
        desc="តុល្យភាពកម្លាំងម៉ាស៊ីន និងកម្ដៅ (Auto)"
        ;;
    balanced)
        next="performance"
        icon="power-profile-performance-symbolic"
        title="Performance Mode ⚡"
        desc="ដំណើរការកម្រិតខ្លាំងបំផុតសម្រាប់ Gaming"
        ;;
    performance|max-power|*)
        next="power-saver"
        icon="power-profile-power-saver-symbolic"
        title="Quiet / Power Saver 🔋"
        desc="ដំណើរការស្ងាត់ និងសន្សំសំចៃថាមពល"
        ;;
esac

powerprofilesctl set "$next" 2>/dev/null

notify-send -a "Lenovo LOQ" \
            -i "$icon" \
            -r 9988 \
            -t 2000 \
            -u normal \
            "$title" \
            "$desc"
