/**
 * Click by Chris Tools : relais vers Discord
 *
 * Reçoit les demandes d'aide (tickets) et les statistiques anonymes envoyées
 * par l'outil, ainsi que les demandes du formulaire du site
 * (https://christophe939.github.io), les vérifie, puis les transmet aux
 * webhooks Discord.
 * Les liens des webhooks restent secrets : ils sont enregistrés dans
 * Cloudflare (Settings > Variables and Secrets), jamais dans le code public.
 *
 *   WEBHOOK_TICKETS : salon des demandes d'aide (un salon forum est conseillé :
 *                     chaque demande y devient un post)
 *   WEBHOOK_STATS   : salon privé des statistiques
 *
 * Le relais n'enregistre rien et ne transmet jamais l'adresse IP à Discord.
 * Guide d'installation : relais/README.md
 */

const VERSION = '1.2.0';
const MAX_BODY = 32 * 1024;
const LIMITS = {
  ticket: { max: 5, windowMs: 60 * 60 * 1000 },   // 5 demandes par heure et par connexion
  stat: { max: 120, windowMs: 60 * 60 * 1000 },   // 120 statistiques par heure et par connexion
};
const AVATAR = 'https://raw.githubusercontent.com/christophe939/ClickByChris-Tools/main/assets/icon.png';
const NAME = 'Click by Chris Tools';
// Site des clients : seule cette adresse peut envoyer une demande depuis un navigateur
const SITE_ORIGIN = 'https://christophe939.github.io';
const SITE_CORS = {
  'access-control-allow-origin': SITE_ORIGIN,
  'access-control-allow-methods': 'POST, OPTIONS',
  'access-control-allow-headers': 'content-type',
  'access-control-max-age': '86400',
  vary: 'Origin',
};
const hits = new Map();

export default {
  async fetch(request, env) {
    const site = request.headers.get('origin') === SITE_ORIGIN;
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: site ? SITE_CORS : {} });
    const res = await handle(request, env, site);
    if (site) for (const [k, v] of Object.entries(SITE_CORS)) res.headers.set(k, v);
    return res;
  },
};

async function handle(request, env, site) {
    if (request.method === 'GET') {
      return new Response(`Relais Click by Chris Tools ${VERSION} : en ligne.\n`, {
        headers: { 'content-type': 'text/plain; charset=utf-8' },
      });
    }
    if (request.method !== 'POST') return reply(405, 'methode');
    if (!site && !String(request.headers.get('x-cbc-client') || '').startsWith('ClickByChris-Tools/')) return reply(403, 'client');

    const raw = await request.text();
    if (raw.length > MAX_BODY) return reply(413, 'trop_long');
    let body;
    try { body = JSON.parse(raw); } catch { return reply(400, 'json'); }
    if (!body || typeof body !== 'object') return reply(400, 'json');

    const type = body.type;
    if (!Object.prototype.hasOwnProperty.call(LIMITS, type)) return reply(400, 'type');
    // Le site n'envoie que des demandes d'aide ; le champ caché « website » piège les robots
    if (site && type !== 'ticket') return reply(400, 'type');
    if (site && body.ticket && typeof body.ticket === 'object' && body.ticket.website) return reply(200, '', { ref: newRef() });
    if (site) body.app = { version: 'site' };
    const ip = request.headers.get('cf-connecting-ip') || 'inconnue';
    if (isLimited(`${type}:${ip}`, LIMITS[type])) return reply(429, 'trop_de_demandes');

    const hook = type === 'ticket' ? env.WEBHOOK_TICKETS : env.WEBHOOK_STATS;
    if (!hook || !/^https?:\/\//.test(hook)) return reply(503, 'relais_non_configure');

    const ref = type === 'ticket' ? newRef() : '';
    const payload = type === 'ticket' ? buildTicket(body, ref) : buildStat(body);
    if (!payload) return reply(400, 'champs');

    let res;
    try { res = await postDiscord(hook, payload); } catch { return reply(502, 'discord_injoignable'); }
    if (res.status === 429) return reply(503, 'discord_occupe');
    if (!res.ok) return reply(502, 'discord', { status: res.status });
    return reply(200, '', type === 'ticket' ? { ref } : {});
}

// ---------- Réponses et limites ----------

function reply(status, error, extra = {}) {
  const data = Object.assign({ ok: status === 200 }, error ? { error } : {}, extra);
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8' },
  });
}

// Limite simple en mémoire (par instance du relais) : suffisante contre les abus courants
function isLimited(key, { max, windowMs }) {
  const now = Date.now();
  if (hits.size > 5000) hits.clear();
  const list = (hits.get(key) || []).filter((t) => now - t < windowMs);
  if (list.length >= max) { hits.set(key, list); return true; }
  list.push(now);
  hits.set(key, list);
  return false;
}

function newRef() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = crypto.getRandomValues(new Uint8Array(5));
  return 'T-' + Array.from(bytes, (b) => chars[b % chars.length]).join('');
}

// ---------- Nettoyage des champs ----------

function text(value, max) {
  if (typeof value !== 'string') return '';
  return value.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '').replace(/\r\n?/g, '\n').trim().slice(0, max);
}

function oneLine(value, max) {
  return text(value, max * 2).replace(/\s+/g, ' ').trim().slice(0, max);
}

// Libellé sûr pour les statistiques : lettres, chiffres et ponctuation simple
// (sans « : » ni « / », donc aucun lien possible)
function label(value, max) {
  return oneLine(value, max * 2).replace(/[^\p{L}\p{N} .,;'’()\-+&]/gu, '').replace(/\s+/g, ' ').trim().slice(0, max);
}

function int(value, min, max) {
  const n = Number(value);
  return Number.isFinite(n) ? Math.min(max, Math.max(min, Math.round(n))) : 0;
}

function appInfo(app) {
  const a = app && typeof app === 'object' ? app : {};
  const version = (label(a.version, 30) || '?').replace(/^v/i, '');
  return { version, demo: a.demo === true };
}

// ---------- Messages Discord ----------

function buildTicket(body, ref) {
  const t = body.ticket && typeof body.ticket === 'object' ? body.ticket : {};
  const message = text(t.message, 3000);
  const contact = oneLine(t.contact, 150);
  if (message.length < 5 || !contact) return null;
  const name = oneLine(t.name, 60) || 'Anonyme';
  const category = oneLine(t.category, 60) || 'Non précisé';
  const app = appInfo(body.app);

  const embeds = [{
    title: `Demande d'aide ${ref}`,
    description: message,
    color: 0xffde59,
    fields: [
      { name: 'Client', value: name, inline: true },
      { name: 'Répondre à', value: contact, inline: true },
      { name: 'Problème', value: category, inline: true },
    ],
    footer: { text: app.version === 'site' ? 'Site Click by Chris' : `${NAME} ${app.version}${app.demo ? ' · mode démo' : ''}` },
    timestamp: new Date().toISOString(),
  }];

  const pc = t.pc && typeof t.pc === 'object' ? t.pc : null;
  if (pc) {
    const lines = [];
    const add = (name, value) => { const v = oneLine(value, 140); if (v) lines.push(`**${name}** : ${v}`); };
    add('Windows', pc.windows);
    add('Appareil', pc.device);
    add('Type', pc.type);
    add('Processeur', pc.cpu);
    add('Mémoire', pc.ram);
    add('Carte graphique', pc.gpu);
    add('Stockage', pc.storage);
    const checks = (Array.isArray(pc.checks) ? pc.checks : []).slice(0, 12).map((c) => oneLine(c, 220)).filter(Boolean);
    if (checks.length) lines.push('', '**Bilan de santé et conseils**', ...checks);
    const errors = (Array.isArray(pc.errors) ? pc.errors : []).slice(0, 8).map((e) => oneLine(e, 180)).filter(Boolean);
    if (errors.length) lines.push('', '**Erreurs pendant la session**', ...errors.map((e) => `• ${e}`));
    if (lines.length) embeds.push({ title: 'Infos du PC', description: lines.join('\n').slice(0, 3500), color: 0x339be4 });
  }

  return {
    username: NAME,
    avatar_url: AVATAR,
    thread_name: `${ref} · ${category} · ${name}`.slice(0, 100),
    embeds,
    allowed_mentions: { parse: [] },
  };
}

function buildStat(body) {
  const app = appInfo(body.app);
  const demo = app.demo ? ' · 🧪 démo' : '';
  let line = '';
  if (body.event === 'launch') {
    const parts = [label(body.windows, 90), body.laptop === true ? 'portable' : (body.laptop === false ? 'PC fixe' : ''),
      label(body.cpu, 70), label(body.ram, 40), label(body.gpu, 70)].filter(Boolean);
    line = `🚀 **Lancement** · v${app.version}${demo}${parts.length ? ' · ' + parts.join(' · ') : ''}`;
  } else if (body.event === 'task') {
    const task = label(body.task, 80);
    if (!task) return null;
    const ok = int(body.ok, 0, 10000);
    const warn = int(body.warn, 0, 10000);
    const err = int(body.error, 0, 10000);
    const skip = int(body.skip, 0, 10000);
    const icon = err > 0 ? '❌' : (warn > 0 ? '⚠️' : '✅');
    const counts = [`${ok} réussie(s)`];
    if (warn) counts.push(`${warn} avertissement(s)`);
    if (err) counts.push(`${err} échec(s)`);
    if (skip) counts.push(`${skip} ignorée(s)`);
    line = `${icon} **${task}** · ${counts.join(', ')} · ${duration(int(body.seconds, 0, 86400))} · v${app.version}${demo}`;
  } else {
    return null;
  }
  return { username: NAME, avatar_url: AVATAR, content: line.slice(0, 1900), allowed_mentions: { parse: [] } };
}

function duration(s) {
  if (s < 60) return `${s} s`;
  const m = Math.floor(s / 60);
  if (m < 60) return `${m} min ${s % 60} s`;
  return `${Math.floor(m / 60)} h ${m % 60} min`;
}

// Envoi au webhook. Si le salon n'est pas un forum, Discord refuse « thread_name » :
// on renvoie alors le message sans créer de post.
async function postDiscord(hook, payload) {
  const url = hook + (hook.includes('?') ? '&' : '?') + 'wait=true';
  const send = (data) => fetch(url, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(data),
  });
  let res = await send(payload);
  if (res.status === 400 && payload.thread_name) {
    const { thread_name: _ignored, ...rest } = payload;
    res = await send(rest);
  }
  return res;
}
