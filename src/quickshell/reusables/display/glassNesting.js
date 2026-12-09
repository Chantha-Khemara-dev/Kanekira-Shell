.pragma library

// Find the desktop-widget host (Widget.qml / WidgetProxy.qml) above an item:
// roots that carry a per-widget Liquid Glass override. Panels have none, so
// they keep following the global theme.
function findWidgetLiquidHost(item) {
    let a = item ? item.parent : null;
    let depth = 0;
    let last = a;
    while (a && depth < 64) {
        if (a.isWidgetLiquidHost === true) return a;
        last = a;
        a = a.parent;
        depth++;
    }
    // Desktop hosts are PanelWindows: the visual parent chain stops at the
    // window's contentItem and never reaches the Window object, so fall back
    // to the item's window (preview hosts are Items and are found above).
    let win = (last && last.window) ? last.window : (item ? item.window : null);
    if (win && win.isWidgetLiquidHost === true) return win;
    return null;
}

function nestLevel(item, stopAt, countBackdrops) {
    let count = 0;
    let a = item.parent;
    let depth = 0;
    while (a && a !== stopAt && depth < 48) {
        const kids = a.children;
        if (kids) {
            for (let i = 0; i < kids.length; i++) {
                const k = kids[i];
                if (k && k !== item && ((countBackdrops && k.isGlassBackdrop === true && k.standalone !== true) || (k.isGlassFill === true && k.allowed === true) || (k.item && k.item !== item && k.item.isGlassFill === true && k.item.allowed === true))) {
                    count++;
                    break;
                }
            }
        }
        a = a.parent;
        depth++;
    }
    return count;
}
