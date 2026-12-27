// Builds the installable plugin and the demo place into build/, with checksums.
import { createHash } from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import { root, run } from './tools.mjs'

const out = path.join(root, 'build')
fs.rmSync(out, { recursive: true, force: true })
fs.mkdirSync(out)
run(process.execPath, ['scripts/build-demo-world.mjs'])
run('rojo', ['build', 'default.project.json', '-o', 'build/PlayCheck.rbxm'])
run('rojo', ['build', 'examples/demo/default.project.json', '-o', 'build/PlayCheckDemo.rbxl'])
// The place as text, to be sure the level was really stored and not only its names.
run('rojo', ['build', 'examples/demo/default.project.json', '-o', 'build/check.rbxlx'])
const place = fs.readFileSync(path.join(out, 'check.rbxlx'), 'utf8')
fs.rmSync(path.join(out, 'check.rbxlx'))
const spots = new Set([...place.matchAll(/<CoordinateFrame name="CFrame">\s*<X>([^<]+)<\/X>\s*<Y>([^<]+)<\/Y>\s*<Z>([^<]+)</g)].map(match => match.slice(1).join()))
if (spots.size < 15) throw new Error(`The demo place is broken: its parts have only ${spots.size} different positions.`)
const lines = ['PlayCheck.rbxm', 'PlayCheckDemo.rbxl'].map(name => `${createHash('sha256').update(fs.readFileSync(path.join(out, name))).digest('hex')}  ${name}`)
fs.writeFileSync(path.join(out, 'SHA256SUMS.txt'), lines.join('\n') + '\n')
console.log(lines.join('\n'))
