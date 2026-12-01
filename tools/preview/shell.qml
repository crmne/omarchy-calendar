//@ pragma OmarchyLoadPatch
// Renders Calendar for Omarchy on a made-up desktop for the README and
// marketplace images. No calendar service runs: the bar widget has every
// source switched off and is handed a fictional calendar, and the panel's
// host is a stand-in serving the same calendar, so no account is read and
// nothing is written. The desktop is a full-screen layer holding the
// theme's wallpaper and a stand-in for the Omarchy bar, with the real
// widget in the clock's place; the real panel opens beneath it as it does
// on a real bar. Run through tools/render-preview.py, which sets the device
// scale and a stock theme.
//
// OMACAL_PREVIEW_SHOTS lists the shots, in order:
//   desktop     the desktop and, separately, the panel open on today
//   panel       the panel's card on today
//   settings    the panel's card showing the settings
//   edit        the panel's card with an event open for editing
//   quick-add   the quick-add card, filled in
// OMACAL_PREVIEW_NOW=YYYY-MM-DDTHH:MM is the moment shown (the launch video
// used 10:40 on the day); the calendar is laid out around it.
//
// The pragma loads the plugin as Omarchy's shell does.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "plugin" as Plugin
import "plugin/Calendar.js" as Cal

ShellRoot {
  id: shell

  readonly property string outDir: Quickshell.env("OMACAL_PREVIEW_OUT")
  readonly property string wallpaper: Quickshell.env("OMACAL_PREVIEW_WALLPAPER") || ""
  readonly property var shots: String(Quickshell.env("OMACAL_PREVIEW_SHOTS") || "desktop").split(",")
  readonly property date now: {
    var m = /^(\d{4})-(\d{2})-(\d{2})T(\d{1,2}):(\d{2})$/.exec(Quickshell.env("OMACAL_PREVIEW_NOW") || "")
    if (!m) return new Date(2026, 10, 19, 10, 48)
    return new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10), parseInt(m[4], 10), parseInt(m[5], 10))
  }
  readonly property string todayKey: Cal.keyForDate(now)

  // ---- A fictional calendar, laid out around today.
  function at(dayOffset, hours, minutes) {
    var d = new Date(now.getFullYear(), now.getMonth(), now.getDate() + dayOffset, hours, minutes)
    return d.toISOString()
  }
  function day(dayOffset) {
    return Cal.addDays(todayKey, dayOffset) + "T00:00:00Z"
  }
  function timed(id, title, calendar, color, dayOffset, h, m, minutes, extra) {
    var start = new Date(now.getFullYear(), now.getMonth(), now.getDate() + dayOffset, h, m)
    var e = { id: id, title: title, calendar: calendar, color: color, all_day: false,
      starts_at: start.toISOString(), ends_at: new Date(start.getTime() + minutes * 60000).toISOString(),
      reminders: [new Date(start.getTime() - 15 * 60000).toISOString()] }
    for (var k in extra || {}) e[k] = extra[k]
    return e
  }
  function allDay(id, title, calendar, color, dayOffset, days) {
    return { id: id, title: title, calendar: calendar, color: color, all_day: true,
      starts_at: day(dayOffset), ends_at: day(dayOffset + (days || 0)), reminders: [] }
  }

  readonly property var sampleEvents: Cal.normalizeEvents([
    allDay(1, "Sam's birthday", "Family", "red", 0),
    timed(2, "Team standup", "Work", "blue", 0, 9, 30, 15),
    timed(3, "Design review: onboarding", "Work", "blue", 0, 11, 0, 90, { location: "Studio 3",
      join_url: "https://meet.example.com/design-review", calendar_id: 1, reminder_leads: [1800],
      url: "https://app.hey.com/calendar/events/3/edit" }),
    timed(4, "Lunch with Maya", "Friends", "gold", 0, 13, 0, 60, { location: "Café Luna" }),
    timed(5, "Climbing", "Health", "green", 0, 18, 30, 90, { location: "Boulderhalle" }),
    timed(6, "Team standup", "Work", "blue", 1, 9, 30, 15),
    timed(7, "Dentist", "Health", "green", 1, 16, 0, 45),
    timed(8, "Team standup", "Work", "blue", 2, 9, 30, 15),
    timed(9, "Book club", "Friends", "gold", 2, 19, 0, 120),
    timed(10, "Quarterly planning", "Work", "blue", 3, 10, 0, 180),
    timed(11, "Dinner at Nonna's", "Family", "red", 3, 19, 30, 120),
    timed(12, "Yoga", "Health", "green", 4, 8, 0, 60),
    timed(13, "Flight BER → LIS", "Travel", "teal", 5, 7, 40, 225),
    allDay(14, "Lisbon", "Travel", "teal", 5, 3),
    timed(15, "Tram 28 and pastéis", "Friends", "gold", 6, 11, 0, 120),
    timed(16, "Flight LIS → BER", "Travel", "teal", 7, 18, 5, 215),
    timed(17, "Team standup", "Work", "blue", -3, 9, 30, 15),
    timed(18, "Launch retro", "Work", "blue", -3, 15, 0, 60),
    timed(19, "Run", "Health", "green", -2, 7, 0, 45),
    allDay(20, "Mum visiting", "Family", "red", -6, 2),
    timed(21, "Climbing", "Health", "green", -5, 18, 30, 120),
    timed(22, "Concert: The Blue Hours", "Friends", "gold", -8, 20, 0, 150),
    timed(23, "1:1 with Priya", "Work", "blue", 8, 14, 0, 30),
    timed(24, "Team standup", "Work", "blue", 9, 9, 30, 15),
    timed(25, "Pottery class", "Hobbies", "purple", 9, 18, 0, 120),
    timed(26, "Pottery class", "Hobbies", "purple", 2, 18, 0, 120),
    timed(27, "Haircut", "Personal", "brown", 10, 12, 0, 45),
    timed(28, "Pottery class", "Hobbies", "purple", -5, 18, 0, 120),
    timed(29, "Board game night", "Friends", "gold", 11, 19, 0, 180),
    timed(30, "Design review: settings", "Work", "blue", 11, 11, 0, 60),
    timed(31, "Team standup", "Work", "blue", -10, 9, 30, 15),
    timed(32, "Pottery class", "Hobbies", "purple", -12, 18, 0, 120),
    allDay(33, "Half marathon", "Health", "green", -13),
    timed(34, "Brunch with the Kims", "Friends", "gold", -14, 11, 0, 120),
    timed(35, "Sprint demo", "Work", "blue", -17, 16, 0, 60),
    timed(36, "Parents' anniversary dinner", "Family", "red", -19, 19, 0, 150),
    timed(37, "Yoga", "Health", "green", -20, 8, 0, 60),
    timed(38, "Team offsite", "Work", "blue", -22, 9, 0, 480),
    timed(39, "Picnic in the park", "Friends", "gold", -23, 13, 0, 180),
    timed(40, "Car service", "Personal", "brown", -25, 8, 30, 60),
    timed(41, "Climbing", "Health", "green", -26, 18, 30, 120),
    timed(42, "Team standup", "Work", "blue", -24, 9, 30, 15)
  ], "hey").concat(Cal.normalizeEvents([
    timed("g1", "Roadmap sync", "Team", "#9fe1e7", 0, 15, 0, 45, { calendar_id: "team@example.com",
      join_url: "https://meet.google.com/abc-defg-hij", join_title: "Google Meet" }),
    timed("g2", "Hiring panel", "Team", "#9fe1e7", 1, 11, 0, 60, { calendar_id: "team@example.com" }),
    timed("g3", "Roadmap sync", "Team", "#9fe1e7", 7, 15, 0, 45, { calendar_id: "team@example.com" })
  ], "google")).concat(Cal.normalizeEvents([
    allDay("h1", "Founders' Day", "Holidays", "orange", 15)
  ], "feeds"))

  function sampleCalendarsOf(source, list) {
    return list.map(function(c) {
      return { id: String(c.id), key: Cal.calendarKey(source, c.id), source: source, name: c.name,
        color: c.color, kind: c.kind || "", owned: c.owned === true }
    })
  }

  readonly property var sampleCalendars: Cal.mergeCalendars([
    { name: "HEY", calendars: sampleCalendarsOf("hey", [
      { id: 1, name: "Work", color: "blue", kind: "normal", owned: true },
      { id: 2, name: "Family", color: "red", kind: "normal", owned: true },
      { id: 3, name: "Friends", color: "gold", kind: "normal", owned: true },
      { id: 4, name: "Health", color: "green", kind: "normal", owned: true },
      { id: 5, name: "Travel", color: "teal", kind: "normal", owned: true },
      { id: 6, name: "Hobbies", color: "purple", kind: "normal", owned: true },
      { id: 7, name: "Personal", color: "brown", kind: "normal", owned: true }]) },
    { name: "Google", calendars: sampleCalendarsOf("google", [
      { id: "team@example.com", name: "Team", color: "#9fe1e7", kind: "", owned: true }]) },
    { name: "Feeds", calendars: sampleCalendarsOf("feeds", [
      { id: "f0123456789abcdef", name: "Holidays", color: "orange", kind: "feed", owned: false }]) }
  ])
  readonly property var sampleWritable: Cal.writableCalendars(sampleCalendars.filter(function(c) { return c.source !== "feeds" }))
  readonly property var sampleFeeds: [{ id: "f0123456789abcdef", name: "Holidays", color: "orange", host: "calendar.example.com" }]

  readonly property var sampleTracks: Cal.parseTimeTracks(JSON.stringify([
    { id: 1, name: "Writing", named: true, starts_at: at(0, 8, 0), ends_at: at(0, 9, 10) }
  ]))

  // ---- Stand-in for the bar the widget sits in.
  QtObject {
    id: fakeBar
    property string position: "top"
    property bool vertical: false
    property int barSize: Style.bar.sizeHorizontal
    property var activePopout: null
    property var clickTargets: []
    property color barForeground: Commons.Color.foreground
    property color foreground: Commons.Color.foreground
    property color background: Commons.Color.background
    property color urgent: Commons.Color.urgent
    property bool foregroundAnimationEnabled: false
    property bool transparent: false
    property string fontFamily: Style.font.family
    property var shell: QtObject {
      property var barConfig: null
      property var pluginRegistry: null
      function updateEntryInline(id, entry) { return true }
    }
    function run(command) {}
    function requestPopout(key) { activePopout = key }
    function releasePopout(key) { if (activePopout === key) activePopout = null }
    function targetBelongsToWindow(target, window) { return false }
    function switchPanelFrom(item, direction) { return false }
    function setCenterHoverRevealSuppressed(value) {}
  }

  // ---- Stand-in for BarWidget as the panel's host: its calendar state,
  //      with every service answering and nothing behind them.
  QtObject {
    id: host
    property var settings: ({ id: "crmne.omacal", barEvent: "soon", googleEnabled: true, timeFormat: "24" })
    property date displayDate: shell.now
    property bool hour24: true
    property var events: shell.sampleEvents
    property var byDay: Cal.indexByDay(shell.sampleEvents)
    property var calendars: shell.sampleCalendars
    property var writableCalendars: shell.sampleWritable
    property var timeTrack: null
    property var timeTracks: shell.sampleTracks
    property var tracksByDay: Cal.tracksByDay(shell.sampleTracks)
    property string renameTrackId: ""
    property bool writing: false
    property string writeError: ""
    property string lastError: ""
    property bool loaded: true
    property bool loading: false
    property string backendMode: "ready"
    property string backendName: "HEY, Google, Feeds"
    property bool anySourceReady: true
    property string dayLinkName: "HEY"
    property string backendVersion: "1.7.0"
    property var capabilities: ({ create: true, edit: true, delete: true, watch: true, timeTracking: true, dayLink: true })
    signal writeFinished(bool ok, string message)
    function showWeeks(keys) {}
    function refreshCalendar(force) {}
    function dayUrl(key) { return "" }
    function modeNote() { return "Calendars switched off in HEY are already left out." }
    function openUrl(url) {}
    function addEvent(form) { return false }
    function editEvent(event, before, form) { return false }
    function editsOneDay(event) { return Cal.editsOneDay(event, true) }
    function canEdit(event) { return !!event && event.source !== "feeds" }
    function canDelete(event) { return !!event && !event.recurring && event.source !== "feeds" }
    function calendarsFor(event) {
      return event ? shell.sampleWritable.filter(function(c) { return c.source === event.source }) : shell.sampleWritable
    }
    function serviceName(event) { return event && event.source === "google" ? "Google" : "HEY" }
    function sourceStatus(id) {
      return { enabled: true, ready: true, account: id === "google" ? "sam@example.com" : "", error: "", name: id }
    }
    function reloadSource(id) {}
    function deleteEvent(event, key) { return false }
    function startTimeTrack() {}
    function stopTimeTrack() {}
    function renameTimeTrack(id, name) {}
    function deleteTimeTrack(id) {}
  }

  // A glyph in the bar, drawn the way Omarchy's status icons are.
  component BarGlyph: Text {
    property bool dim: false
    width: Style.bar.iconSlot
    height: fakeBar.barSize
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    color: Commons.Color.foreground
    opacity: dim ? 0.5 : 1
    font.family: Style.font.family
    font.pixelSize: Style.bar.iconFont
  }

  // The desktop: the theme's wallpaper under a bar laid out like Omarchy's
  // default one, with the calendar in the clock's place in the middle. A
  // layer-shell surface that never takes the keyboard, so nothing on the
  // real desktop is retiled or loses focus.
  PanelWindow {
    id: desktop
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: Commons.Color.background
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "omacal-preview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
      id: desktopContent
      anchors.fill: parent

      Image {
        anchors.fill: parent
        source: shell.wallpaper ? "file://" + shell.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        smooth: true
        mipmap: true
      }

      Rectangle {
        id: barStrip
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: fakeBar.barSize
        color: Commons.Color.background

        Row {
          anchors { left: parent.left; leftMargin: Style.space(4); verticalCenter: parent.verticalCenter }
          BarGlyph { text: ""; font.family: "omarchy" }
          Repeater {
            model: 5
            BarGlyph {
              required property int index
              width: Style.space(20)
              text: index === 0 ? "󱓻" : String(index + 1)
              dim: index > 2
            }
          }
        }

        // The real widget, with every calendar service switched off: no
        // account is read, and the fictional calendar is handed to it below.
        Plugin.BarWidget {
          id: widget
          anchors.centerIn: parent
          height: parent.height
          bar: fakeBar
          settings: ({ id: "crmne.omacal", barEvent: "soon", timeFormat: "24", notifications: false,
            heyEnabled: false, googleEnabled: false, feedsEnabled: false, liveSync: false })
        }

        Row {
          anchors { right: parent.right; rightMargin: Style.space(4); top: parent.top; bottom: parent.bottom }
          BarGlyph { text: "󰂯" }
          BarGlyph { text: "󰕾" }
          BarGlyph { text: "󰈀" }
          BarGlyph { text: "" }
        }
      }
    }
  }

  Plugin.Panel {
    id: panel
    bar: fakeBar
    anchorItem: widget
    hostWidget: host
    settings: host.settings
  }

  // The quick-add card, as QuickAdd.qml draws it, filled in.
  PanelWindow {
    id: cardWindow
    visible: false
    anchors { top: true; left: true }
    margins { top: 80; left: 80 }
    implicitWidth: card.width
    implicitHeight: card.height
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "omacal-preview-card"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
      id: card
      width: Style.space(480)
      height: form.implicitHeight + Style.space(36)
      color: Commons.Color.popups.background
      border.color: Commons.Color.popups.border
      border.width: 1
      radius: Style.cornerRadius

      Plugin.EventForm {
        id: form
        anchors.fill: parent
        anchors.margins: Style.space(18)
        todayKey: shell.todayKey
        calendars: shell.sampleWritable
        defaultCalendarKey: "hey:1"
        foreground: Commons.Color.popups.text
        // A fixed zone list, so the render does not depend on this machine's.
        loadZones: false
        localZone: "Europe/Berlin"
        zones: ["America/New_York", "Asia/Tokyo", "Europe/Berlin", "Europe/London", "UTC"]
      }
    }
  }

  function findByProperty(item, name) {
    if (!item) return null
    if (item[name] !== undefined && item.hasOwnProperty && item.hasOwnProperty(name)) return item
    var kids = item.data || item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findByProperty(kids[i], name)
      if (found) return found
    }
    return null
  }

  function findAll(item, test, out) {
    out = out || []
    if (!item) return out
    if (test(item)) out.push(item)
    var kids = item.data || item.children || []
    for (var i = 0; i < kids.length; i++) findAll(kids[i], test, out)
    return out
  }

  // The panel's popup, and the bordered card inside it.
  function popup() { return shell.findByProperty(panel, "cardOrigin") }
  function cardItem() {
    var p = shell.popup()
    var c = p ? p.contentItem[0] : null
    while (c && c.borderSpec === undefined) c = c.parent
    return c
  }

  // The moment shown holds still: the clocks that would move it to the
  // real time are stopped, and the widget is handed the fictional calendar.
  function setUp() {
    var clocks = shell.findAll(widget, function(o) { return o.precision !== undefined && o.date !== undefined })
      .concat(shell.findAll(panel, function(o) { return o.precision !== undefined && o.date !== undefined }))
    for (var i = 0; i < clocks.length; i++) clocks[i].enabled = false
    widget.displayDate = shell.now
    widget.events = shell.sampleEvents
    widget.byDay = Cal.indexByDay(shell.sampleEvents)
    widget.calendars = shell.sampleCalendars
    widget.loaded = true
    // Steps aside from the keyboard, as a waiting panel does: the render
    // must never take focus from the real desktop.
    shell.popup().yielding = true
  }

  // Grabs come out at the window's device scale, so as sharp as the screen.
  function grab(item, name, next) {
    item.grabToImage(function(result) {
      result.saveToFile(shell.outDir + "/" + name + ".png")
      next()
    })
  }

  function event(title) {
    for (var i = 0; i < shell.sampleEvents.length; i++)
      if (shell.sampleEvents[i].title === title) return shell.sampleEvents[i]
    return null
  }

  function fillQuickAdd() {
    form.titleInput = "Team offsite"
    form.dayInput = "fri"
    form.untilInput = "sun"
    form.startInput = "10:00"
    form.endInput = "16:00"
    form.calendarKey = "hey:1"
    // Where?, as typed, with the places it would offer. Suggestions are
    // switched off first and the list is filled by hand, so the render
    // never asks a places service and shows made-up places only.
    form.placeSuggestions = false
    form.locationInput = "harbour"
    var places = shell.findByProperty(form, "sessionToken")
    places.googleKey = ""
    places.active = true
    places.results = [
      { title: "Harbour House", detail: "12 Quay Street, Portsmouth", value: "Harbour House, 12 Quay Street, Portsmouth" },
      { title: "Harbour Hall", detail: "3 Dock Road, Portsmouth", value: "Harbour Hall, 3 Dock Road, Portsmouth" },
      { title: "Harbour Café", detail: "7 Pier Lane, Southsea", value: "Harbour Café, 7 Pier Lane, Southsea" }
    ]
    form.placeCursor = 0
  }

  // One shot at a time: set it up, let it settle, capture, move on.
  property int shot: -1
  function nextShot() {
    shot++
    if (shot >= shots.length) { panel.close(); Qt.quit(); return }
    var name = shots[shot]
    cardWindow.visible = name === "quick-add"
    if (name === "quick-add") {
      panel.close()
      form.reset()
      Qt.callLater(shell.fillQuickAdd)
    } else {
      panel.closeSettings()
      panel.composing = false
      // Opening reads the real date; the moment shown is set after it.
      if (!panel.opened) panel.open()
      panel.today = shell.now
      panel.goToToday()
      if (name === "settings") {
        // The feed list is the sample's, never this machine's.
        var settingsView = shell.findByProperty(panel, "feedContext")
        settingsView.loadsFeeds = false
        settingsView.feeds = shell.sampleFeeds
        panel.openSettings()
      } else if (name === "edit") {
        panel.editEvent(shell.event("Design review: onboarding"))
      }
    }
    settle.start()
  }

  function capture() {
    var name = shots[shot]
    if (name === "quick-add") { shell.grab(card, "quick-add", shell.nextShot); return }
    var c = shell.cardItem()
    if (!c || c.height < 100) { settle.start(); return }
    if (name !== "desktop") { shell.grab(c, name, shell.nextShot); return }
    // The desktop and the card are separate windows: grab both and log
    // where the card and the widget sit on the desktop, for
    // render-preview.py to stack.
    var origin = desktopContent.mapToGlobal(0, 0)
    var g = c.mapToGlobal(0, 0)
    var w = widget.mapToGlobal(0, 0)
    console.log("OMACAL-GEOMETRY " + JSON.stringify({
      card: { x: g.x - origin.x, y: g.y - origin.y, width: c.width, height: c.height },
      widget: { x: w.x - origin.x, y: w.y - origin.y, width: widget.width, height: widget.height },
      desktop: { width: desktop.width, height: desktop.height }, bar: { height: barStrip.height }
    }))
    shell.grab(desktopContent, "desktop", function() { shell.grab(c, "desktop-card", shell.nextShot) })
  }

  Timer { id: settle; interval: 900; onTriggered: shell.capture() }
  Timer { interval: 1200; running: true; onTriggered: { shell.setUp(); shell.nextShot() } }
}
