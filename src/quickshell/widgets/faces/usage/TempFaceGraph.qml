import QtQuick
import "../../../reusables"
import "../../../"

// Rendering + metric logic live in UsageFaceGraphBase (selected via
// `type`). This file used to render its own SystemUsageGraph on top of
// the base's, which drew every glyph twice (the base defaulted to CPU).
UsageFaceGraphBase {
    type: "temp"
}
