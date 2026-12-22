'use strict';

// Phase 2 of rescue alerts: a phone notification for volunteers/rescuers
// when a rescue request is posted inside the area they chose.
//
// The app writes rescue_subscribers/{uid} (area, radius, device tokens) only
// when a rescuer switches on "phone notifications". That document is
// readable by its owner alone; this function reads it with the Admin SDK.
//
// Deploy: firebase deploy --only functions   (needs the Blaze plan)

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const { matchDistanceKm, buildNotification, isDeadTokenError, MAX_TOKENS } = require('./rescue_push');

admin.initializeApp();

// The Firestore database is in eur3 (Europe multi-region).
const REGION = 'europe-west1';

exports.notifyNearbyRescuers = functions
  .region(REGION)
  .runWith({ memory: '256MB', timeoutSeconds: 60, maxInstances: 5 })
  .firestore.document('rescue_reports/{reportId}')
  .onCreate(async (snap, context) => {
    const db = admin.firestore();
    const data = snap.data() || {};
    const geo = data.geo;
    const report = {
      status: data.status || 'pending',
      urgency: data.urgency || 'medium',
      animalType: data.animalType || '',
      location: data.location || '',
      reporterId: data.reporterId || '',
      lat: geo && typeof geo.latitude === 'number' ? geo.latitude : null,
      lng: geo && typeof geo.longitude === 'number' ? geo.longitude : null,
    };
    // No map pin: nobody can be matched by distance.
    if (report.lat === null || report.lng === null) return null;

    const subsSnap = await db.collection('rescue_subscribers').where('enabled', '==', true).get();
    if (subsSnap.empty) return null;

    // The role decides who may take rescues; never trust the subscriber doc.
    const userRefs = subsSnap.docs.map((d) => db.collection('users').doc(d.id));
    const userSnaps = await db.getAll(...userRefs);
    const roleOf = new Map(userSnaps.map((u) => [u.id, u.exists ? u.get('role') : null]));

    let sent = 0;
    let failed = 0;
    await Promise.all(
      subsSnap.docs.map(async (doc) => {
        const s = doc.data();
        const sub = {
          uid: doc.id,
          enabled: s.enabled,
          lat: s.geo && typeof s.geo.latitude === 'number' ? s.geo.latitude : null,
          lng: s.geo && typeof s.geo.longitude === 'number' ? s.geo.longitude : null,
          radiusKm: s.radiusKm,
          urgentOnly: s.urgentOnly,
          tokens: Array.isArray(s.tokens) ? s.tokens.filter((t) => typeof t === 'string').slice(0, MAX_TOKENS) : [],
        };
        const km = matchDistanceKm(report, sub, roleOf.get(doc.id));
        if (km === null) return;

        const res = await admin.messaging().sendEachForMulticast({
          tokens: sub.tokens,
          notification: buildNotification(report, km, s.lang),
          data: { type: 'rescue', reportId: context.params.reportId },
          android: { priority: 'high', notification: { channelId: 'rescue_alerts' } },
        });
        sent += res.successCount;
        failed += res.failureCount;

        // Forget tokens FCM says are gone (app uninstalled, token rotated).
        const dead = sub.tokens.filter((_, i) => {
          const r = res.responses[i];
          return !r.success && r.error && isDeadTokenError(r.error.code);
        });
        if (dead.length > 0) {
          await doc.ref.update({ tokens: admin.firestore.FieldValue.arrayRemove(...dead) });
        }
      }),
    );

    functions.logger.info('rescue push', { reportId: context.params.reportId, sent, failed });
    return null;
  });

// ---------------------------------------------------------------------------
// Adoption updates and admin alerts
//
// PushTokenService in the app writes push_tokens/{uid} (device tokens and
// language) for every signed-in Android user. Owner-read only; read here
// with the Admin SDK.
// ---------------------------------------------------------------------------

const {
  ADMIN_ROLES,
  buildUserNotification,
  buildAdminNotification,
  adminRecipients,
  tokensOf,
} = require('./user_push');

/** Sends one notification to every phone of `uid`; drops dead tokens. */
async function sendToUser(db, uid, build, data, channelId) {
  const ref = db.collection('push_tokens').doc(uid);
  const snap = await ref.get();
  if (!snap.exists) return { sent: 0, failed: 0 };
  const tokens = tokensOf(snap.data(), MAX_TOKENS);
  if (tokens.length === 0) return { sent: 0, failed: 0 };

  const res = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: build(snap.get('lang')),
    data,
    android: { notification: { channelId } },
  });
  const dead = tokens.filter((_, i) => {
    const r = res.responses[i];
    return !r.success && r.error && isDeadTokenError(r.error.code);
  });
  if (dead.length > 0) {
    await ref.update({ tokens: admin.firestore.FieldValue.arrayRemove(...dead) });
  }
  return { sent: res.successCount, failed: res.failureCount };
}

// An in-app notification (adoption stage change, sighting of a lost pet)
// also goes to the reader's phone.
exports.pushInAppNotification = functions
  .region(REGION)
  .runWith({ memory: '256MB', timeoutSeconds: 60, maxInstances: 5 })
  .firestore.document('notifications/{notificationId}')
  .onCreate(async (snap, context) => {
    const n = snap.data() || {};
    if (typeof n.toUid !== 'string' || n.toUid.length === 0) return null;
    // Nobody needs a phone alert about their own action.
    if (n.fromUid && n.fromUid === n.toUid) return null;

    const result = await sendToUser(
      admin.firestore(),
      n.toUid,
      (lang) => buildUserNotification(n.type, n.params, lang),
      {
        type: 'notification',
        notificationId: context.params.notificationId,
        refCollection: typeof n.refCollection === 'string' ? n.refCollection : '',
        refId: typeof n.refId === 'string' ? n.refId : '',
      },
      'updates',
    );
    functions.logger.info('user push', { notificationId: context.params.notificationId, ...result });
    return null;
  });

/** Alerts every admin (except the creator) about a new submission. */
async function alertAdmins(kind, collection, docId, data, creatorUid) {
  const db = admin.firestore();
  const users = await db.collection('users').where('role', 'in', ADMIN_ROLES).get();
  const uids = adminRecipients(
    users.docs.map((u) => ({ id: u.id, role: u.get('role') })),
    creatorUid,
  );
  let sent = 0;
  let failed = 0;
  await Promise.all(
    uids.map(async (uid) => {
      const r = await sendToUser(
        db,
        uid,
        (lang) => buildAdminNotification(kind, data, lang),
        { type: 'admin', kind, collection, docId },
        'admin_alerts',
      );
      sent += r.sent;
      failed += r.failed;
    }),
  );
  functions.logger.info('admin alert', { kind, docId, admins: uids.length, sent, failed });
}

// collection -> [alert kind, field holding the creator's uid]
const ADMIN_ALERTS = {
  adoptions: ['adoption', 'adopterId'],
  fosters: ['foster', 'fosterUserId'],
  inquiries: ['inquiry', 'userId'],
  reports: ['report', 'reporterId'],
  pets: ['pet', 'uploadedBy'],
  pet_submissions: ['submission', 'submittedBy'],
  rescue_reports: ['rescue', 'reporterId'],
};

for (const [collection, [kind, ownerField]] of Object.entries(ADMIN_ALERTS)) {
  const name = `alertAdmins${kind.charAt(0).toUpperCase()}${kind.slice(1)}`;
  exports[name] = functions
    .region(REGION)
    .runWith({ memory: '256MB', timeoutSeconds: 60, maxInstances: 3 })
    .firestore.document(`${collection}/{docId}`)
    .onCreate(async (snap, context) => {
      const data = snap.data() || {};
      // Only listings from users need review; admins add pets themselves.
      // A shared listing was already reviewed when an admin published it.
      if (collection === 'pets' && (data.isUserUpload !== true || data.reviewedBy)) return null;
      await alertAdmins(kind, collection, context.params.docId, data, data[ownerField]);
      return null;
    });
}
