pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Small preferences that survive restarts, kept in Quickshell's state dir
// (~/.local/state/quickshell/by-shell/<id>/sidebar.json).
Singleton {
    id: settings

    // the two fish behind the clock; off by default, toggled from the masthead (or F)
    property alias mastheadFish: adapter.mastheadFish
    // the two fish along the bottom of the Tasks tab
    property alias tasksFish: adapter.tasksFish
    // which piece the Sea tab shows: school | turtle | ring | specimen | fan
    property alias seaPiece: adapter.seaPiece

    FileView {
        path: Quickshell.statePath("sidebar.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: adapter
            property bool mastheadFish: false
            property bool tasksFish: true
            property string seaPiece: "school"
        }
    }
}
