// Confirms that the shared Nix cache holds a record for a result, signed by
// the project's cache key, without needing Nix.
//
// Usage: node confirm-signed-cache-record.js <cache-url> <public-key> <store-path>
//   <public-key> is "name:base64", as in Nix's trusted-public-keys.
//
// Exits 0 when the record exists and its signature matches the key, 1 otherwise.
'use strict';

const crypto = require('node:crypto');

const ED25519_PUBLIC_KEY_DER_PREFIX = Buffer.from('302a300506032b6570032100', 'hex');
const STORE_HASH_LENGTH = 32;
const REQUEST_TIMEOUT_MS = 20000;

function parseCacheRecordFields(recordText) {
  const fields = {};
  for (const line of recordText.split('\n')) {
    const separatorIndex = line.indexOf(': ');
    if (separatorIndex <= 0) continue;
    const name = line.slice(0, separatorIndex);
    (fields[name] ||= []).push(line.slice(separatorIndex + 2));
  }
  return fields;
}

function readSingleRecordField(fields, name) {
  const values = fields[name];
  if (!values || values.length !== 1) {
    throw new Error(`the record must have exactly one ${name} field`);
  }
  return values[0];
}

// The text Nix signs for a record: its path, content hash, size and references.
function buildSignedMessageForRecord(fields) {
  const storePath = readSingleRecordField(fields, 'StorePath');
  const storeDirectory = storePath.slice(0, storePath.lastIndexOf('/'));
  const references = (fields.References?.[0] || '')
    .split(' ')
    .filter(Boolean)
    .map((reference) => `${storeDirectory}/${reference}`)
    .join(',');
  const contentHash = readSingleRecordField(fields, 'NarHash');
  const contentSize = readSingleRecordField(fields, 'NarSize');
  return `1;${storePath};${contentHash};${contentSize};${references}`;
}

function parseNamedPublicKey(namedPublicKey) {
  const separatorIndex = namedPublicKey.indexOf(':');
  if (separatorIndex <= 0) {
    throw new Error('the public key must look like "name:base64"');
  }
  const rawKey = Buffer.from(namedPublicKey.slice(separatorIndex + 1), 'base64');
  if (rawKey.length !== 32) {
    throw new Error('the public key is not a 32-byte Ed25519 key');
  }
  return {
    name: namedPublicKey.slice(0, separatorIndex),
    key: crypto.createPublicKey({
      key: Buffer.concat([ED25519_PUBLIC_KEY_DER_PREFIX, rawKey]),
      format: 'der',
      type: 'spki',
    }),
  };
}

// Throws with the reason when the record is not a record for storePath signed
// by namedPublicKey.
function assertCacheRecordIsSignedByKey(recordText, storePath, namedPublicKey) {
  const fields = parseCacheRecordFields(recordText);
  if (readSingleRecordField(fields, 'StorePath') !== storePath) {
    throw new Error('the record is for another result');
  }
  const publicKey = parseNamedPublicKey(namedPublicKey);
  const signedMessage = Buffer.from(buildSignedMessageForRecord(fields));
  const hasValidSignature = (fields.Sig || []).some((namedSignature) => {
    const separatorIndex = namedSignature.indexOf(':');
    if (namedSignature.slice(0, separatorIndex) !== publicKey.name) return false;
    const signature = Buffer.from(namedSignature.slice(separatorIndex + 1), 'base64');
    return crypto.verify(null, signedMessage, publicKey.key, signature);
  });
  if (!hasValidSignature) {
    throw new Error(`no signature matches the key ${publicKey.name}`);
  }
}

async function fetchCacheRecordText(cacheUrl, storePath) {
  const storeHash = storePath.slice(storePath.lastIndexOf('/') + 1, storePath.lastIndexOf('/') + 1 + STORE_HASH_LENGTH);
  const response = await fetch(`${cacheUrl}/${storeHash}.narinfo`, {
    signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
  });
  if (!response.ok) {
    throw new Error(`the cache has no record (HTTP ${response.status})`);
  }
  return response.text();
}

async function confirmSignedCacheRecordFromCommandLine(commandLineArguments) {
  const [cacheUrl, namedPublicKey, storePath] = commandLineArguments;
  if (!cacheUrl || !namedPublicKey || !storePath) {
    console.error('Usage: node confirm-signed-cache-record.js <cache-url> <public-key> <store-path>');
    return 1;
  }
  try {
    const recordText = await fetchCacheRecordText(cacheUrl, storePath);
    assertCacheRecordIsSignedByKey(recordText, storePath, namedPublicKey);
    console.log(`Signed record confirmed in the cache: ${storePath}`);
    return 0;
  } catch (error) {
    console.error(`Could not confirm ${storePath}: ${error.message}`);
    return 1;
  }
}

module.exports = { assertCacheRecordIsSignedByKey };

if (require.main === module) {
  confirmSignedCacheRecordFromCommandLine(process.argv.slice(2)).then((exitCode) => {
    process.exitCode = exitCode;
  });
}
