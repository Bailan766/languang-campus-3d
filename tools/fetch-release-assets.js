'use strict';

// Download the public release inputs into payload/ without adding them to Git.
// Usage: npm run assets:fetch [-- --force] [-- --verify-only]

const fs = require('node:fs');
const fsp = require('node:fs/promises');
const path = require('node:path');
const crypto = require('node:crypto');
const { spawn } = require('node:child_process');
const { Readable } = require('node:stream');
const { pipeline } = require('node:stream/promises');

const root = path.resolve(__dirname, '..');
const payload = path.join(root, 'payload');
const manifestPath = path.join(root, 'release-inputs.json');
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const repository = process.env.GITHUB_REPOSITORY || 'Bailan766/languang-campus-3d';
const baseTag = process.env.CAMPUS_BASE_TAG || 'v2.0.0';
const walkTag = process.env.CAMPUS_WALK_TAG || 'v2.1.0';
const force = process.argv.includes('--force');
const verifyOnly = process.argv.includes('--verify-only');

if (!/^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(repository)) {
  throw new Error(`Invalid GitHub repository: ${repository}`);
}

const baseAssets = [
  'languang-r2.glb',
  'web-media.zip',
  'v1-comparison.mp4',
  'v2-comparison.mp4',
  'v3-comparison.mp4',
];
const walkAssets = ['walk-assets-v2.1.0.zip'];

function expectedAssets() {
  return [...baseAssets.map((name) => ({ name, tag: baseTag })), ...walkAssets.map((name) => ({ name, tag: walkTag }))];
}

async function sha256(filePath) {
  const hash = crypto.createHash('sha256');
  await pipeline(fs.createReadStream(filePath), hash);
  return hash.digest('hex');
}

async function verifyFile(filePath, name) {
  const expected = manifest[name];
  if (!expected) throw new Error(`release-inputs.json has no checksum for ${name}`);
  const actual = await sha256(filePath);
  if (actual !== expected) {
    throw new Error(`${name} checksum mismatch\nexpected ${expected}\nactual   ${actual}`);
  }
  return actual;
}

function runProcess(command, args) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, { stdio: 'inherit' });
    child.once('error', reject);
    child.once('close', (code) => {
      if (code === 0) resolve();
      else reject(new Error(`${command} exited with code ${code}`));
    });
  });
}

async function downloadWithCurl(url, destination) {
  const command = process.platform === 'win32' ? 'curl.exe' : 'curl';
  try {
    await runProcess(command, [
      '--fail', '--location', '--retry', '3', '--retry-delay', '2',
      '--connect-timeout', '30', '--continue-at', '-', '--output', destination, url,
    ]);
    return true;
  } catch (error) {
    if (error && error.code === 'ENOENT') return false;
    throw error;
  }
}

async function downloadWithFetch(url, destination) {
  let offset = 0;
  try {
    offset = (await fsp.stat(destination)).size;
  } catch (error) {
    if (!error || error.code !== 'ENOENT') throw error;
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 30000);
  let response;
  try {
    response = await fetch(url, {
      redirect: 'follow',
      headers: offset ? { Range: `bytes=${offset}-` } : undefined,
      signal: controller.signal,
    });
  } finally {
    clearTimeout(timeout);
  }
  if (!response.ok || !response.body) {
    throw new Error(`Download failed (${response.status}) for ${url}`);
  }
  const append = offset > 0 && response.status === 206;
  await pipeline(
    Readable.fromWeb(response.body),
    fs.createWriteStream(destination, { flags: append ? 'a' : 'w' }),
  );
}

async function download(url, destination) {
  if (await downloadWithCurl(url, destination)) return;
  await downloadWithFetch(url, destination);
}

async function cleanLegacyPartFiles() {
  const entries = await fsp.readdir(payload);
  await Promise.all(entries
    .filter((name) => name.includes('.part-'))
    .map((name) => fsp.rm(path.join(payload, name), { force: true })));
}

async function main() {
  await fsp.mkdir(payload, { recursive: true });
  await cleanLegacyPartFiles();
  const items = expectedAssets();
  for (const { name, tag } of items) {
    const destination = path.join(payload, name);
    const temporary = `${destination}.part`;
    const url = `https://github.com/${repository}/releases/download/${encodeURIComponent(tag)}/${encodeURIComponent(name)}`;
    if (verifyOnly) {
      await verifyFile(destination, name);
      console.log(`verified ${name}`);
      continue;
    }

    if (!force) {
      try {
        await verifyFile(destination, name);
        await fsp.rm(temporary, { force: true });
        console.log(`kept ${name} (checksum already matches)`);
        continue;
      } catch (error) {
        if (fs.existsSync(destination)) console.log(`refreshing ${name} (${error.message.split('\n')[0]})`);
      }
    }

    try {
      if (fs.existsSync(temporary)) {
        try {
          await verifyFile(temporary, name);
          await fsp.rename(temporary, destination);
          console.log(`kept ${name} (resumed file already matches)`);
          continue;
        } catch (error) {
          if (!String(error && error.message).includes('checksum mismatch')) throw error;
        }
      }
      console.log(`downloading ${name} from ${repository}@${tag}`);
      await download(url, temporary);
      await verifyFile(temporary, name);
      await fsp.rename(temporary, destination);
      console.log(`ready ${name}`);
    } catch (error) {
      if (String(error && error.message).includes('checksum mismatch')) {
        await fsp.rm(temporary, { force: true });
      } else {
        console.error(`partial download kept at ${temporary}; rerun the command to resume`);
      }
      throw error;
    }
  }
  console.log(`Release inputs are ready in ${payload}`);
}

main().catch((error) => {
  console.error(`assets:fetch failed: ${error.message}`);
  process.exitCode = 1;
});
