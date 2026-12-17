'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { test } = require('node:test');

const { assertCacheRecordIsSignedByKey } = require('./confirm-signed-cache-record.js');

const STORE_PATH = '/nix/store/pw4n0kqaj19qsa1jqm7yp34q3a9c6bhc-dev-tools-1.7.2';
const CONTENT_HASH = 'sha256:0ajxfrnyjj4y5wpyxbnmjinj5vx4hkvkg8xb4l2vpqzqb5ljdwf3';
const REFERENCE = 'r5gq55lq81cqlxsmja9a6zm0wmh77my1-iana-etc-20251215';

function generateNamedKeyPair(name) {
  const { publicKey, privateKey } = crypto.generateKeyPairSync('ed25519');
  const rawPublicKey = publicKey.export({ format: 'der', type: 'spki' }).subarray(-32);
  return { name, privateKey, namedPublicKey: `${name}:${rawPublicKey.toString('base64')}` };
}

function buildSignedRecordText(keyPair, { storePath = STORE_PATH, contentHash = CONTENT_HASH } = {}) {
  const signedMessage = `1;${storePath};${contentHash};128;/nix/store/${REFERENCE}`;
  const signature = crypto.sign(null, Buffer.from(signedMessage), keyPair.privateKey).toString('base64');
  return [
    `StorePath: ${storePath}`,
    'URL: nar/example.nar.zst',
    `NarHash: ${contentHash}`,
    'NarSize: 128',
    `References: ${REFERENCE}`,
    `Sig: ${keyPair.name}:${signature}`,
    '',
  ].join('\n');
}

const projectKey = generateNamedKeyPair('project.example-1');

test('accepts a record signed by the project key', () => {
  const recordText = buildSignedRecordText(projectKey);
  assert.doesNotThrow(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, projectKey.namedPublicKey));
});

test('rejects a record whose content hash was changed after signing', () => {
  const recordText = buildSignedRecordText(projectKey).replace(CONTENT_HASH, 'sha256:0000000000000000000000000000000000000000000000000000');
  assert.throws(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, projectKey.namedPublicKey), /no signature matches/);
});

test('rejects a record whose references were changed after signing', () => {
  const recordText = buildSignedRecordText(projectKey).replace(`References: ${REFERENCE}`, 'References: ');
  assert.throws(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, projectKey.namedPublicKey), /no signature matches/);
});

test('rejects a record signed by another key, even under the project key name', () => {
  const otherKey = generateNamedKeyPair(projectKey.name);
  const recordText = buildSignedRecordText(otherKey);
  assert.throws(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, projectKey.namedPublicKey), /no signature matches/);
});

test('rejects a validly signed record for another result', () => {
  const recordText = buildSignedRecordText(projectKey, { storePath: '/nix/store/8y62r6fi8zznm9wi6msdgxmihg80y815-other-1.0' });
  assert.throws(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, projectKey.namedPublicKey), /another result/);
});

test('rejects a record without a signature', () => {
  const recordText = buildSignedRecordText(projectKey).replace(/^Sig: .*\n/m, '');
  assert.throws(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, projectKey.namedPublicKey), /no signature matches/);
});

test('rejects a malformed public key', () => {
  const recordText = buildSignedRecordText(projectKey);
  assert.throws(() => assertCacheRecordIsSignedByKey(recordText, STORE_PATH, 'not-a-key'), /public key/);
});
