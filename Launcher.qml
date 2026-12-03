import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    // ============================================================
    //  CONFIGURATION
    // ============================================================
    property real highlightScale: 1.5        // selected row size multiplier
    property int outlineWidth: 7             // white outline width on the selected row, px
    property int greenOutlineWidth: 5        // permanent green outline width, px
    property int rowsAboveSelected: 2        // full rows shown above the selected row
    property int rowsBelowSelected: 3        // full rows shown below the selected row
    property real partialRowFraction: 0.4    // how much of the row at the top edge shows
    property int leftGap: 16                 // gap between the panel and the left screen edge, px
    property real panelWidth: 640
    property real shearFactor: 0.18          // slant of the green bars (0 = none)
    property color accentColor: "#2fae4e"
    property color barColor: "#f3f7f3"
    property color textColor: "#17331f"      // title, on the white half
    property color descColor: "#f3f7f3"      // description, on the green half
    property string terminalCommand: Quickshell.env("TERMINAL") || "xterm"
    // ============================================================

    // ---- derived geometry ----
    // The visible stack is: partial row + rowsAbove + selected row + rowsBelow.
    // Row height is chosen so that stack fills the panel's height. Whole pixels
    // keep every edge on the pixel grid.
    readonly property real stackUnits: partialRowFraction + rowsAboveSelected + highlightScale + rowsBelowSelected
    readonly property real availableHeight: root.height
    readonly property int itemHeight: Math.max(32, Math.floor(availableHeight / stackUnits))
    readonly property int selectedHeight: Math.round(itemHeight * highlightScale)
    readonly property int partialVisible: Math.round(itemHeight * partialRowFraction)
    readonly property int selectedY: partialVisible + rowsAboveSelected * itemHeight
    readonly property real listHeight: availableHeight
    readonly property int pageSize: Math.max(1, rowsAboveSelected + rowsBelowSelected)

    // Room around the rows for the outlines and the slant of the enlarged row
    readonly property int ringExtent: outlineWidth + greenOutlineWidth
    readonly property int edgePad: ringExtent + 6
    readonly property int overflowRight: Math.ceil(shearFactor * selectedHeight) + ringExtent + 8

    // ---- state ----
    property bool isOpen: false
    property string query: ""
    property var allApps: []
    property var results: []
    property int currentIndex: -1

    // ============================================================
    //  DATA
    // ============================================================

    function readDesktopEntries() {
        const source = DesktopEntries.applications;
        const raw = [];

        if (source.values !== undefined) {
            for (const entry of source.values) raw.push(entry);
        } else {
            for (let i = 0; i < source.count; i++) raw.push(source.get(i));
        }

        console.log("diva-launcher: DesktopEntries returned " + raw.length + " entries");

        const seen = {};
        const apps = [];
        for (const entry of raw) {
            if (!entry || entry.noDisplay) continue;
            const key = entry.id || entry.name;
            if (!key || seen[key]) continue;
            seen[key] = true;
            apps.push(entry);
        }

        apps.sort((a, b) => nameOf(a).localeCompare(nameOf(b)));
        return apps;
    }

    function nameOf(entry) {
        return (entry.name || "").toLowerCase();
    }

    // Lower score = better match. -1 = no match.
    function scoreEntry(entry, q) {
        const name = nameOf(entry);
        if (name === q) return 0;
        if (name.startsWith(q)) return 1;
        for (const w of name.split(/[\s\-_.]+/)) {
            if (w.startsWith(q)) return 2;
        }
        if (name.includes(q)) return 3;

        const generic = (entry.genericName || "").toLowerCase();
        const comment = (entry.comment || "").toLowerCase();
        if (generic.includes(q) || comment.includes(q)) return 4;

        for (const k of (entry.keywords || [])) {
            if (String(k).toLowerCase().includes(q)) return 5;
        }
        return -1;
    }

    function applyFilter() {
        const q = query.trim().toLowerCase();

        if (q.length === 0) {
            results = allApps;
        } else {
            const scored = [];
            for (const app of allApps) {
                const score = scoreEntry(app, q);
                if (score >= 0) scored.push({ app: app, score: score });
            }
            scored.sort((a, b) => {
                if (a.score !== b.score) return a.score - b.score;
                return nameOf(a.app).localeCompare(nameOf(b.app));
            });
            results = scored.map(s => s.app);
        }

        currentIndex = results.length > 0 ? 0 : -1;
        Qt.callLater(updateScroll);
    }

    // ============================================================
    //  SELECTION AND SCROLLING
    // ============================================================

    // Top edge of row i, accounting for the enlarged selected row above it.
    function itemTop(i) {
        let y = 0;
        for (let j = 0; j < i; j++) {
            y += (j === currentIndex) ? selectedHeight : itemHeight;
        }
        return y;
    }

    // Keep the selected row at selectedY. Clamped at the list ends.
    function updateScroll() {
        if (currentIndex < 0) {
            list.contentY = 0;
            return;
        }
        const maxY = Math.max(0, list.contentHeight - list.height);
        const wanted = itemTop(currentIndex) - selectedY;
        list.contentY = Math.round(Math.max(0, Math.min(wanted, maxY)));
    }

    function setIndex(i) {
        if (results.length === 0) return;
        currentIndex = Math.max(0, Math.min(results.length - 1, i));
        updateScroll();
    }

    function moveBy(delta) {
        setIndex(currentIndex + delta);
    }

    // ============================================================
    //  LAUNCHING AND OPEN/CLOSE
    // ============================================================

    function launch(entry) {
        if (!entry) return;

        if (entry.runInTerminal && entry.command.length > 0) {
            Quickshell.execDetached({
                command: [root.terminalCommand, "-e"].concat(entry.command),
                workingDirectory: entry.workingDirectory
            });
        } else {
            entry.execute();
        }
        hide();
    }

    function launchSelected() {
        launch(results[currentIndex]);
    }

    function show() {
        allApps = readDesktopEntries();
        query = "";
        applyFilter();
        isOpen = true;
        Qt.callLater(() => keyScope.forceActiveFocus());
    }

    function hide() {
        isOpen = false;
        query = "";
    }

    function toggle() {
        if (isOpen) hide(); else show();
    }

    // ============================================================
    //  KEYBOARD
    // ============================================================

    function handleKey(event) {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const alt = (event.modifiers & Qt.AltModifier) !== 0;
        const meta = (event.modifiers & Qt.MetaModifier) !== 0;

        if (ctrl) {
            switch (event.key) {
            case Qt.Key_N: moveBy(1); break;
            case Qt.Key_P: moveBy(-1); break;
            case Qt.Key_U:
                query = "";
                applyFilter();
                break;
            default:
                return;
            }
            event.accepted = true;
            return;
        }

        switch (event.key) {
        case Qt.Key_Up:       moveBy(-1); break;
        case Qt.Key_Down:     moveBy(1); break;
        case Qt.Key_PageUp:   moveBy(-pageSize); break;
        case Qt.Key_PageDown: moveBy(pageSize); break;
        case Qt.Key_Home:     setIndex(0); break;
        case Qt.Key_End:      setIndex(results.length - 1); break;

        case Qt.Key_Return:
        case Qt.Key_Enter:
            launchSelected();
            break;

        case Qt.Key_Escape:
            // First Escape clears the filter, second closes the launcher.
            if (query.length > 0) {
                query = "";
                applyFilter();
            } else {
                hide();
            }
            break;

        case Qt.Key_Backspace:
            if (query.length > 0) {
                query = query.slice(0, -1);
                applyFilter();
            }
            break;

        default:
            if (!alt && !meta && event.text.length === 1 && event.text.charCodeAt(0) >= 32) {
                query += event.text;
                applyFilter();
                break;
            }
            return;
        }
        event.accepted = true;
    }

    // ============================================================
    //  WINDOW
    // ============================================================

    anchors {
        top: true
        bottom: true
        left: true
    }

    // Don't reserve screen space, so other windows keep their full size.
    exclusionMode: ExclusionMode.Ignore

    visible: isOpen
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "diva-launcher"
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    implicitWidth: leftGap + panelWidth + overflowRight

    Component.onCompleted: {
        allApps = readDesktopEntries();
        applyFilter();
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.allApps = root.readDesktopEntries();
            root.applyFilter();
        }
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: (event) => root.handleKey(event)

        // No background: rows sit directly on the wallpaper.
        Item {
            id: viewport
            x: root.leftGap - root.edgePad
            y: 0
            width: root.panelWidth + root.edgePad + root.overflowRight
            height: root.listHeight
            clip: true

            ListView {
                id: list
                x: root.edgePad
                y: 0
                width: root.panelWidth
                height: viewport.height
                model: root.results
                interactive: false
                boundsBehavior: Flickable.StopAtBounds

                Behavior on contentY {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                delegate: LauncherItem {
                    entry: modelData
                    isCurrent: index === root.currentIndex
                    baseHeight: root.itemHeight
                    scaleFactor: root.highlightScale
                    outlineWidth: root.outlineWidth
                    greenOutlineWidth: root.greenOutlineWidth
                    accentColor: root.accentColor
                    barColor: root.barColor
                    textColor: root.textColor
                    descColor: root.descColor
                    shearFactor: root.shearFactor
                }
            }

            Text {
                x: root.edgePad
                width: root.panelWidth
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                visible: root.results.length === 0
                text: root.allApps.length === 0 ? "No applications found" : "No matches"
                color: root.accentColor
                font.pixelSize: 16
                font.bold: true
            }
        }
    }
}
