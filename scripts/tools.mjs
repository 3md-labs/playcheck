// Finds the command-line tools the other scripts use.
import { spawnSync } from 'node:child_process'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

export const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')

// Set LUAU, LUAU_COMPILE or ROJO to a full path if a tool is not on your PATH.
export function run(tool, args, options = {}) {
  const command = process.env[tool.toUpperCase().replace('-', '_')] || tool
  const result = spawnSync(command, args, { cwd: root, encoding: 'utf8', stdio: options.capture ? ['ignore', 'pipe', 'inherit'] : 'inherit' })
  if (result.error) throw new Error(`Could not start "${command}". Install it, or set ${tool.toUpperCase().replace('-', '_')} to its path.`)
  if (result.status !== 0 && !options.allowFailure) process.exit(result.status ?? 1)
  return options.capture ? result.stdout : result.status
}
