import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell

Item {
    id: root

    property var entry: null
    property bool isCurrent: false
    property real baseHeight: 64
    property real scaleFactor: 1.5
    property int outlineWidth: 7              // white outline width (selected row only), px
    property int greenOutlineWidth: 3         // permanent green outline width, px
    property color outlineColor: "white"
    property color accentColor: "#2fae4e"
    property color barColor: "#f3f7f3"
    property color textColor: "#17331f"       // dark title, on the white half
    property color descColor: "#f3f7f3"       // light description, on the green half
    property real shearFactor: 0.18
    property real iconScale: 0.8              // icon box height as a fraction of the bar height
    property real iconImageScale: 1.0         // picture size relative to the icon box (above 1 = zoom in)
    property real iconOffsetX: 0              // shift the picture inside the box: negative = left
    property real iconOffsetY: 0              // negative = up

    // ---- geometry ----
    readonly property real rowScale: isCurrent ? scaleFactor : 1
    readonly property real rowH: Math.round(baseHeight * rowScale)

    readonly property real barH: Math.round(rowH * 0.64)
    readonly property real barY: Math.round((rowH - barH) / 2)
    readonly property real barHalf: Math.round(barH / 2)
    readonly property real barR: 0

    readonly property real iconS: Math.round(barH * iconScale)
    readonly property real iconX: 0
    readonly property real iconY: barY            // icon top sits on the bar's top edge
    readonly property real iconR: 0

    // The icon's left quarter hangs outside the bar
    readonly property real barX: iconX + Math.round(iconS / 4)
    readonly property real barW: root.width - barX - 16

    readonly property real greenReach: greenOutlineWidth
    readonly property real whiteReach: greenOutlineWidth + outlineWidth

    readonly property var barCore: coreOf(barX, barY, barW, barH, barR)
    readonly property var iconCore: coreOf(iconX, iconY, iconS, iconS, iconR)
    readonly property var iconCoreLocal: coreOf(0, 0, iconS, iconS, iconR)

    // DesktopEntry.icon can be a theme name OR an absolute path/URL.
    readonly property string iconUrl: {
        if (!entry || !entry.icon) return "";
        const ic = entry.icon;
        if (ic.startsWith("/")) return "file://" + ic;
        if (ic.startsWith("file://")) return ic;
        return Quickshell.iconPath(ic, true);   // true = "" if the icon can't be found
    }

    // Decode size is fixed (based on the selected size), so icons don't reload on every move.
    readonly property int iconDecodePx: Math.ceil(
        Math.round(baseHeight * scaleFactor * 0.64) * iconScale
        * (1 + shearFactor) * Math.max(iconImageScale, 1) * 2)

    anchors.left: parent.left
    anchors.right: parent.right
    height: rowH

    Behavior on height {
        NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
    }

    // =========================================================
    //  GEOMETRY HELPERS
    // =========================================================

    function fmt(v) {
        return Math.round(v * 100) / 100;
    }

    function coreOf(xL, yT, W, H, r) {
        const k = shearFactor;
        if (r <= 0) {
            return [
                [xL, yT],
                [xL + W, yT],
                [xL + W + k * H, yT + H],
                [xL + k * H, yT + H]
            ];
        }
        const s = Math.sqrt(1 + k * k);
        return [
            [xL + k * r + r * s,           yT + r],
            [xL + W + k * r - r * s,       yT + r],
            [xL + W + k * (H - r) - r * s, yT + H - r],
            [xL + k * (H - r) + r * s,     yT + H - r]
        ];
    }

    // SVG path of the core grown by R; uses straight corners when R <= 0.
    function roundedPath(vs, R) {
        const n = vs.length;
        const nrm = [];
        for (let i = 0; i < n; i++) {
            const a = vs[i];
            const b = vs[(i + 1) % n];
            const dx = b[0] - a[0];
            const dy = b[1] - a[1];
            const len = Math.sqrt(dx * dx + dy * dy);
            nrm.push([dy / len, -dx / len]);      // outward normal
        }

        if (R <= 0) {
            let d = "";
            for (let i = 0; i < n; i++) {
                const v = vs[i];
                const nin = nrm[(i + n - 1) % n];
                const nout = nrm[i];
                const px = (v[0] + nin[0] * 0 + nout[0] * 0);
                const py = (v[1] + nin[1] * 0 + nout[1] * 0);
                d += (i === 0 ? "M " : "L ") + fmt(px) + " " + fmt(py) + " ";
            }
            return d + "Z";
        }

        let d = "";
        for (let i = 0; i < n; i++) {
            const v = vs[i];
            const nin = nrm[(i + n - 1) % n];
            const nout = nrm[i];
            d += (i === 0 ? "M " : "L ")
                + fmt(v[0] + R * nin[0]) + " " + fmt(v[1] + R * nin[1]) + " ";
            d += "A " + fmt(R) + " " + fmt(R) + " 0 0 1 "
                + fmt(v[0] + R * nout[0]) + " " + fmt(v[1] + R * nout[1]) + " ";
        }
        return d + "Z";
    }

    // Top part of the bar (above the split line), sharp when r <= 0.
    function topHalfPath(xL, yT, W, H, r, split) {
        const k = shearFactor;
        if (r <= 0) {
            return "M " + fmt(xL) + " " + fmt(yT)
                + " L " + fmt(xL + W) + " " + fmt(yT)
                + " L " + fmt(xL + W + k * split) + " " + fmt(yT + split)
                + " L " + fmt(xL + k * split) + " " + fmt(yT + split)
                + " Z";
        }

        const s = Math.sqrt(1 + k * k);
        const c = coreOf(xL, yT, W, H, r);
        const tl = c[0];
        const tr = c[1];
        return "M " + fmt(tl[0] - r / s) + " " + fmt(tl[1] + r * k / s)
            + " A " + fmt(r) + " " + fmt(r) + " 0 0 1 " + fmt(tl[0]) + " " + fmt(tl[1] - r)
            + " L " + fmt(tr[0]) + " " + fmt(tr[1] - r)
            + " A " + fmt(r) + " " + fmt(r) + " 0 0 1 " + fmt(tr[0] + r / s) + " " + fmt(tr[1] - r * k / s)
            + " L " + fmt(xL + W + k * split) + " " + fmt(yT + split)
            + " L " + fmt(xL + k * split) + " " + fmt(yT + split)
            + " Z";
    }

    // =========================================================
    //  OUTLINES + BAR
    // =========================================================

    Shape {
        id: shapes
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.isCurrent ? root.outlineColor : "transparent"
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg { path: root.roundedPath(root.barCore, root.barR + root.whiteReach) }
        }

        ShapePath {
            fillColor: root.isCurrent ? root.outlineColor : "transparent"
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg { path: root.roundedPath(root.iconCore, root.iconR + root.whiteReach) }
        }

        ShapePath {
            fillColor: root.accentColor
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg { path: root.roundedPath(root.barCore, root.barR + root.greenReach) }
        }

        ShapePath {
            fillColor: root.accentColor
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg { path: root.roundedPath(root.iconCore, root.iconR + root.greenReach) }
        }

        ShapePath {
            fillColor: root.accentColor
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg { path: root.roundedPath(root.barCore, root.barR) }
        }

        ShapePath {
            fillColor: root.barColor
            strokeColor: "transparent"
            strokeWidth: -1
            PathSvg {
                path: root.topHalfPath(root.barX, root.barY, root.barW, root.barH,
                                       root.barR, root.barHalf)
            }
        }
    }

    // =========================================================
    //  ICON: upright picture, masked to the sharp slanted box
    // =========================================================

    Item {
        id: iconStage
        x: root.iconX
        y: root.iconY
        width: Math.ceil(root.iconS * (1 + root.shearFactor)) + 1
        height: root.iconS

        Item {
            id: iconMask
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "white"
                    strokeColor: "transparent"
                    strokeWidth: -1
                    PathSvg { path: root.roundedPath(root.iconCoreLocal, root.iconR) }
                }
            }
        }

        Item {
            id: iconSource
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Rectangle {
                anchors.fill: parent
                color: "white"
            }

            Image {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.iconOffsetX
                anchors.verticalCenterOffset: root.iconOffsetY
                width: parent.width * root.iconImageScale
                height: parent.height * root.iconImageScale
                visible: root.iconUrl !== ""
                source: root.iconUrl
                sourceSize: Qt.size(root.iconDecodePx, root.iconDecodePx)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
            }

            Canvas {
                anchors.centerIn: parent
                width: root.iconS * 0.6
                height: root.iconS * 0.6
                visible: root.iconUrl === ""
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = "#9db6a6";
                    ctx.lineWidth = Math.max(width * 0.07, 1.5);
                    ctx.strokeRect(1, 1, width - 2, height - 2);
                    ctx.beginPath();
                    ctx.arc(width * 0.32, height * 0.32, width * 0.1, 0, Math.PI * 2);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.moveTo(width * 0.12, height * 0.78);
                    ctx.lineTo(width * 0.4, height * 0.46);
                    ctx.lineTo(width * 0.58, height * 0.64);
                    ctx.lineTo(width * 0.88, height * 0.3);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.moveTo(width * 0.08, height * 0.08);
                    ctx.lineTo(width * 0.92, height * 0.92);
                    ctx.stroke();
                }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: iconSource
            maskEnabled: true
            maskSource: iconMask
        }
    }

    // =========================================================
    //  TEXT
    // =========================================================

    Text {
        x: root.iconX + root.iconS + root.shearFactor * root.barHalf * 0.9 + 14
        y: root.barY
        width: Math.max(0, root.barX + root.barW - x - 24)
        height: root.barHalf
        verticalAlignment: Text.AlignVCenter
        text: root.entry ? root.entry.name : ""
        color: root.textColor
        font.pixelSize: Math.round(root.rowH * 0.2)
        font.bold: true
        elide: Text.ElideRight
    }

    Text {
        x: root.iconX + root.iconS + root.shearFactor * root.iconS + 14
        y: root.barY + root.barHalf
        width: Math.max(0, root.barX + root.barW + root.shearFactor * root.barH * 0.6 - x - 24)
        height: root.barH - root.barHalf
        verticalAlignment: Text.AlignVCenter
        text: (root.entry && root.entry.comment) ? root.entry.comment : ""
        color: root.descColor
        font.pixelSize: Math.round(root.rowH * 0.14)
        elide: Text.ElideRight
    }
}
