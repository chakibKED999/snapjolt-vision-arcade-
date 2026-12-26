'use strict';
const el = id => document.getElementById(id);
const panel = el('panel');
const message = el('message');
const tr = (en, fr) => document.documentElement.lang === 'fr' ? fr : en;

async function auth(action, data) {
  const url = panel.dataset.auth + ':' + action + '?key=' + encodeURIComponent(panel.dataset.key);
  const response = await fetch(url, {
    method: 'POST', headers: {'Content-Type': 'application/json'},
    credentials: 'omit', body: JSON.stringify(data), redirect: 'error'
  });
  if (!response.ok) throw new Error('auth');
  return response.json();
}

async function run(reset) {
  const email = el('email').value.trim();
  if (!el('email').reportValidity()) return;
  if (!reset && !el('pass').reportValidity()) return;
  if (!reset && !el('confirm').checked) {
    message.textContent = tr('Check the confirmation box first.', 'Coche la case de confirmation.');
    return;
  }
  el('erase').disabled = el('reset').disabled = true;
  message.textContent = tr('Verifying…', 'Vérification…');
  try {
    if (reset) {
      await auth('sendOobCode', {email, requestType: 'PASSWORD_RESET'});
      message.textContent = tr('Check your email for a reset link.', 'Consulte tes e-mails.');
      return;
    }
    const user = await auth('signInWithPassword', {
      email, password: el('pass').value, returnSecureToken: true
    });
    el('pass').value = '';
    if (!user.idToken) throw new Error('auth');
    const response = await fetch('/v1/me', {
      method: 'DELETE', headers: {Authorization: 'Bearer ' + user.idToken}, redirect: 'error'
    });
    if (!response.ok || !(await response.json()).deleted) throw new Error('erase');
    panel.hidden = true;
    message.textContent = tr('Your SnapJolt account and game data have been deleted.',
      'Ton compte SnapJolt et tes données de jeu ont été supprimés.');
  } catch {
    message.textContent = tr('Could not complete your request. Check your details and connection, then retry or contact support.',
      'Demande non traitée. Vérifie tes informations et ta connexion. Réessaie ou contacte le support.');
  } finally {
    el('pass').value = '';
    el('erase').disabled = el('reset').disabled = false;
  }
}

el('reset').addEventListener('click', () => run(true));
el('erase').addEventListener('click', () => run(false));
