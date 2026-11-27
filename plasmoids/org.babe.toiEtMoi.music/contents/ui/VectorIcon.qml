import QtQuick

Item {
    id: iconRoot
    width: 20
    height: 20

    property string name: "heart"
    property color color: "#FAF5F7"
    property real strokeWidth: 1.75

    onNameChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onStrokeWidthChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        renderTarget: Canvas.Image

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;

            var s = Math.min(width, height) / 24.0;
            ctx.save();
            ctx.translate((width - 24 * s) / 2.0, (height - 24 * s) / 2.0);
            ctx.scale(s, s);

            ctx.strokeStyle = iconRoot.color.toString();
            ctx.fillStyle = iconRoot.color.toString();
            ctx.lineWidth = iconRoot.strokeWidth;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            var n = iconRoot.name;

            if (n === "heart") {
                ctx.beginPath();
                ctx.moveTo(12, 20.2);
                ctx.bezierCurveTo(12, 20.2, 3.5, 14.6, 3.5, 8.8);
                ctx.bezierCurveTo(3.5, 5.9, 5.8, 3.8, 8.5, 3.8);
                ctx.bezierCurveTo(10.2, 3.8, 11.4, 4.7, 12, 5.8);
                ctx.bezierCurveTo(12.6, 4.7, 13.8, 3.8, 15.5, 3.8);
                ctx.bezierCurveTo(18.2, 3.8, 20.5, 5.9, 20.5, 8.8);
                ctx.bezierCurveTo(20.5, 14.6, 12, 20.2, 12, 20.2);
                ctx.stroke();
            } else if (n === "globe") {
                ctx.beginPath();
                ctx.arc(12, 12, 8.5, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(3.7, 12);
                ctx.lineTo(20.3, 12);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(12, 3.5);
                ctx.bezierCurveTo(12, 3.5, 15.8, 7.3, 15.8, 12);
                ctx.bezierCurveTo(15.8, 16.7, 12, 20.5, 12, 20.5);
                ctx.bezierCurveTo(12, 20.5, 8.2, 16.7, 8.2, 12);
                ctx.bezierCurveTo(8.2, 7.3, 12, 3.5, 12, 3.5);
                ctx.stroke();
            } else if (n === "folder") {
                ctx.beginPath();
                ctx.moveTo(3.5, 7.2);
                ctx.arcTo(3.5, 5.2, 5.5, 5.2, 2);
                ctx.lineTo(9.4, 5.2);
                ctx.lineTo(11.4, 7.6);
                ctx.lineTo(18.5, 7.6);
                ctx.arcTo(20.5, 7.6, 20.5, 9.6, 2);
                ctx.lineTo(20.5, 17.2);
                ctx.arcTo(20.5, 19.2, 18.5, 19.2, 2);
                ctx.lineTo(5.5, 19.2);
                ctx.arcTo(3.5, 19.2, 3.5, 17.2, 2);
                ctx.closePath();
                ctx.stroke();
            } else if (n === "terminal") {
                ctx.beginPath();
                ctx.roundedRect(3.5, 4.5, 17, 15, 3.2, 3.2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(7.5, 9.3);
                ctx.lineTo(10.6, 12);
                ctx.lineTo(7.5, 14.7);
                ctx.moveTo(12.2, 15);
                ctx.lineTo(16.2, 15);
                ctx.stroke();
            } else if (n === "music") {
                ctx.beginPath();
                ctx.moveTo(9, 17.2);
                ctx.lineTo(9, 6.5);
                ctx.lineTo(19, 4.8);
                ctx.lineTo(19, 15.5);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(6.8, 17.3, 2.2, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(16.8, 15.6, 2.2, 0, Math.PI * 2);
                ctx.stroke();
            } else if (n === "image") {
                ctx.beginPath();
                ctx.roundedRect(3.5, 4.8, 17, 14.4, 2.8, 2.8);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(8.8, 9.5, 1.5, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(4.2, 17.4);
                ctx.lineTo(9.5, 12.6);
                ctx.lineTo(13.2, 15.8);
                ctx.lineTo(16.2, 13.2);
                ctx.lineTo(20.0, 17.2);
                ctx.stroke();
            } else if (n === "sliders") {
                ctx.beginPath();
                ctx.moveTo(6.5, 4.5); ctx.lineTo(6.5, 8.2);
                ctx.moveTo(6.5, 12.2); ctx.lineTo(6.5, 19.5);
                ctx.moveTo(12, 4.5); ctx.lineTo(12, 13.0);
                ctx.moveTo(12, 17.0); ctx.lineTo(12, 19.5);
                ctx.moveTo(17.5, 4.5); ctx.lineTo(17.5, 7.2);
                ctx.moveTo(17.5, 11.2); ctx.lineTo(17.5, 19.5);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(6.5, 10.2, 2.0, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(12, 15.0, 2.0, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(17.5, 9.2, 2.0, 0, Math.PI * 2);
                ctx.stroke();
            } else if (n === "search") {
                ctx.beginPath();
                ctx.arc(10.8, 10.8, 6.2, 0, Math.PI * 2);
                ctx.moveTo(15.4, 15.4);
                ctx.lineTo(20.0, 20.0);
                ctx.stroke();
            } else if (n === "chevron-right") {
                ctx.beginPath();
                ctx.moveTo(9.5, 6.5);
                ctx.lineTo(15.0, 12.0);
                ctx.lineTo(9.5, 17.5);
                ctx.stroke();
            } else if (n === "chevron-up") {
                ctx.beginPath();
                ctx.moveTo(6.8, 14.5);
                ctx.lineTo(12.0, 9.3);
                ctx.lineTo(17.2, 14.5);
                ctx.stroke();
            } else if (n === "lock") {
                ctx.beginPath();
                ctx.roundedRect(5.5, 10.8, 13, 9.2, 2.4, 2.4);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(8.2, 10.8);
                ctx.lineTo(8.2, 7.8);
                ctx.arc(12, 7.8, 3.8, Math.PI, 0, false);
                ctx.lineTo(15.8, 10.8);
                ctx.stroke();
            } else if (n === "moon") {
                ctx.beginPath();
                ctx.arc(12.8, 12, 7.2, 0.65, Math.PI * 1.42, false);
                ctx.quadraticCurveTo(10.5, 12.5, 16.5, 16.2);
                ctx.closePath();
                ctx.stroke();
            } else if (n === "power") {
                ctx.beginPath();
                ctx.moveTo(12, 4.2);
                ctx.lineTo(12, 11.5);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(12, 12.6, 6.8, -Math.PI * 0.32, Math.PI * 1.32, false);
                ctx.stroke();
            } else if (n === "play") {
                ctx.beginPath();
                ctx.moveTo(9.2, 7.0);
                ctx.lineTo(17.2, 12.0);
                ctx.lineTo(9.2, 17.0);
                ctx.closePath();
                ctx.stroke();
            } else if (n === "pause") {
                ctx.beginPath();
                ctx.moveTo(9.5, 7.2); ctx.lineTo(9.5, 16.8);
                ctx.moveTo(14.5, 7.2); ctx.lineTo(14.5, 16.8);
                ctx.stroke();
            } else if (n === "bell") {
                ctx.beginPath();
                ctx.moveTo(6.0, 16.5);
                ctx.lineTo(18.0, 16.5);
                ctx.lineTo(16.6, 14.2);
                ctx.lineTo(16.6, 10.2);
                ctx.arc(12, 10.2, 4.6, 0, Math.PI, true);
                ctx.lineTo(7.4, 14.2);
                ctx.closePath();
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(12, 18.0, 1.6, 0, Math.PI);
                ctx.stroke();
            } else if (n === "wifi") {
                ctx.beginPath();
                ctx.arc(12, 17.5, 8.8, -Math.PI * 0.78, -Math.PI * 0.22);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(12, 17.5, 5.6, -Math.PI * 0.76, -Math.PI * 0.24);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(12, 17.5, 1.3, 0, Math.PI * 2);
                ctx.fill();
            } else if (n === "volume") {
                ctx.beginPath();
                ctx.moveTo(5.0, 9.8);
                ctx.lineTo(8.4, 9.8);
                ctx.lineTo(12.8, 6.2);
                ctx.lineTo(12.8, 17.8);
                ctx.lineTo(8.4, 14.2);
                ctx.lineTo(5.0, 14.2);
                ctx.closePath();
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(14.2, 12, 3.0, -0.8, 0.8);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(14.6, 12, 5.6, -0.8, 0.8);
                ctx.stroke();
            } else if (n === "volume-muted") {
                ctx.beginPath();
                ctx.moveTo(5.0, 9.8);
                ctx.lineTo(8.4, 9.8);
                ctx.lineTo(12.8, 6.2);
                ctx.lineTo(12.8, 17.8);
                ctx.lineTo(8.4, 14.2);
                ctx.lineTo(5.0, 14.2);
                ctx.closePath();
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(15.8, 9.8); ctx.lineTo(19.8, 14.2);
                ctx.moveTo(19.8, 9.8); ctx.lineTo(15.8, 14.2);
                ctx.stroke();
            } else if (n === "battery") {
                ctx.beginPath();
                ctx.roundedRect(3.2, 7.4, 15.6, 9.2, 2.2, 2.2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(20.6, 10.2);
                ctx.lineTo(20.6, 13.8);
                ctx.stroke();
                ctx.fillRect(5.6, 9.8, 2.4, 4.4);
                ctx.fillRect(9.2, 9.8, 2.4, 4.4);
                ctx.fillRect(12.8, 9.8, 2.4, 4.4);
            } else if (n === "monitor") {
                ctx.beginPath();
                ctx.roundedRect(3.8, 5.2, 16.4, 11.2, 2.2, 2.2);
                ctx.moveTo(9.0, 19.2);
                ctx.lineTo(15.0, 19.2);
                ctx.moveTo(12.0, 16.4);
                ctx.lineTo(12.0, 19.2);
                ctx.stroke();
            } else if (n === "close") {
                ctx.beginPath();
                ctx.moveTo(7.2, 7.2); ctx.lineTo(16.8, 16.8);
                ctx.moveTo(16.8, 7.2); ctx.lineTo(7.2, 16.8);
                ctx.stroke();
            }

            ctx.restore();
        }
    }
}
