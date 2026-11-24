pragma ComponentBehavior: Bound
import QtQuick
import "../"

StyledOverlayWidget {
    id: root
    fact: notes.saveState === "saving" ? "Saving..."
        : notes.saveState === "saved" ? "Saved"
        : notes.saveState === "failed" ? "Couldn't save" : ""
    factColor: notes.saveState === "failed" ? OverlayLook.colError : OverlayLook.colFaint

    contentItem: NotesContent {
        id: notes
        anchors.fill: parent
    }
}
