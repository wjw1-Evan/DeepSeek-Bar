#!/usr/bin/env node
'use strict';

const crypto = require('node:crypto');
const fs = require('node:fs/promises');
const { constants, createReadStream } = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync, spawn, spawnSync } = require('node:child_process');
const packageInfo = require('../package.json');

const APP_NAME = 'DeepSeek Bar.app';
const BUNDLE_ID = 'com.local.deepseekbar';

function usage() {
  process.stdout.write([
    'DeepSeek Bar macOS installer',
    '',
    'Usage:',
    '  deepseek-bar install [--replace]',
    '  deepseek-bar --help',
    '',
    'Installs the app bundled with this npm package into ~/Applications.',
    'Use --replace only after quitting an existing DeepSeek Bar app.',
    ''
  ].join('\n'));
}

async function sha256(filePath) {
  const hash = crypto.createHash('sha256');
  for await (const chunk of createReadStream(filePath)) hash.update(chunk);
  return hash.digest('hex');
}

async function exists(filePath) {
  try {
    await fs.access(filePath);
    return true;
  } catch {
    return false;
  }
}

function readPlistValue(plistPath, key) {
  return execFileSync('/usr/libexec/PlistBuddy', ['-c', `Print :${key}`, plistPath], {
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe']
  }).trim();
}

function appIsRunning() {
  const result = spawnSync('/usr/bin/pgrep', ['-x', 'DeepSeekBar'], { stdio: 'ignore' });
  return result.status === 0;
}

async function install({ replace }) {
  if (process.platform !== 'darwin') {
    throw new Error('DeepSeek Bar is a macOS app; this installer only runs on macOS.');
  }
  const macOSVersion = execFileSync('/usr/bin/sw_vers', ['-productVersion'], { encoding: 'utf8' }).trim();
  const macOSMajorVersion = Number(macOSVersion.split('.')[0]);
  if (!Number.isInteger(macOSMajorVersion) || macOSMajorVersion < 13) {
    throw new Error(`DeepSeek Bar requires macOS 13 or later (detected ${macOSVersion}).`);
  }
  if (!/^\d+\.\d+\.\d+$/.test(packageInfo.version)) {
    throw new Error(`Invalid package version: ${packageInfo.version}`);
  }

  const zipName = `DeepSeek-Bar-${packageInfo.version}.zip`;
  const assetsDir = path.join(__dirname, '..', 'assets');
  const archivePath = path.join(assetsDir, zipName);
  const checksumPath = `${archivePath}.sha256`;
  if (!(await exists(archivePath)) || !(await exists(checksumPath))) {
    throw new Error(`This npm package is missing its ${packageInfo.version} app archive or checksum.`);
  }

  const checksumText = await fs.readFile(checksumPath, 'utf8');
  const expectedHash = checksumText.trim().split(/\s+/)[0];
  if (!/^[a-f0-9]{64}$/i.test(expectedHash)) {
    throw new Error('The bundled SHA-256 checksum file is invalid.');
  }
  const actualHash = await sha256(archivePath);
  if (actualHash.toLowerCase() !== expectedHash.toLowerCase()) {
    throw new Error('The bundled app archive failed SHA-256 verification. Do not install it.');
  }

  const applicationsDir = path.join(os.homedir(), 'Applications');
  await fs.mkdir(applicationsDir, { recursive: true });
  const appsInfo = await fs.lstat(applicationsDir);
  if (appsInfo.isSymbolicLink() || !appsInfo.isDirectory()) {
    throw new Error(`Refusing to install into a non-directory or symlink: ${applicationsDir}`);
  }
  const destination = path.join(applicationsDir, APP_NAME);
  const destinationExists = await exists(destination);
  if (destinationExists && !replace) {
    throw new Error(`DeepSeek Bar is already installed at ${destination}. Use the app's built-in updater, or quit it and run: deepseek-bar install --replace`);
  }
  if (destinationExists && appIsRunning()) {
    throw new Error('Quit DeepSeek Bar before replacing it, then run this command again. The installer will not terminate the app for you.');
  }

  const tempDir = await fs.mkdtemp(path.join(os.tmpdir(), 'deepseek-bar-npm-'));
  const stagedApp = path.join(applicationsDir, `.DeepSeek Bar.stage-${crypto.randomUUID()}.app`);
  const backupApp = path.join(applicationsDir, `.DeepSeek Bar.backup-${crypto.randomUUID()}.app`);
  let backupCreated = false;
  try {
    execFileSync('/usr/bin/ditto', ['-x', '-k', archivePath, tempDir], { stdio: 'inherit' });
    const extractedApp = path.join(tempDir, APP_NAME);
    const plistPath = path.join(extractedApp, 'Contents', 'Info.plist');
    const executablePath = path.join(extractedApp, 'Contents', 'MacOS', 'DeepSeekBar');
    if (!(await exists(plistPath)) || !(await exists(executablePath))) {
      throw new Error('The app archive is missing the expected macOS app bundle.');
    }
    const bundleId = readPlistValue(plistPath, 'CFBundleIdentifier');
    const bundleVersion = readPlistValue(plistPath, 'CFBundleShortVersionString');
    if (bundleId !== BUNDLE_ID || bundleVersion !== packageInfo.version) {
      throw new Error(`App metadata mismatch (bundle ${bundleId}, version ${bundleVersion}).`);
    }
    await fs.access(executablePath, constants.X_OK);
    await fs.cp(extractedApp, stagedApp, { recursive: true, errorOnExist: true, force: false });

    if (destinationExists) {
      await fs.rename(destination, backupApp);
      backupCreated = true;
    }
    try {
      await fs.rename(stagedApp, destination);
    } catch (error) {
      if (backupCreated) {
        await fs.rename(backupApp, destination);
        backupCreated = false;
      }
      throw error;
    }
    if (backupCreated) {
      await fs.rm(backupApp, { recursive: true, force: true });
      backupCreated = false;
    }
  } finally {
    await fs.rm(tempDir, { recursive: true, force: true });
    await fs.rm(stagedApp, { recursive: true, force: true });
    if (backupCreated && !(await exists(destination))) {
      await fs.rename(backupApp, destination);
    }
  }

  process.stdout.write(`Installed DeepSeek Bar ${packageInfo.version} to ${destination}\n`);
  process.stdout.write('Opening the app…\n');
  const opener = spawn('/usr/bin/open', [destination], { detached: true, stdio: 'ignore' });
  opener.unref();
  process.stdout.write('If macOS blocks the unsigned app, Control-click it in Finder and choose “Open”. The installer does not change Gatekeeper settings.\n');
}

async function main() {
  const [command, ...args] = process.argv.slice(2);
  if (!command || command === '--help' || command === '-h') {
    usage();
    return;
  }
  if (command !== 'install') {
    usage();
    throw new Error(`Unknown command: ${command}`);
  }
  const unknown = args.filter((arg) => arg !== '--replace');
  if (unknown.length) throw new Error(`Unknown option: ${unknown[0]}`);
  await install({ replace: args.includes('--replace') });
}

main().catch((error) => {
  process.stderr.write(`deepseek-bar: ${error.message}\n`);
  process.exitCode = 1;
});
