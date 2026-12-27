// Writes docs/reference/generated.md from the source, or checks it with --check.
import fs from 'node:fs'
import path from 'node:path'
import { root, run } from './tools.mjs'

const file = path.join(root, 'docs/reference/generated.md')
const text = `# Generated reference

<!-- Written by scripts/build-reference.mjs from src/core. Do not edit by hand. -->

${run('luau', ['scripts/reference.luau'], { capture: true }).replaceAll('\r', '').trim()}
`
if (process.argv.includes('--check')) {
  const now = fs.existsSync(file) ? fs.readFileSync(file, 'utf8').replaceAll('\r', '') : ''
  if (now !== text) { console.error('docs/reference/generated.md is out of date. Run: node scripts/build-reference.mjs'); process.exit(1) }
  console.log('Generated reference is current')
} else {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, text)
  console.log('Wrote docs/reference/generated.md')
}
