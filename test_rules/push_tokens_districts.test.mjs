// Firestore security rules tests for `push_tokens` (adoption updates and
// admin alerts) and the `district` field on pets and lostfound.
// Run: cd test_rules && npm install && npm test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails, assertSucceeds, initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, addDoc, collection, serverTimestamp,
} from 'firebase/firestore';

let env;
const db = (uid) => (uid ? env.authenticatedContext(uid, { email_verified: true }) : env.unauthenticatedContext()).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-mauzanimo',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8181 },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore();
    await setDoc(doc(f, 'users/alice'), { name: 'Alice', role: 'adopter' });
    await setDoc(doc(f, 'users/bob'), { name: 'Bob', role: 'adopter' });
    await setDoc(doc(f, 'users/super'), { name: 'Sue', role: 'superAdmin' });
    await setDoc(doc(f, 'push_tokens/bob'), { tokens: ['t-bob'], lang: 'en', updatedAt: new Date() });
    await setDoc(doc(f, 'pets/p1'), {
      name: 'Rex', type: 'Dog', location: 'Moka', uploadedBy: 'alice', status: 'available', createdAt: new Date(0),
    });
  });
});

const tokens = (over = {}) => ({ tokens: ['t1'], lang: 'fr', updatedAt: serverTimestamp(), ...over });

describe('push_tokens', () => {
  test('any signed-in user can register their own phone', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), 'push_tokens/alice'), tokens()));
    await assertSucceeds(setDoc(doc(db('alice'), 'push_tokens/alice'), tokens({ tokens: ['t1', 't2', 't3', 't4', 't5'] })));
  });

  test('nobody else can read or write them', async () => {
    await assertFails(setDoc(doc(db('alice'), 'push_tokens/bob'), tokens()));
    await assertFails(getDoc(doc(db('alice'), 'push_tokens/bob')));
    await assertFails(getDoc(doc(db(null), 'push_tokens/bob')));
    await assertFails(setDoc(doc(db(null), 'push_tokens/x'), tokens()));
    await assertSucceeds(getDoc(doc(db('bob'), 'push_tokens/bob')));
  });

  test('the document shape is enforced', async () => {
    const ref = doc(db('alice'), 'push_tokens/alice');
    await assertFails(setDoc(ref, tokens({ tokens: [] })));
    await assertFails(setDoc(ref, tokens({ tokens: ['1', '2', '3', '4', '5', '6'] })));
    await assertFails(setDoc(ref, tokens({ tokens: [''] })));
    await assertFails(setDoc(ref, tokens({ tokens: ['x'.repeat(1025)] })));
    await assertFails(setDoc(ref, tokens({ tokens: 'abc' })));
    await assertFails(setDoc(ref, tokens({ lang: 'de' })));
    await assertFails(setDoc(ref, tokens({ updatedAt: new Date(0) })));
    await assertFails(setDoc(ref, tokens({ role: 'admin' })));
  });

  test('owners and super admins can delete', async () => {
    await assertFails(deleteDoc(doc(db('alice'), 'push_tokens/bob')));
    await assertSucceeds(deleteDoc(doc(db('super'), 'push_tokens/bob')));
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'push_tokens/alice'), { tokens: ['t'], lang: 'en', updatedAt: new Date() }));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'push_tokens/alice')));
  });
});

describe('district on pets and lostfound', () => {
  const pet = (extra = {}) => ({
    name: 'Rex', type: 'Dog', location: 'Grand Baie', description: 'Friendly',
    age: '2 years', gender: 'Male', vaccinated: true, sterilized: false, dewormed: true,
    status: 'available', contact: '57123456', uploadedBy: 'alice', isUserUpload: true,
    createdAt: serverTimestamp(), ...extra,
  });

  test('a known district key is accepted on create', async () => {
    await assertSucceeds(addDoc(collection(db('alice'), 'pets'), pet({ district: 'riviere_du_rempart' })));
    await assertSucceeds(addDoc(collection(db('alice'), 'lostfound'), {
      userId: 'alice', type: 'Lost', location: 'Curepipe', district: 'plaines_wilhems', createdAt: serverTimestamp(),
    }));
  });

  test('unknown districts are refused', async () => {
    await assertFails(addDoc(collection(db('alice'), 'pets'), pet({ district: 'Grand Baie' })));
    await assertFails(addDoc(collection(db('alice'), 'pets'), pet({ district: 7 })));
    await assertFails(addDoc(collection(db('alice'), 'lostfound'), { userId: 'alice', type: 'Lost', district: 'atlantis' }));
  });

  test('owners can set or change the district', async () => {
    await assertSucceeds(updateDoc(doc(db('alice'), 'pets/p1'), { district: 'moka', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('alice'), 'pets/p1'), { district: 'nowhere', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('bob'), 'pets/p1'), { district: 'moka', updatedAt: serverTimestamp() }));
  });
});
