// The private key stays on the release Mac, outside every checkout and archive.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {createHash, createPublicKey, generateKeyPairSync, sign, verify} from 'node:crypto';
import {execFileSync} from 'node:child_process';

const root = fileURLToPath(new URL('../', import.meta.url));
const publicPath = path.join(root, 'tools/updater/public.pem');
const secret = path.join(os.homedir(), 'Library/Application Support/MajoRelease/desktop-ed25519.pem');
const site = path.join(root, 'site');
const pub = () => fs.readFileSync(publicPath, 'utf8');
const serial = () => Number(fs.readFileSync(path.join(root, 'tools/updater/build.txt'), 'utf8'));

export function envelope(data, signature, key = pub(), migration = false) {
  if (!verify(null, data, key, signature)) throw Error('Invalid release signature');
  const release = JSON.parse(data);
  if (!Number.isSafeInteger(release.serial) || release.serial < 1 ||
      !/^client-v\d+\.\d+\.\d+(-[a-z0-9.-]+)?$/.test(release.tag) ||
      !/^[0-9a-f]{40}$/.test(release.commit)) throw Error('Invalid desktop release');
  if (migration ? (release.kind !== 'migration' || release.serial !== 4) : release.kind != null)
    throw Error('Wrong desktop channel');
  if (release.route !== undefined && !/^[0-9a-f]{64}$/.test(release.route)) throw Error('Invalid piece digest');
  for (const platform of migration ? ['windows', 'macos'] : ['windows', 'macos', 'web']) {
    const file = release.files[platform];
    if (!Number.isSafeInteger(file.bytes) || file.bytes < 1 || file.bytes > 2 ** 31 ||
        !/^[0-9a-f]{64}$/.test(file.sha256)) throw Error('Missing release archive ' + platform);
    if (platform !== 'web' && !Object.keys(file.game).length) throw Error('Missing game ' + platform);
  }
  return JSON.stringify({data:data.toString('base64'), signature:signature.toString('base64')}) + '\n';
}

export function feed() {
  const data = fs.readFileSync(path.join(site,'release.json'));
  const sig = Buffer.from(fs.readFileSync(path.join(site,'release.sig'),'utf8').trim(),'base64');
  if (JSON.parse(data).serial !== serial()) throw Error('Release build number mismatch');
  return envelope(data, sig);
}

export function migrationFeed() {
  const b = fs.readFileSync(path.join(site,'migration.json'));
  const sig = Buffer.from(fs.readFileSync(path.join(site,'migration.sig'),'utf8').trim(),'base64');
  return envelope(b, sig, pub(), true);
}

function signMigration(dir, tag) {
  if (serial() !== 4 || tag !== 'client-v0.3.1-migration.1' || fs.existsSync(path.join(site,'migration.json')))
    throw Error('The one-time migration has already been published or is out of sequence');
  const current = JSON.parse(fs.readFileSync(path.join(site,'release.json')));
  const known = JSON.parse(fs.readFileSync(path.join(root,'tools/updater/legacy.json'))).find(g => g.version === 3);
  const commit = execFileSync('git',['rev-parse','HEAD'],{cwd:root,encoding:'utf8'}).trim();
  if (current.commit !== commit || current.serial !== 4) throw Error('Sign build 4 first');
  for (const target of ['windows','macos']) {
    const next = current.files[target].game;
    if (Object.keys(next).length !== Object.keys(known[target]).length ||
        Object.keys(next).some(n => next[n] !== known[target][n])) throw Error('Changed build 3 game');
  }
  const files = JSON.parse(execFileSync('python3',[path.join(root,'tools/updater/bridge.py'),dir],{encoding:'utf8'}));
  const b = Buffer.from(JSON.stringify({kind:'migration',tag,commit,serial:4,files},null,2)+'\n');
  const sig = sign(null, b, fs.readFileSync(secret));
  envelope(b, sig, pub(), true);
  fs.writeFileSync(path.join(site,'migration.json'), b, {flag:'wx'});
  fs.writeFileSync(path.join(site,'migration.sig'), sig.toString('base64')+'\n', {flag:'wx'});
  console.log('Verified migration for unchanged build 3 games');
}

function initKey() {
  if (fs.existsSync(publicPath)) throw Error('The desktop channel already has a key');
  fs.mkdirSync(path.dirname(secret), {recursive:true, mode:0o700});
  if (!fs.existsSync(secret)) {
    const {privateKey} = generateKeyPairSync('ed25519');
    fs.writeFileSync(secret, privateKey.export({type:'pkcs8',format:'pem'}), {flag:'wx',mode:0o600});
  }
  const pem = createPublicKey(fs.readFileSync(secret)).export({type:'spki',format:'pem'});
  fs.writeFileSync(publicPath, pem, {flag:'wx'});
  console.log('Desktop verification key ready. Keep the private key in secure local storage.');
}

async function publish(dir, tag) {
  const commit = execFileSync('git',['rev-parse','HEAD'],{cwd:root,encoding:'utf8'}).trim();
  const version = fs.readFileSync(path.join(root,'client/project.godot'),'utf8').match(/^config\/version="([^"]+)"/m)[1];
  if (!(tag === 'client-v'+version || tag.startsWith('client-v'+version+'-'))) throw Error('Wrong client version');
  const old = JSON.parse(fs.readFileSync(path.join(site,'release.json'),'utf8'));
  if (serial() <= (old.serial || 0)) throw Error('Increase tools/updater/build.txt before building');
  const release = {tag, commit, serial:serial(), files:{}};
  const sums = [];
  for (const kind of ['web','windows','macos']) {
    const name = 'majo-'+kind+'.zip';
    const file = path.join(dir,name);
    const h = createHash('sha256');
    for await (const chunk of fs.createReadStream(file)) h.update(chunk);
    const sha256 = h.digest('hex');
    const item = {bytes:fs.statSync(file).size, sha256};
    if (kind !== 'web') item.game = JSON.parse(execFileSync('python3',
      [path.join(root,'tools/updater/bundle.py'),'inventory', file, kind, commit], {encoding:'utf8'}));
    sums.push(sha256+'  '+name);
    release.files[kind] = item;
  }
  release.route = execFileSync('python3',[path.join(root,'tools/updater/parts.py'),dir],{encoding:'utf8'}).trim();
  const data = Buffer.from(JSON.stringify(release,null,2)+'\n');
  const sig = sign(null, data, fs.readFileSync(secret));
  envelope(data,sig);
  fs.writeFileSync(path.join(dir,'SHA256SUMS'),sums.join('\n')+'\n');
  fs.writeFileSync(path.join(site,'release.json'),data);
  fs.writeFileSync(path.join(site,'release.sig'),sig.toString('base64')+'\n');
  console.log('Signed',tag,'build',serial(),commit);
}

if (path.resolve(process.argv[1] || '') === fileURLToPath(import.meta.url)) {
  const [command, directory, tag] = process.argv.slice(2);
  if (command === 'init') initKey();
  else if (command === 'sign' && tag) await publish(directory,tag);
  else if (command === 'migration' && tag) signMigration(directory,tag);
  else if (command === 'verify') { feed(); migrationFeed(); console.log('Signed desktop and migration feeds OK'); }
  else throw Error('Expected init, sign <release-dir> <tag>, migration <dir> <tag>, or verify');
}
