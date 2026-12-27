import assert from 'node:assert/strict'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import test from 'node:test'
import { createServer, safeName } from '../../scripts/companion.mjs'

const out = fs.mkdtempSync(path.join(os.tmpdir(), 'playcheck-'))
const server = createServer({ out, token: 'secret' })
await new Promise(done => server.listen(0, '127.0.0.1', done))
const base = `http://127.0.0.1:${server.address().port}`
const send = (name, body, headers = { 'X-PlayCheck-Token': 'secret' }) => fetch(`${base}/report?name=${encodeURIComponent(name)}`, { method: 'POST', body, headers })
test.after(() => { server.close(); fs.rmSync(out, { recursive: true }) })

test('saves a report', async () => {
  assert.equal((await send('playcheck-a1.json', '{"schema":1}')).status, 200)
  assert.equal(JSON.parse(fs.readFileSync(path.join(out, 'playcheck-a1.json'))).schema, 1)
})
test('refuses a wrong or missing token', async () => {
  assert.equal((await send('playcheck-a2.json', '{}', {})).status, 401)
  assert.equal((await send('playcheck-a2.json', '{}', { 'X-PlayCheck-Token': 'secreT' })).status, 401)
  assert.equal(fs.existsSync(path.join(out, 'playcheck-a2.json')), false)
})
test('refuses web pages', async () => {
  assert.equal((await send('playcheck-a3.json', '{}', { 'X-PlayCheck-Token': 'secret', Origin: 'https://example.com' })).status, 403)
})
test('never writes outside its folder', () => {
  assert.equal(safeName('../../evil.json'), null)
  assert.equal(safeName('playcheck-x.exe'), null)
  assert.equal(safeName('../playcheck-ok.md'), 'playcheck-ok.md')
})
test('refuses damaged JSON', async () => assert.equal((await send('playcheck-a4.json', '{oops')).status, 400))
