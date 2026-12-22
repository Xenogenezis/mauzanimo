'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  ADMIN_KINDS,
  clip,
  langOf,
  buildUserNotification,
  buildAdminNotification,
  adminRecipients,
  tokensOf,
} = require('../user_push');

test('adoption stage text matches the app, in the reader language', () => {
  assert.deepEqual(buildUserNotification('adoption_stage', { stage: 'trial', petName: 'Rex' }, 'en'), {
    title: 'Adoption update',
    body: 'Your trial period with Rex has started.',
  });
  assert.equal(
    buildUserNotification('adoption_stage', { stage: 'completed', petName: 'Mimi' }, 'fr').body,
    "Félicitations ! L'adoption de Mimi est finalisée.",
  );
  assert.equal(
    buildUserNotification('adoption_stage', { stage: 'weird', petName: '' }, 'mfe').body,
    'To demann pou to zanimo finn sanze.',
  );
});

test('sighting text names the animal', () => {
  assert.equal(
    buildUserNotification('sighting', { animalType: 'Dog' }, 'en').body,
    'Someone may have seen your dog. Tap to see the sighting.',
  );
  assert.match(buildUserNotification('sighting', {}, 'fr').body, /votre animal/);
});

test('unknown type and language fall back', () => {
  assert.deepEqual(buildUserNotification('other', null, 'de'), {
    title: 'Notification',
    body: 'You have a new update.',
  });
  assert.equal(langOf('mfe'), 'mfe');
  assert.equal(langOf(undefined), 'en');
});

test('admin alerts describe the submission', () => {
  assert.deepEqual(buildAdminNotification('adoption', { adopterName: 'Ana', petName: 'Rex' }, 'en'), {
    title: 'New adoption request',
    body: 'Ana wants to adopt Rex.',
  });
  assert.equal(
    buildAdminNotification('report', { reason: 'animal_welfare' }, 'en').body,
    'A user reported: animal welfare',
  );
  assert.equal(
    buildAdminNotification('rescue', { animalType: 'cat', location: 'Grand Baie' }, 'fr').body,
    'Cat à Grand Baie.',
  );
  assert.equal(buildAdminNotification('pet', {}, 'mfe').body, 'Enn itilizater finn met enn zanimo. Verifye li silvouple.');
  assert.equal(buildAdminNotification('submission', { name: 'Bella' }, 'en').body, 'Bella was shared from a post. Please check with the owner.');
  for (const kind of ADMIN_KINDS) {
    for (const lang of ['en', 'fr', 'mfe']) {
      const n = buildAdminNotification(kind, {}, lang);
      assert.ok(n.title && n.body && !/\{\w+\}/.test(n.body), `${kind}/${lang}`);
    }
  }
});

test('clip trims and shortens free text', () => {
  assert.equal(clip('  a \n b  '), 'a b');
  assert.equal(clip('x'.repeat(100), 10).length, 10);
  assert.equal(clip(42), '');
});

test('only admins are alerted, never the creator', () => {
  const users = [
    { id: 'a', role: 'admin' },
    { id: 's', role: 'superAdmin' },
    { id: 'v', role: 'volunteer' },
    { id: 'u', role: 'user' },
  ];
  assert.deepEqual(adminRecipients(users, 's'), ['a']);
  assert.deepEqual(adminRecipients(users, undefined), ['a', 's']);
});

test('tokens are cleaned and capped', () => {
  assert.deepEqual(tokensOf({ tokens: ['t1', '', 3, 't2'] }), ['t1', 't2']);
  assert.deepEqual(tokensOf({ tokens: ['1', '2', '3', '4', '5', '6'] }).length, 5);
  assert.deepEqual(tokensOf(undefined), []);
});
