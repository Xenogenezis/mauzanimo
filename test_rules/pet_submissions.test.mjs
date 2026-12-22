// Firestore security rules tests for `pet_submissions` (listings made from
// someone else's post) and `sourceUrl` on pets.
// Run: cd test_rules && npm install && npm test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  addDoc, collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';

let env;
const db = (uid, verified = true) =>
  (uid ? env.authenticatedContext(uid, { email_verified: verified }) : env.unauthenticatedContext()).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-mauzanimo',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8181 },
  });
});
after(() => env.cleanup());

const listing = (over = {}) => ({
  name: 'Bella', type: 'dogs', location: 'Moka', description: 'Sweet', imageUrl: '', age: '3 months',
  gender: 'Female', vaccinated: true, sterilized: false, dewormed: false, contact: '57123456',
  district: 'moka', sourceUrl: 'https://www.facebook.com/groups/1/posts/2/', ...over,
});
const submission = (over = {}) => ({ ...listing(), submittedBy: 'alice', createdAt: serverTimestamp(), ...over });
const pet = (over = {}) => ({
  ...listing(), status: 'available', uploadedBy: 'alice', isUserUpload: true, createdAt: serverTimestamp(), ...over,
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore();
    await setDoc(doc(f, 'users/alice'), { role: 'adopter' });
    await setDoc(doc(f, 'users/bob'), { role: 'adopter' });
    await setDoc(doc(f, 'users/vol'), { role: 'volunteer' });
    await setDoc(doc(f, 'users/admin'), { role: 'admin' });
    await setDoc(doc(f, 'pet_submissions/s1'), { ...listing(), submittedBy: 'alice', createdAt: new Date() });
  });
});

describe('pet_submissions', () => {
  test('a verified user can send one, as themselves', async () => {
    await assertSucceeds(addDoc(collection(db('alice'), 'pet_submissions'), submission()));
    await assertFails(addDoc(collection(db('bob'), 'pet_submissions'), submission()));
    await assertFails(addDoc(collection(db('alice', false), 'pet_submissions'), submission()));
    await assertFails(addDoc(collection(db(null), 'pet_submissions'), submission()));
  });

  test('only the sender and admins can read it', async () => {
    await assertSucceeds(getDoc(doc(db('alice'), 'pet_submissions/s1')));
    await assertSucceeds(getDocs(query(collection(db('alice'), 'pet_submissions'), where('submittedBy', '==', 'alice'))));
    await assertSucceeds(getDocs(collection(db('admin'), 'pet_submissions')));
    for (const uid of [null, 'bob', 'vol']) {
      await assertFails(getDoc(doc(db(uid), 'pet_submissions/s1')));
      await assertFails(getDocs(collection(db(uid), 'pet_submissions')));
    }
  });

  test('the shape is enforced and it cannot be changed afterwards', async () => {
    const c = collection(db('alice'), 'pet_submissions');
    await assertFails(addDoc(c, submission({ status: 'available' })));
    await assertFails(addDoc(c, submission({ reviewedBy: 'admin' })));
    await assertFails(addDoc(c, submission({ createdAt: new Date(0) })));
    await assertFails(addDoc(c, submission({ name: 'x'.repeat(81) })));
    await assertFails(updateDoc(doc(db('alice'), 'pet_submissions/s1'), { name: 'Rex' }));
  });

  test('the sender can withdraw it, others cannot', async () => {
    await assertFails(deleteDoc(doc(db('bob'), 'pet_submissions/s1')));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'pet_submissions/s1')));
  });

  test('only an admin can publish one', async () => {
    const publish = (uid) => {
      const f = db(uid);
      return writeBatch(f)
        .set(doc(f, 'pets/s1'), pet({ reviewedBy: 'admin' }))
        .delete(doc(f, 'pet_submissions/s1'))
        .commit();
    };
    await assertFails(publish('alice'));
    await assertSucceeds(publish('admin'));
  });
});

describe('sourceUrl on pets', () => {
  const add = (sourceUrl) => addDoc(collection(db('alice'), 'pets'), pet({ sourceUrl }));

  test('Facebook and Instagram links are accepted', async () => {
    await assertSucceeds(add('https://www.facebook.com/share/p/1AbC/'));
    await assertSucceeds(add('https://m.facebook.com/story.php?story_fbid=1&id=2'));
    await assertSucceeds(add('https://fb.watch/abc/'));
    await assertSucceeds(add('https://www.instagram.com/p/abc/'));
  });

  test('anything else is refused', async () => {
    await assertFails(add('https://evil.com/facebook.com/'));
    await assertFails(add('https://facebook.com.evil.com/'));
    await assertFails(add('https://notfacebook.com/'));
    await assertFails(add('https://facebook.com@evil.com/'));
    await assertFails(add('http://facebook.com/x'));
    await assertFails(add('javascript:alert(1)//https://facebook.com/'));
    await assertFails(add(7));
    await assertFails(add(`https://facebook.com/${'x'.repeat(500)}`));
  });

  test('the owner cannot swap the link later', async () => {
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'pets/p1'), { ...pet(), createdAt: new Date() }));
    await assertFails(updateDoc(doc(db('alice'), 'pets/p1'), { sourceUrl: 'https://fb.com/x' }));
    await assertSucceeds(updateDoc(doc(db('alice'), 'pets/p1'), { name: 'Rex' }));
  });
});
