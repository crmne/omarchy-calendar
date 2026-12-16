// Plain node, no dependencies: the Google and feed backends' commands.
const assert = require('node:assert/strict')
const Google = require('../backends/Google.js')
const Feeds = require('../backends/Feeds.js')
const Hey = require('../backends/Hey.js')
const { spawnSync } = require('node:child_process')

let count = 0
function test(name, fn) {
  try { fn(); count++ } catch (error) { console.error(name); throw error }
}

const context = { dir: '/plugins/omacal/' }
const privateText = 'private-note-canary'

test('a calendar HEY subscribes to elsewhere is not one to add events to', () => {
  const sample = JSON.stringify({ data: [{ id: 1, name: 'Work', owned: true }, { id: 2, name: 'Google', owned: true, external: true }, { id: 3, kind: 'normal' }] })
  const fakeHey = '#!/bin/bash\necho ' + JSON.stringify(sample).replace(/^"|"$/g, "'").replace(/\\"/g, '"') + '\n'
  const os = require('node:os'), fs = require('node:fs'), path = require('node:path')
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'omacal-hey-'))
  try {
    fs.writeFileSync(path.join(dir, 'hey'), fakeHey, { mode: 0o700 })
    const run = spawnSync(Hey.calendarsCommand[0], Hey.calendarsCommand.slice(1), { env: { ...process.env, PATH: dir + ':' + process.env.PATH }, encoding: 'utf8' })
    assert.deepEqual(JSON.parse(run.stdout).map(c => [c.name, c.owned]), [['Work', true], ['Google', false]])
  } finally { fs.rmSync(dir, { recursive: true, force: true }) }
})

// A pretend CLI on PATH, for tests that run a backend's real command line.
function withFakeTools(tools, fn) {
  const os = require('node:os'), fs = require('node:fs'), path = require('node:path')
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'omacal-fake-'))
  try {
    for (const name in tools) fs.writeFileSync(path.join(dir, name), tools[name], { mode: 0o700 })
    return fn(dir, { ...process.env, PATH: dir + ':' + process.env.PATH })
  } finally { fs.rmSync(dir, { recursive: true, force: true }) }
}

test('the shell gets the name of a watch change, never the recording', () => {
  const recording = JSON.stringify({ change: 'recording_updated', at: 'now', calendar: { id: 7, name: privateText }, recording_id: 9,
    recording_type: 'Calendar::Event', recording: { title: privateText, notes: privateText, guests: [privateText] } })
  const lines = ['{"change":"ready","at":"now"}', recording, 'not json ' + privateText, '["' + privateText + '"]', '{"change":"disconnected","at":"now"}']
  const fakeHey = "#!/bin/bash\ncat <<'EOF'\n" + lines.join('\n') + '\nEOF\n'
  withFakeTools({ hey: fakeHey }, (dir, env) => {
    const run = spawnSync(Hey.watchCommand[0], Hey.watchCommand.slice(1), { env, encoding: 'utf8' })
    assert.equal(run.status, 0)
    assert.ok(!run.stdout.includes(privateText))
    const shown = run.stdout.trim().split('\n')
    assert.deepEqual(shown, ['{"change":"ready"}', '{"change":"recording_updated"}', '{"change":"disconnected"}'])
    assert.deepEqual(shown.map(Hey.isWatchChange), [false, true, false])
  })
})

test('the process the shell starts for the watch is hey itself, so stopping it stops hey', () => {
  const fakeHey = '#!/bin/bash\necho $$ > "$HEY_PID_FILE"\nexec sleep 30\n'
  const script = `
    "$@" & watch=$!
    for i in $(seq 100); do [ -s "$HEY_PID_FILE" ] && break; sleep 0.05; done
    [ "$(cat "$HEY_PID_FILE")" = "$watch" ] || exit 2
    kill -TERM "$watch"`
  withFakeTools({ hey: fakeHey }, (dir, env) => {
    env.HEY_PID_FILE = dir + '/pid'
    const run = spawnSync('bash', ['-c', script, 'test', ...Hey.watchCommand], { env, encoding: 'utf8' })
    assert.equal(run.status, 0, 'hey would outlive the process the shell stops')
  })
})

test('a week is projected before it reaches the disk', () => {
  const answer = JSON.stringify({ ok: true, data: [{ id: 1, title: 'Standup', highlighted: true, starts_at: '2026-09-28T09:00:00Z', ends_at: '2026-09-28T09:15:00Z',
    calendar: { id: 7, name: 'Work' }, notes: privateText, guests: [privateText] }] })
  const tools = {
    hey: "#!/bin/bash\ncase \"$3\" in 2026-10-05) echo '{\"ok\":false}';; 2026-10-12) exit 1;; 2026-10-19) echo 'not json';; *) cat <<'EOF'\n" + answer + '\nEOF\n;; esac\n',
    // The script's temporary directory, left behind to be looked at.
    mktemp: '#!/bin/bash\nmkdir -p "$KEPT" && echo "$KEPT"\n',
    rm: '#!/bin/bash\nexit 0\n'
  }
  withFakeTools(tools, (dir, env) => {
    env.KEPT = dir + '/week'
    const weeks = ['2026-09-28', '2026-10-05', '2026-10-12', '2026-10-19']
    const command = Hey.weekCommand(weeks)
    const run = spawnSync(command[0], command.slice(1), { env, encoding: 'utf8' })
    const lines = run.stdout.trim().split('\n').map(line => JSON.parse(line))
    assert.equal(lines[0].week, '2026-09-28')
    assert.equal(lines[0].events[0].title, 'Standup')
    assert.equal(lines[0].events[0].circled, true, "HEY's highlighted reaches the shell as circled")
    assert.equal(lines[0].events[0].calendar, 'Work')
    assert.deepEqual(lines.slice(1), weeks.slice(1).map(week => ({ week, error: true })))
    assert.ok(!run.stdout.includes(privateText))
    const fs = require('node:fs')
    const written = fs.readFileSync(env.KEPT + '/2026-09-28', 'utf8')
    assert.ok(written.includes('Standup'))
    assert.ok(!written.includes(privateText))
  })
})

test('only HEY offers a circle', () => {
  assert.equal(Hey.info.capabilities.circle, true)
  assert.equal(Google.info.capabilities.circle, false)
  assert.equal(Feeds.info.capabilities.circle, false)
})

test('Google writes carry what was typed on stdin, never in the command', () => {
  const create = Google.writeCommand('create', { title: privateText, location: privateText, date: '2026-10-19' }, context)
  assert.ok(!create.command.join('\n').includes(privateText))
  assert.equal(JSON.parse(create.input).request.title, privateText)
  assert.deepEqual(create.command.slice(-3), ['-I', '/plugins/omacal/backends/google.py', 'write'])
  const edit = Google.writeCommand('edit', { event: { seriesId: 'g1', title: privateText, location: privateText, calendarId: 'a@example.com' },
    scope: 'all', changes: { title: privateText } }, context)
  assert.ok(!edit.command.join('\n').includes(privateText))
  const sent = JSON.parse(edit.input).request
  assert.equal(sent.event.title, undefined, 'the event is named, not copied')
  assert.equal(sent.event.calendarId, 'a@example.com')
  assert.equal(sent.changes.title, privateText)
  const removal = Google.writeCommand('delete', { event: { seriesId: 'g1', title: privateText } }, context)
  assert.ok(!(removal.command.join('\n') + removal.input).includes(privateText))
  assert.deepEqual(Google.writeCommand('nonsense', {}, context).command, [])
})

test('Google reads name only weeks', () => {
  const command = Google.fetchCommand('api', ['2026-10-19', 'rm -rf ~', '2026-10-19', '2026-10-26'], context)
  assert.deepEqual(command.slice(-3), ['weeks', '2026-10-19', '2026-10-26'])
  assert.equal(command[0], 'timeout')
})

test('Google answers are read as what they are', () => {
  assert.deepEqual(Google.probe('{"ok":true,"account":"me@example.com"}\n'), { mode: 'api', version: '', account: 'me@example.com', error: '' })
  const missing = Google.probe('{"ok":false,"error":"gws is not installed.","missing":true}')
  assert.equal(missing.mode, '')
  assert.equal(missing.missing, true)
  assert.equal(missing.quiet, false)
  const unset = Google.probe('{"ok":false,"error":"gws is not signed in to Google.","missing":false,"quiet":true}')
  assert.equal(unset.quiet, true)
  assert.ok(unset.error, 'the setup hint stays for the settings switch')
  assert.ok(Google.probe('Traceback (most recent call last)').error)
  assert.deepEqual(Google.writeResult(0, '{"ok":true,"message":"Event created"}'), { ok: true, message: 'Event created' })
  assert.equal(Google.writeResult(1, '{"ok":false,"error":"This event has guests."}').message, 'This event has guests.')
  assert.equal(Google.writeResult(1, '{"ok":true}').ok, false, 'a failed exit is not a success')
  assert.equal(Google.writeResult(0, '').ok, false)
})

test('Google deletes only one-off events it lets you change', () => {
  assert.ok(Google.canDelete({ seriesId: 'g1', calendarId: 'a', recurring: false }))
  assert.ok(!Google.canDelete({ seriesId: 'g1', calendarId: 'a', recurring: true }))
  assert.ok(!Google.canDelete({ seriesId: 'g1', calendarId: 'a', editable: false }))
  assert.ok(!Google.canDelete({ seriesId: '', calendarId: 'a' }))
})

test("Google's day page opens as the account Calendar for Omarchy reads", () => {
  assert.equal(Google.dayUrl('2026-10-19', 'me@example.com'), 'https://calendar.google.com/calendar/r/day/2026/10/19?authuser=me%40example.com')
  assert.equal(Google.dayUrl('bad', ''), 'https://calendar.google.com/calendar/r')
})

test('a feed address goes on stdin; a feed is named by its id', () => {
  const url = 'https://calendar.google.com/calendar/ical/secret-canary/basic.ics'
  const add = Feeds.addCommand('Family', url, context)
  assert.ok(!add.command.join('\n').includes('secret-canary'))
  assert.equal(JSON.parse(add.input).url, url)
  assert.deepEqual(Feeds.removeCommand('f0123456789abcdef', context).command.slice(-2), ['remove', 'f0123456789abcdef'])
  assert.deepEqual(Feeds.removeCommand('../../etc', context).command, [])
  assert.ok(Feeds.isFeedAddress('webcal://p01-calendars.icloud.com/published/2/x'))
  assert.ok(!Feeds.isFeedAddress('file:///etc/passwd'))
  assert.ok(!Feeds.isFeedAddress('http://example.com/cal.ics'))
})

test('feeds are read only, and no feeds is nothing to say', () => {
  assert.equal(Feeds.info.capabilities.create, false)
  assert.equal(Feeds.canDelete({}), false)
  assert.deepEqual(Feeds.writeCommand('create', {}).command, [])
  assert.equal(Feeds.probe('{"ok":false,"quiet":true,"error":"No calendar feeds yet."}').quiet, true)
  assert.equal(Feeds.probe('{"ok":false,"quiet":true}').error, '')
  assert.equal(Feeds.probe('{"ok":true,"feeds":2}').mode, 'ics')
  const listed = Feeds.parseList('[{"id":"f0123456789abcdef","name":"Holidays","host":"example.com"},{"id":"bad"}]')
  assert.deepEqual(listed, [{ id: 'f0123456789abcdef', name: 'Holidays', color: '', host: 'example.com' }])
})

console.log(`ok backends [${process.env.TZ || 'local'}]: ${count} cases`)
