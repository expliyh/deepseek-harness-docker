// Run inside the built image as the node user: verifies that the Linux
// sandbox backends DSH selects between can actually confine a process.
// Mirrors the bwrap -> Landlock order in @deepseek-ai/dsh-sandbox-local.
import { spawnSync } from 'node:child_process'
import { probe as probeLandlock } from '@deepseek-ai/node-addon-system/landlock-run'
import { bwrapProfileArgs } from '@deepseek-ai/dsh-util-bwrap'

const probeTimeoutMs = 5000
const bwrapProbe = spawnSync(
  'bwrap',
  [...bwrapProfileArgs({ mode: 'read-only', workspaceRoot: '/' }), '--', 'true'],
  { timeout: probeTimeoutMs, stdio: 'ignore' },
)
const bwrapUsable = bwrapProbe.status === 0
const landlock = probeLandlock(undefined, { timeoutMs: probeTimeoutMs })

console.log('sandbox smoke: bwrap=' + (bwrapUsable ? 'usable' : 'unusable') + ', landlock=' + landlock)
if (!bwrapUsable && bwrapProbe.error) {
  console.log('sandbox smoke: bwrap probe error: ' + bwrapProbe.error.message)
}
if (!bwrapUsable && landlock === 'unusable') {
  console.error('sandbox smoke: neither bubblewrap nor Landlock is usable; DSH confined commands would fail')
  process.exit(1)
}

