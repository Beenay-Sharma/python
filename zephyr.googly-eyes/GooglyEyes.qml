import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui

// Googly eyes for the omarchy bar, macOS style: two big eyes that roll
// toward wherever your cursor is on screen. Pupils ease smoothly, so they
// lag playfully behind quick pointer flicks, and they drift around aimlessly
// when the cursor has been still for a moment.
// Cursor position comes from a tiny poller (cursor_helper.py) that talks to
// the Hyprland command socket directly and streams "x y" lines over stdout.

BarWidget {
  id: root
  moduleName: "zephyr.googly-eyes"

  // Last cursor read from the poller (global, logical Hyprland coords).
  property real cursorX: 0
  property real cursorY: 0
  property real lastMove: 0

  // Current pupil offsets (smoothed) and where they are heading.
  property real offX: 0
  property real offY: 0
  property real targetX: 0
  property real targetY: 0

  // How hard the pupils chase the cursor per tick. Lower = lazier googly lag.
  readonly property real pace: 0.45
  // Reference viewport height, from the first attached screen. Drives how far
  // away the cursor can get before the pupils stop chasing.
  readonly property real viewH: Quickshell.screens.length > 0 ? Math.max(Quickshell.screens[0].height, 900) : 900
  // How far in logical px a cursor WANTS to be within saturates the pupils.
  readonly property real lookFar: Math.max(200, root.viewH * 0.35)

  readonly property real eyeSize: Math.max(14, root.barSize - 8)
  readonly property real pupilSize: eyeSize * 0.42
  readonly property real gapBetween: 6
  readonly property real pupilTravel: Math.max(2, (eyeSize - pupilSize) / 2 - 2)

  implicitWidth: root.vertical ? eyeSize : eyeSize * 2 + gapBetween
  implicitHeight: root.vertical ? eyeSize * 2 + gapBetween : eyeSize

  // Poll every cursor update and nudge the idle timer.
  Process {
    id: cursorProc
    running: true
    command: ["python3", "-u", Quickshell.env("HOME") + "/.config/omarchy/plugins/zephyr.googly-eyes/cursor_helper.py"]

    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(line) {
        var m = /^(-?\d+)[,\s]+(-?\d+)\s*$/.exec(String(line || "").trim())
        if (!m) return
        root.cursorX = Number(m[1])
        root.cursorY = Number(m[2])
        root.lastMove = Date.now()
      }
    }
  }

  // Smooth the pupils toward the cursor at roughly 30 Hz.
  Timer {
    interval: 33
    running: true
    repeat: true
    onTriggered: root.tick()
  }

  function tick() {
    var scr = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    var sx = scr ? scr.x : 0
    var sy = scr ? scr.y : 0
    var sceneX = 0, sceneY = 0
    try {
      var p = root.mapToItem(null, 0, 0)
      sceneX = p.x
      sceneY = p.y
    } catch (e) {
    }

    var dx = root.cursorX - (sx + sceneX + root.width / 2)
    var dy = root.cursorY - (sy + sceneY + root.height / 2)
    var dist = Math.sqrt(dx * dx + dy * dy)

    var f = dist < 1 ? 0 : Math.min(1, dist / root.lookFar)
    var tx = dist < 1 ? 0 : (dx / dist) * f * root.pupilTravel
    var ty = dist < 1 ? 0 : (dy / dist) * f * root.pupilTravel

    // Idle: nothing moved for a second and a half, so let the pupils wander.
    if (Date.now() - root.lastMove > 1600) {
      var t = Date.now()
      tx += Math.cos(t / 950 + 1.2) * 2.6
      ty += Math.sin(t / 730 + 0.4) * 2.6
    }

    root.targetX = tx
    root.targetY = ty
    root.offX += (root.targetX - root.offX) * root.pace
    root.offY += (root.targetY - root.offY) * root.pace
    if (Math.abs(root.offX - root.targetX) < 0.05 && Math.abs(root.offY - root.targetY) < 0.05) {
      root.offX = root.targetX
      root.offY = root.targetY
    }
  }

  Repeater {
    model: 2

    Eye {
      required property int index
      size: root.eyeSize
      pupil: root.pupilSize
      x: root.vertical ? 0 : index === 0 ? 0 : root.eyeSize + root.gapBetween
      y: root.vertical ? index === 0 ? 0 : root.eyeSize + root.gapBetween : 0
      pupilOffsetX: root.offX
      pupilOffsetY: root.offY
    }
  }

  component Eye: Item {
    id: eye
    required property real size
    required property real pupil
    required property real pupilOffsetX
    required property real pupilOffsetY
    width: size
    height: size
    readonly property real outline: Math.max(1, size * 0.07)

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: "#ffffff"
      border.width: eye.outline
      border.color: "#17181c"
    }

    Rectangle {
      id: ball
      width: eye.pupil
      height: eye.pupil
      radius: width / 2
      color: "#17181c"
      anchors.centerIn: parent
      transform: Translate { x: eye.pupilOffsetX; y: eye.pupilOffsetY }

      // Little glint so the pupils look glossy.
      Rectangle {
        width: ball.width * 0.24
        height: ball.height * 0.24
        radius: width / 2
        color: "#ffffff"
        opacity: 0.92
        anchors {
          left: ball.left
          leftMargin: ball.width * 0.16
          top: ball.top
          topMargin: ball.height * 0.14
        }
      }
    }
  }
}