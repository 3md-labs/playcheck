// Checks relative links in the docs, that JSON examples parse, and that every
// Luau example compiles.
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { spawnSync } from 'node:child_process'
import { root } from './tools.mjs'

const files = []
const walk = folder => {
  for (const entry of fs.readdirSync(folder, { withFileTypes: true })) {
    const full = path.join(folder, entry.name)
    if (entry.isDirectory()) { if (!['.git', 'build', 'node_modules', '.release'].includes(entry.name)) walk(full) } else if (entry.name.endsWith('.md')) files.push(full)
  }
}
walk(root)

const problems = []
const temporary = fs.mkdtempSync(path.join(os.tmpdir(), 'playcheck-docs-'))
let examples = 0
for (const file of files) {
  const text = fs.readFileSync(file, 'utf8')
  const name = path.relative(root, file)
  for (const [, target] of text.replace(/```[\s\S]*?```/g, '').matchAll(/\]\(([^)\s]+)\)/g)) {
    if (/^(https?:|mailto:|#)/.test(target)) continue
    if (!fs.existsSync(path.resolve(path.dirname(file), decodeURI(target.split('#')[0])))) problems.push(`${name}: broken link ${target}`)
  }
  for (const [, language, body] of text.matchAll(/```(luau|json)\r?\n([\s\S]*?)```/g)) {
    examples++
    if (language === 'json') {
      try { JSON.parse(body) } catch (error) { problems.push(`${name}: JSON example: ${error.message}`) }
    } else {
      const example = path.join(temporary, `${name.replace(/\W/g, '_')}_${examples}.luau`)
      fs.writeFileSync(example, body)
      if (spawnSync(process.env.LUAU_COMPILE || 'luau-compile', ['--null', example], { stdio: ['ignore', 'ignore', 'inherit'] }).status !== 0) problems.push(`${name}: Luau example ${examples} does not compile`)
    }
  }
}
fs.rmSync(temporary, { recursive: true })
if (problems.length) { console.error(problems.join('\n')); process.exit(1) }
console.log(`Docs checked: ${files.length} files, ${examples} examples`)
