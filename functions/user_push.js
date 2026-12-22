'use strict';

// Pure helpers for the adoption-update and admin-alert push functions, kept
// free of Firebase so they can be unit tested with `npm test`.
//
// The user texts mirror lib/lang/strings_notify.dart and
// lib/utils/notification_text.dart in the app: change them together.

/** Roles that receive admin alerts: isAdmin() in firestore.rules. */
const ADMIN_ROLES = ['admin', 'superAdmin'];

const LANGS = ['en', 'fr', 'mfe'];

const STAGES = ['application', 'screening', 'meet_greet', 'trial', 'completed', 'rejected'];

const USER_TEXT = {
  en: {
    title_adoption_stage: 'Adoption update',
    stage_application: 'Your application for {pet} has been received.',
    stage_screening: 'Your application for {pet} is now being reviewed.',
    stage_meet_greet: 'Good news! A meet & greet with {pet} is being arranged.',
    stage_trial: 'Your trial period with {pet} has started.',
    stage_completed: 'Congratulations! The adoption of {pet} is complete.',
    stage_rejected: 'Your application for {pet} was not accepted. Open it to see why.',
    stage_other: 'Your application for {pet} has been updated.',
    unknown_pet: 'your pet',
    title_sighting: 'New sighting',
    sighting_body: 'Someone may have seen your {animal}. Tap to see the sighting.',
    animal_dog: 'dog',
    animal_cat: 'cat',
    animal_other: 'animal',
    title_generic: 'Notification',
    body_generic: 'You have a new update.',
  },
  fr: {
    title_adoption_stage: 'Suivi de votre adoption',
    stage_application: 'Votre demande pour {pet} a bien été reçue.',
    stage_screening: "Votre demande pour {pet} est en cours d'examen.",
    stage_meet_greet: "Bonne nouvelle ! Une rencontre avec {pet} est en cours d'organisation.",
    stage_trial: "Votre période d'essai avec {pet} a commencé.",
    stage_completed: "Félicitations ! L'adoption de {pet} est finalisée.",
    stage_rejected: "Votre demande pour {pet} n'a pas été retenue. Ouvrez-la pour en connaître le motif.",
    stage_other: 'Votre demande pour {pet} a été mise à jour.',
    unknown_pet: 'votre animal',
    title_sighting: 'Nouveau signalement',
    sighting_body: "Quelqu'un a peut-être vu votre {animal}. Touchez pour voir le signalement.",
    animal_dog: 'chien',
    animal_cat: 'chat',
    animal_other: 'animal',
    title_generic: 'Notification',
    body_generic: 'Vous avez du nouveau.',
  },
  mfe: {
    title_adoption_stage: 'Nouvel lor to adopsion',
    stage_application: 'Nou finn resevwar to demann pou {pet}.',
    stage_screening: 'Nou pe get to demann pou {pet}.',
    stage_meet_greet: 'Bon nouvel! Nou pe organiz enn rankont avek {pet}.',
    stage_trial: 'To period lesey avek {pet} finn koumanse.',
    stage_completed: 'Felisitasion! Adopsion {pet} finn fini.',
    stage_rejected: 'To demann pou {pet} pa finn aksepte. Ouver li pou trouv rezon.',
    stage_other: 'To demann pou {pet} finn sanze.',
    unknown_pet: 'to zanimo',
    title_sighting: 'Nouvo signalman',
    sighting_body: 'Kikenn kapav finn trouv to {animal}. Tap pou get signalman la.',
    animal_dog: 'lisien',
    animal_cat: 'sat',
    animal_other: 'zanimo',
    title_generic: 'Notifikasion',
    body_generic: 'Ena enn nouvo kitsoz pou twa.',
  },
};

// Admin alerts. Kinds match the collections the triggers watch.
const ADMIN_TEXT = {
  en: {
    adoption: ['New adoption request', '{who} wants to adopt {pet}.'],
    foster: ['New foster request', '{who} offered to foster {pet}.'],
    inquiry: ['New inquiry', '{who} asked about {pet}.'],
    report: ['New content report', 'A user reported: {what}'],
    submission: ['Shared listing to check', '{pet} was shared from a post. Please check with the owner.'],
    pet: ['New pet listing', '{pet} was listed by a user. Please review it.'],
    rescue: ['New rescue request', '{animal} at {where}.'],
    someone: 'Someone',
    a_pet: 'a pet',
    no_reason: 'no reason given',
    unknown_place: 'an unknown place',
  },
  fr: {
    adoption: ["Nouvelle demande d'adoption", '{who} souhaite adopter {pet}.'],
    foster: ["Nouvelle demande d'accueil", "{who} propose d'accueillir {pet}."],
    inquiry: ['Nouvelle demande', '{who} demande des informations sur {pet}.'],
    report: ['Nouveau signalement de contenu', 'Un utilisateur a signalé : {what}'],
    submission: ['Annonce partagée à vérifier', '{pet} vient d\'une publication. Merci de vérifier avec le propriétaire.'],
    pet: ['Nouvelle annonce', '{pet} a été publié par un utilisateur. Merci de vérifier.'],
    rescue: ['Nouvelle demande de sauvetage', '{animal} à {where}.'],
    someone: "Quelqu'un",
    a_pet: 'un animal',
    no_reason: 'aucun motif',
    unknown_place: 'un lieu inconnu',
  },
  mfe: {
    adoption: ['Nouvo demann adopsion', '{who} anvi adopte {pet}.'],
    foster: ['Nouvo demann foster', '{who} propoz pou gard {pet}.'],
    inquiry: ['Nouvo kestion', '{who} demann lor {pet}.'],
    report: ['Nouvo signalman kontni', 'Enn itilizater finn signal: {what}'],
    submission: ['Anons partaze pou verifye', '{pet} sorti dan enn pos. Verifye ar propriyeter-la silvouple.'],
    pet: ['Nouvo anons', 'Enn itilizater finn met {pet}. Verifye li silvouple.'],
    rescue: ['Nouvo demann sovtaz', '{animal} kot {where}.'],
    someone: 'Kikenn',
    a_pet: 'enn zanimo',
    no_reason: 'okenn rezon',
    unknown_place: 'enn plas inkoni',
  },
};

function langOf(lang) {
  return LANGS.includes(lang) ? lang : 'en';
}

/** Trims and shortens free text from a document for a notification line. */
function clip(value, max = 60) {
  if (typeof value !== 'string') return '';
  const s = value.replace(/\s+/g, ' ').trim();
  return s.length > max ? `${s.slice(0, max - 1).trimEnd()}…` : s;
}

function fill(template, values) {
  return template.replace(/\{(\w+)\}/g, (m, k) => (k in values ? values[k] : m));
}

/**
 * Phone notification for an in-app `notifications/{id}` document, in the
 * reader's language. Mirrors notificationTitle/notificationBody in the app.
 */
function buildUserNotification(type, params, lang) {
  const t = USER_TEXT[langOf(lang)];
  const p = params && typeof params === 'object' ? params : {};
  if (type === 'adoption_stage') {
    const stage = STAGES.includes(p.stage) ? p.stage : 'other';
    const pet = clip(p.petName) || t.unknown_pet;
    return { title: t.title_adoption_stage, body: fill(t[`stage_${stage}`], { pet }) };
  }
  if (type === 'sighting') {
    const kind = String(p.animalType || '').toLowerCase();
    const animal = t[`animal_${kind === 'dog' || kind === 'cat' ? kind : 'other'}`];
    return { title: t.title_sighting, body: fill(t.sighting_body, { animal }) };
  }
  return { title: t.title_generic, body: t.body_generic };
}

const ADMIN_KINDS = Object.keys(ADMIN_TEXT.en).filter((k) => Array.isArray(ADMIN_TEXT.en[k]));

/** Phone notification telling an admin about a new submission. */
function buildAdminNotification(kind, data, lang) {
  const t = ADMIN_TEXT[langOf(lang)];
  const d = data && typeof data === 'object' ? data : {};
  const [title, body] = t[kind] || t.report;
  const who =
    clip(d.adopterName) || clip(d.fosterUserName) || clip(d.applicantName) || clip(d.reporterName) || t.someone;
  const pet = clip(d.petName) || clip(d.name) || t.a_pet;
  const reason = typeof d.reason === 'string' ? d.reason.replace(/_/g, ' ') : '';
  const what = clip(reason) || clip(d.details) || clip(d.description) || t.no_reason;
  const animal = clip(d.animalType) || t.a_pet;
  const where = clip(d.location) || t.unknown_place;
  return {
    title,
    body: fill(body, { who, pet, what, animal: animal.charAt(0).toUpperCase() + animal.slice(1), where }),
  };
}

/** Admin uids to alert, from users docs ({id, role}), never the creator. */
function adminRecipients(users, creatorUid) {
  return users.filter((u) => ADMIN_ROLES.includes(u.role) && u.id !== creatorUid).map((u) => u.id);
}

/** Device tokens from a push_tokens doc, cleaned and capped. */
function tokensOf(doc, max = 5) {
  const t = doc && Array.isArray(doc.tokens) ? doc.tokens : [];
  return t.filter((x) => typeof x === 'string' && x.length > 0).slice(0, max);
}

module.exports = {
  ADMIN_ROLES,
  ADMIN_KINDS,
  STAGES,
  clip,
  langOf,
  buildUserNotification,
  buildAdminNotification,
  adminRecipients,
  tokensOf,
};
