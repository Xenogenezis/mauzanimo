// Email action handler for MauZanimo (Firebase Auth "custom action URL").
//
// Firebase emails link here as /v/?mode=...&oobCode=...&lang=...
// - verifyEmail: confirm the address, then send the person back to the app.
// - anything else (password reset, email change): hand over to Firebase's
//   own page, which has the forms for those.
'use strict';

(function () {
  // Public web API key (lib/firebase_options.dart, web). Not a secret.
  var API_KEY = 'AIzaSyD8wI9vcHpdCs2Y9-mcvDMiWF0x755iSKw';
  var FIREBASE_HANDLER = 'https://stray-pets-mu.firebaseapp.com/__/auth/action';
  var WEB_APP = 'https://stray-pets-mu.web.app/';
  // Opens the Android app (intent filter mauzanimo://verified in
  // AndroidManifest.xml); without the app, Chrome falls back to the website.
  var ANDROID_INTENT = 'intent://verified#Intent;scheme=mauzanimo;package=com.mauzanimo.app;' +
    'S.browser_fallback_url=' + encodeURIComponent(WEB_APP) + ';end';

  var TEXT = {
    en: {
      checking: 'Checking your link…',
      ok_title: 'Email verified',
      ok_body: 'Thank you! Your MauZanimo account is confirmed.',
      ok_body_android: 'Thank you! Your MauZanimo account is confirmed. Opening the app…',
      bad_title: 'This link no longer works',
      bad_body: 'It has expired or was already used. If you already confirmed your email, just open the app. Otherwise, send a new link from the app.',
      fail_title: 'Something went wrong',
      fail_body: 'We could not check your link. Please check your connection and try again.',
      open_app: 'Open the MauZanimo app',
      open_web: 'Continue on the website',
      retry: 'Try again',
    },
    fr: {
      checking: 'Vérification du lien…',
      ok_title: 'E-mail vérifié',
      ok_body: 'Merci ! Votre compte MauZanimo est confirmé.',
      ok_body_android: 'Merci ! Votre compte MauZanimo est confirmé. Ouverture de l’application…',
      bad_title: 'Ce lien ne fonctionne plus',
      bad_body: 'Il a expiré ou a déjà été utilisé. Si vous avez déjà confirmé votre e-mail, ouvrez simplement l’application. Sinon, demandez un nouveau lien depuis l’application.',
      fail_title: 'Un problème est survenu',
      fail_body: 'Impossible de vérifier votre lien. Vérifiez votre connexion et réessayez.',
      open_app: 'Ouvrir l’application MauZanimo',
      open_web: 'Continuer sur le site',
      retry: 'Réessayer',
    },
    mfe: {
      checking: 'Nou pe verifye to lien…',
      ok_title: 'Imel verifye',
      ok_body: 'Mersi! To kont MauZanimo finn konfirme.',
      ok_body_android: 'Mersi! To kont MauZanimo finn konfirme. Nou pe ouver aplikasion la…',
      bad_title: 'Sa lien la pa marse aster',
      bad_body: 'Li finn expire ouswa finn deza servi. Si to finn deza konfirm to imel, ouver aplikasion la. Sinon, avoy enn nouvo lien depi aplikasion la.',
      fail_title: 'Ena enn problem',
      fail_body: 'Pa finn kapav verifye to lien. Get to koneksion ek esey ankor.',
      open_app: 'Ouver aplikasion MauZanimo',
      open_web: 'Kontinye lor sit web la',
      retry: 'Esey ankor',
    },
  };

  var params = new URLSearchParams(window.location.search);
  var mode = params.get('mode');
  // Firebase's own page already confirmed the address and its "Continue"
  // button brought the person here (continue URL set by the app in
  // lib/utils/email_verification.dart).
  var continued = !mode && params.get('verified') === '1';

  if (mode !== 'verifyEmail' && !continued) {
    window.location.replace(FIREBASE_HANDLER + window.location.search);
    return;
  }

  // The website remembers the language chosen in the app (SharedPreferences
  // on web is localStorage); otherwise use the email's language.
  function pickLang() {
    var stored = null;
    try { stored = JSON.parse(window.localStorage.getItem('flutter.language')); } catch (e) { /* none */ }
    if (TEXT[stored]) return stored;
    // 'mfe' is three letters; regional codes such as 'fr-FR' keep the first part.
    var l = (params.get('lang') || '').toLowerCase().split(/[-_]/)[0];
    return TEXT[l] ? l : 'en';
  }

  var lang = pickLang();
  var t = TEXT[lang];
  var isAndroid = /Android/i.test(navigator.userAgent);
  document.documentElement.lang = lang === 'mfe' ? 'mfe' : lang;

  var el = function (id) { return document.getElementById(id); };
  var openApp = el('open-app');
  var openWeb = el('open-web');
  el('title').textContent = t.checking;
  openWeb.textContent = t.open_web;
  openApp.textContent = t.open_app;
  openApp.href = isAndroid ? ANDROID_INTENT : WEB_APP;

  function show(state, title, body) {
    el('icon').className = 'icon' + (state === 'ok' ? '' : ' err');
    el('icon').textContent = state === 'ok' ? '✓' : '!';
    el('title').textContent = title;
    el('body').textContent = body;
    // Phones get the app first; computers continue on the website.
    openApp.hidden = !isAndroid;
    openWeb.hidden = false;
  }

  function verify() {
    var code = params.get('oobCode');
    if (!code) {
      show('err', t.bad_title, t.bad_body);
      return;
    }
    fetch('https://identitytoolkit.googleapis.com/v1/accounts:update?key=' + API_KEY, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ oobCode: code }),
    })
      .then(function (res) {
        return res.json().then(function (data) { return { ok: res.ok, data: data }; });
      })
      .then(function (r) {
        if (r.ok) {
          succeeded();
          return;
        }
        var msg = (r.data && r.data.error && r.data.error.message) || '';
        if (/OOB_CODE|USER_DISABLED|USER_NOT_FOUND/.test(msg)) {
          show('err', t.bad_title, t.bad_body);
        } else {
          show('err', t.fail_title, t.fail_body);
        }
      })
      .catch(function () {
        show('err', t.fail_title, t.fail_body);
      });
  }

  function succeeded() {
    show('ok', t.ok_title, isAndroid ? t.ok_body_android : t.ok_body);
    // Try to switch to the app straight away; the button stays in case the
    // browser wants a tap first.
    if (isAndroid) window.location.href = ANDROID_INTENT;
  }

  if (continued) {
    succeeded();
  } else {
    verify();
  }
})();
