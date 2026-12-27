// Runs everything that can be tested without Studio.
import { run } from './tools.mjs'

run('luau', ['tests/unit/engine.test.luau'])
run('luau', ['tests/unit/reports.test.luau'])
run(process.execPath, ['--test', 'tests/unit/companion.test.mjs'])
run(process.execPath, ['scripts/build-reference.mjs', '--check'])
run(process.execPath, ['scripts/check-docs.mjs'])
