import QtQuick
import "../../../reusables"
import "../../../"

// Rendering + metric logic live in UsageFaceCircleBase (selected via
// `type`). This file used to render its own SystemUsageCircle on top of
// the base's, which drew every glyph twice (the base defaulted to CPU).
UsageFaceCircleBase {
    type: "disk"
}
