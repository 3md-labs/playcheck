#!/usr/bin/env node
// Optional 3MD PlayCheck companion: receives reports from Studio and writes them to
// a folder, with the current Git commit. It listens on this computer only and
// accepts a report only with the token it prints at start.
//
//   node scripts/companion.mjs [--out playcheck-reports] [--port 34873] [--token TEXT]
import { execFileSync } from 'node:child_process'
import { randomBytes, timingSafeEqual } from 'node:crypto'
import fs from 'node:fs'
import http from 'node:http'
import path from 'node:path'
import { pathToFileURL } from 'node:url'

const MAX_BYTES = 20 * 1024 * 1024

export function safeName(name) {
  const clean = path.basename(String(name)).replace(/[^\w.-]/g, '_')
  return /^playcheck-[\w.-]+\.(json|md|html)$/.test(clean) ? clean : null
}

export function gitInfo(cwd = process.cwd()) {
  const run = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim()
  try {
    return { commit: run('rev-parse', 'HEAD'), branch: run('rev-parse', '--abbrev-ref', 'HEAD'), dirty: run('status', '--porcelain') !== '' }
  } catch {
    return null
  }
}

export function createServer({ out, token, cwd }) {
  const expected = Buffer.from(token)
  return http.createServer((request, response) => {
    const reply = (code, text) => { response.writeHead(code, { 'Content-Type': 'text/plain' }); response.end(text) }
    const given = Buffer.from(String(request.headers['x-playcheck-token'] ?? ''))
    // Browsers send an Origin header; Studio does not. Refusing it keeps web pages out.
    if (request.headers.origin) return reply(403, 'Requests from web pages are not accepted.')
    if (given.length !== expected.length || !timingSafeEqual(given, expected)) return reply(401, 'The token does not match the one printed by the companion.')
    const url = new URL(request.url, 'http://127.0.0.1')
    if (request.method !== 'POST' || url.pathname !== '/report') return reply(404, 'Only POST /report exists.')
    const name = safeName(url.searchParams.get('name'))
    if (!name) return reply(400, 'The report name is not valid.')
    const chunks = []
    let size = 0
    request.on('data', chunk => {
      size += chunk.length
      if (size > MAX_BYTES) { reply(413, 'The report is too large.'); request.destroy() } else chunks.push(chunk)
    })
    request.on('end', () => {
      if (size > MAX_BYTES) return
      let body = Buffer.concat(chunks).toString('utf8')
      if (name.endsWith('.json')) {
        try {
          const report = JSON.parse(body)
          report.git ??= gitInfo(cwd) ?? undefined
          body = JSON.stringify(report, null, 2) + '\n'
        } catch { return reply(400, 'The report is not valid JSON.') }
      }
      fs.mkdirSync(out, { recursive: true })
      const file = path.join(out, name)
      fs.writeFileSync(file, body)
      console.log(`Saved ${file}`)
      reply(200, `Saved ${file}`)
    })
  })
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const option = (name, fallback) => { const at = process.argv.indexOf(`--${name}`); return at > 0 ? process.argv[at + 1] : fallback }
  const out = path.resolve(option('out', 'playcheck-reports'))
  const port = Number(option('port', 34873))
  const token = option('token', randomBytes(6).toString('hex'))
  createServer({ out, token }).listen(port, '127.0.0.1', () => {
    console.log(`3MD PlayCheck companion is listening on 127.0.0.1:${port}\nReports go to ${out}\nCompanion token: ${token}\nPress Ctrl+C to stop.`)
  })
}
