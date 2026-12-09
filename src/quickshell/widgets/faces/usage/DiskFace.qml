import QtQuick
import "../../../reusables"
import "../../../"

// Rendering + metric logic live in UsageFaceBase (selected via `type`).
// This file used to render its own SystemUsageCard on top of the base's,
// which drew every glyph twice (the base defaulted to the CPU metric).
UsageFaceBase {
    type: "disk"
}
