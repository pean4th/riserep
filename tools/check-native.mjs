// Runs storage regressions with real Android JSON sources and in-memory preferences.
// Requires Node.js, a JDK, Android SDK sources, and a Kotlin compiler.
import fs from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const sdk = process.env.ANDROID_SDK_ROOT || process.env.ANDROID_HOME ||
  path.join(os.homedir(), 'AppData/Local/Android/sdk');
const kotlin = process.env.KOTLIN_HOME ||
  'C:/Program Files/Android/Android Studio/plugins/Kotlin/kotlinc';
const javaHome = process.env.JAVA_HOME || 'C:/Program Files/Android/Android Studio/jbr';
const exe = name => path.join(javaHome, 'bin', name + (process.platform === 'win32' ? '.exe' : ''));
const output = path.join(root, 'tmp/native-checks');
const classes = path.join(output, 'classes');
await fs.mkdir(classes, { recursive: true });
const sourceFolders = (await fs.readdir(path.join(sdk, 'sources'))).sort();
let jsonSources;
for (const folder of sourceFolders) {
  const candidate = path.join(sdk, 'sources', folder, 'org/json');
  if (await fs.stat(candidate).then(s => s.isDirectory()).catch(() => false)) {
    jsonSources = candidate;
    break;
  }
}
if (!jsonSources) throw new Error('Install Android SDK Sources using SDK Manager.');
const javaFiles = [];
for (const name of await fs.readdir(jsonSources)) {
  if (!name.endsWith('.java')) continue;
  // Remove Android-only annotations; JSON implementation stays unchanged.
  const source = (await fs.readFile(path.join(jsonSources, name), 'utf8'))
    .replace(/^import (?:static )?(?:android\.|libcore\.).*;\r?\n/gm, '')
    .replace(/@SystemApi\([^)]*\)/g, '')
    .replace(/@(?:UnsupportedAppUsage|NonNull|Nullable)\b/g, '');
  const target = path.join(output, name);
  await fs.writeFile(target, source);
  javaFiles.push(target);
}
function run(command, args) {
  const result = spawnSync(command, args, { cwd: root, stdio: 'inherit', windowsHide: true });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}
run(exe('javac'), ['-d', classes, ...javaFiles]);
const stdlib = path.join(kotlin, 'lib/kotlin-stdlib.jar');
run(exe('java'), ['-cp', path.join(kotlin, 'lib/*'),
  'org.jetbrains.kotlin.cli.jvm.K2JVMCompiler',
  '-no-stdlib', '-no-reflect', '-classpath', [classes, stdlib].join(path.delimiter),
  '-d', classes,
  path.join(root, 'android/app/src/main/kotlin/com/example/riserep/AlarmStorage.kt'),
  path.join(root, 'test/native/AndroidStorageFake.kt'),
  path.join(root, 'test/native/AlarmStorageChecks.kt')]);
run(exe('java'), ['-cp', [classes, stdlib].join(path.delimiter),
  'com.example.riserep.AlarmStorageChecksKt']);
