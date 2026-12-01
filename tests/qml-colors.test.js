const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')

// Qt 6.12 (Omarchy 4.5 and later) adds QtQuick's own Color type, which shadows
// Omarchy's palette wherever QML says a bare "Color". Every palette read has to
// go through "import qs.Commons as Commons" and "Commons.Color.*", or it comes
// out black on newer systems. The marketplace flags a bare reference too.

const root = path.join(__dirname, '..')

function qmlFiles(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => {
    if (entry.name === '.git' || entry.name === 'node_modules') return []
    const full = path.join(dir, entry.name)
    if (entry.isDirectory()) return qmlFiles(full)
    return entry.name.endsWith('.qml') ? [full] : []
  })
}

// Blanks out comments and string literals, keeping line breaks, so neither a
// remark about Color nor a label that says "Color." counts as a reference.
function codeOnly(text) {
  let out = ''
  let i = 0
  while (i < text.length) {
    const c = text[i]
    const next = text[i + 1]
    if (c === '/' && next === '/') {
      while (i < text.length && text[i] !== '\n') i++
    } else if (c === '/' && next === '*') {
      const end = text.indexOf('*/', i + 2)
      const stop = end < 0 ? text.length : end + 2
      out += text.slice(i, stop).replace(/[^\n]/g, ' ')
      i = stop
    } else if (c === '"' || c === "'" || c === '`') {
      out += ' '
      i++
      while (i < text.length && text[i] !== c) {
        if (text[i] === '\\') i++
        out += text[i] === '\n' ? '\n' : ' '
        i++
      }
      out += ' '
      i++
    } else {
      out += c
      i++
    }
  }
  return out
}

function bareColorReferences(text) {
  const code = codeOnly(text)
  const found = []
  const pattern = /(?<![.\w$])Color\s*\.|\btarget\s*:\s*Color\b/g
  for (const match of code.matchAll(pattern)) {
    found.push(code.slice(0, match.index).split('\n').length)
  }
  return found
}

// The check itself.
assert.deepEqual(bareColorReferences('color: Color.accent'), [1])
assert.deepEqual(bareColorReferences('x: 1\n  target: Color\n'), [2])
assert.deepEqual(bareColorReferences('color: Commons.Color.accent'), [])
assert.deepEqual(bareColorReferences('// Color.accent\ntext: "Color.accent"'), [])
assert.deepEqual(bareColorReferences('/* Color.accent */ color: someItem.Color.x'), [])

const files = qmlFiles(root)
assert.ok(files.some(file => file.endsWith('Panel.qml')), 'found the plugin QML')
const offenders = []
for (const file of files) {
  const text = fs.readFileSync(file, 'utf8')
  const lines = bareColorReferences(text)
  for (const line of lines) offenders.push(`${path.relative(root, file)}:${line}`)
  if (/\bCommons\.Color\b/.test(codeOnly(text))) {
    assert.match(text, /^import qs\.Commons as Commons$/m, `${path.relative(root, file)} imports qs.Commons as Commons`)
  }
}
assert.deepEqual(offenders, [], 'bare Color references; use Commons.Color with "import qs.Commons as Commons"')
console.log(`QML colors: ok, ${files.length} files`)
