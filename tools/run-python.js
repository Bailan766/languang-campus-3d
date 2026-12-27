#!/usr/bin/env node

const { spawnSync } = require('node:child_process');

const pythonCandidates = process.platform === 'win32'
  ? [['py', ['-3']], ['python', []], ['python3', []]]
  : [['python3', []], ['python', []], ['py', ['-3']]];
const scriptArguments = process.argv.slice(2);

for (const [command, prefixArguments] of pythonCandidates) {
  const result = spawnSync(command, [...prefixArguments, ...scriptArguments], {
    stdio: 'inherit',
    windowsHide: true,
  });

  if (result.error?.code === 'ENOENT') continue;
  if (result.error) {
    console.error(`Unable to start ${command}: ${result.error.message}`);
    process.exit(1);
  }
  if (result.signal) {
    console.error(`${command} terminated with ${result.signal}`);
    process.exit(1);
  }
  process.exit(result.status ?? 1);
}

console.error('Python 3 was not found. Install Python 3 and ensure it is on PATH.');
process.exit(1);
