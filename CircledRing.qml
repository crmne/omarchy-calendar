import QtQuick

// HEY's brush circle: one loop drawn past its own start, with a flicked
// tail where the pen landed, painted as short segments so the stroke can
// swell and taper the way a hand's does. The caller sizes it and passes
// the calendar's color; text inside it takes `z: -1` to draw over it.
Canvas {
  id: ring

  property color strokeColor: "black"

  antialiasing: true
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onStrokeColorChanged: requestPaint()

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.lineCap = "round"
    ctx.lineJoin = "round"
    ctx.strokeStyle = ring.strokeColor
    ctx.globalAlpha = 0.95

    var base = Math.max(2.4, Math.min(3.6, Math.min(width, height) * 0.06))
    var rx = Math.max(4, width / 2 - base - 1.5)
    var ry = Math.max(3, height / 2 - base - 1.5)

    ctx.save()
    ctx.translate(width / 2, height / 2)
    ctx.rotate(-0.045)

    // The top of the loop, a little left of centre: the pen lands
    // moving right along it, sweeps clockwise, and crosses itself
    // there on the way past the start, ending thin along the top.
    var start = -Math.PI / 2 - 0.35
    var sweep = Math.PI * 2 + 0.95

    // A point on the loop at angle a, radius wobbling as a hand's does
    // and spiralling a little inward once past the start, so the
    // overshoot sits inside the first pass at the top instead of
    // retracing it.
    function pt(a) {
      var w = 1 + 0.025 * Math.sin(2 * a + 1.3) + 0.015 * Math.sin(3 * a + 0.4)
      var past = a - (start + Math.PI * 2)
      if (past > 0) w *= 1 - 0.16 * past / (sweep - Math.PI * 2)
      return [Math.cos(a) * rx * w, Math.sin(a) * ry * w]
    }
    // Short strokes from a0 to a1, each at base * scale(t, a).
    function strokeSpan(a0, a1, steps, scale) {
      var prev = pt(a0)
      for (var i = 1; i <= steps; i++) {
        var a = a0 + (a1 - a0) * i / steps
        var p = pt(a)
        ctx.lineWidth = Math.max(0.4, base * scale(i / steps, a))
        ctx.beginPath()
        ctx.moveTo(prev[0], prev[1])
        ctx.lineTo(p[0], p[1])
        ctx.stroke()
        prev = p
      }
    }

    // The flick where it landed: backwards from the start and
    // straightening away from the loop along its tangent, tapering
    // to a point, so it sticks out at the top like a pen landing.
    var flickLen = base * 2 + width * 0.05
    var flickA0 = start - 0.55
    var flickPrev = null
    for (var f = 0; f <= 8; f++) {
      var ft = f / 8
      var fp = pt(flickA0 + (start - flickA0) * ft)
      var ext = Math.pow(1 - ft, 1.5) * flickLen
      var point = [fp[0] - ext * 0.92, fp[1] - ext * 0.39]
      if (flickPrev !== null) {
        ctx.lineWidth = Math.max(0.4, base * (0.15 + 0.65 * ft))
        ctx.beginPath()
        ctx.moveTo(flickPrev[0], flickPrev[1])
        ctx.lineTo(point[0], point[1])
        ctx.stroke()
      }
      flickPrev = point
    }

    // The loop itself: pressed thick at the bottom and left, thin at
    // the top, and thinner again through the overshoot at the end.
    strokeSpan(start, start + sweep, 72, function(t, a) {
      var pressure = 0.85 + 0.25 * Math.sin(a - 0.5)
      var pastStart = a - (start + Math.PI * 2)
      if (pastStart > 0) pressure *= 1 - 0.5 * pastStart / (sweep - Math.PI * 2)
      return pressure
    })

    ctx.restore()
    ctx.globalAlpha = 1
  }
}
