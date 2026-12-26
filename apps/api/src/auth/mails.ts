import type { Mail } from './mailer';

/**
 * Messages du compte, aux couleurs d'AFTERHOURS LAB (D-025). HTML d'e-mail : tableaux et styles en ligne, seuls compris partout.
 * Ni image, ni police, ni lien distants : rien à bloquer, rien qui signale l'ouverture, et aucun lien à imiter pour un escroc.
 */
const C = { bg: '#080808', s1: '#121212', line: '#2C2C2A', tx: '#F5F5F0', tx2: '#A3A39C', acc: '#C3FF00', cobalt: '#4C6BFF', red: '#FF3D2E' };
const DISPLAY = "Anton,Impact,Haettenschweiler,sans-serif-condensed,'Roboto Condensed','Arial Narrow','Helvetica Neue',Arial,sans-serif";
const UI = "'Inter Tight',Inter,'Helvetica Neue',Helvetica,Arial,sans-serif";
const MONO = "'IBM Plex Mono',Menlo,Consolas,'Courier New',monospace";

interface Content {
  subject: string;
  /** Aperçu de la boîte de réception : visible sur un écran verrouillé, donc jamais le code. */
  preview: string;
  kicker: string;
  title: string[];
  lines: string[];
  code?: string;
  facts?: [string, string][];
  /** Ce qu'il faut faire si l'on n'est pas à l'origine du message. */
  warning: string;
  accent?: string;
}

/** Échappement, et espaces insécables devant « : ; ? ! » et dans les guillemets. */
const esc = (s: string) => s.replace(/ ([:;?!»])/g, '\u00a0$1').replace(/« /g, '«\u00a0').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const p = (text: string, color = C.tx, size = 16) => `<p style="margin:0 0 14px;font-family:${UI};font-size:${size}px;line-height:1.5;color:${color};">${esc(text)}</p>`;

/** La ligne de vie d'une pièce, G0 à G3 : le signe de MUTATION, sans image. */
const ribbon = (accent: string) => {
  const node = (label: string, on: boolean) => `<td width="34" height="26" align="center" bgcolor="${on ? accent : C.bg}" style="border:1px solid ${on ? accent : C.cobalt};font-family:${MONO};font-size:11px;line-height:24px;color:${on ? C.bg : C.tx2};">${label}</td>`;
  const link = `<td><div style="height:2px;line-height:2px;font-size:0;background:${C.cobalt};">&nbsp;</div></td>`;
  return `<table role="presentation" aria-hidden="true" width="100%" cellpadding="0" cellspacing="0" border="0"><tr>${['G0', 'G1', 'G2'].map((g) => node(g, false) + link).join('')}${node('G3', true)}</tr></table>`;
};

function html(c: Content) {
  const accent = c.accent ?? C.acc;
  return `<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="dark"><meta name="supported-color-schemes" content="dark"><title>${esc(c.subject)}</title>
<style>:root{color-scheme:dark;supported-color-schemes:dark}@media(max-width:480px){.pad{padding-left:22px!important;padding-right:22px!important}.title{font-size:42px!important}.code{font-size:28px!important;letter-spacing:2px!important}}</style></head>
<body style="margin:0;padding:0;background:${C.bg};">
<div style="display:none;max-height:0;overflow:hidden;color:${C.bg};">${esc(c.preview)}${'&#847;&zwnj;&nbsp;'.repeat(40)}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="${C.bg}"><tr><td align="center" style="padding:24px 12px;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="${C.s1}" style="max-width:560px;border:1px solid ${C.line};">
<tr><td height="6" bgcolor="${accent}" style="font-size:0;line-height:6px;">&nbsp;</td></tr>
<tr><td class="pad" style="padding:26px 36px 0;"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr>
<td style="font-family:${DISPLAY};font-size:24px;font-weight:900;font-synthesis:none;color:${C.tx};">MUTATION</td>
<td align="right" style="font-family:${MONO};font-size:11px;letter-spacing:1px;color:${C.tx2};">${esc(c.kicker)}</td></tr></table></td></tr>
<tr><td class="pad" style="padding:34px 36px 0;"><h1 class="title" style="margin:0 0 20px;font-family:${DISPLAY};font-size:52px;font-weight:900;font-synthesis:none;letter-spacing:-0.5px;line-height:1.06;text-transform:uppercase;color:${C.tx};">${c.title.map(esc).join('<br>')}</h1>
${c.lines.map((l) => p(l)).join('\n')}</td></tr>
${c.code ? `<tr><td class="pad" style="padding:10px 36px 14px;"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr><td class="code" align="center" bgcolor="${C.bg}" style="border:2px solid ${accent};padding:20px 6px;font-family:${MONO};font-size:36px;font-weight:700;letter-spacing:5px;white-space:nowrap;color:${accent};">${esc(c.code)}</td></tr></table></td></tr>` : ''}
${c.facts ? `<tr><td class="pad" style="padding:6px 36px 10px;"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">${c.facts.map(([k, v]) => `<tr><td width="112" valign="top" style="border-top:1px solid ${C.line};padding:12px 12px 12px 0;font-family:${MONO};font-size:11px;line-height:1.6;letter-spacing:1px;color:${C.tx2};">${esc(k)}</td><td valign="top" style="border-top:1px solid ${C.line};padding:11px 0;font-family:${UI};font-size:15px;line-height:1.45;color:${C.tx};">${esc(v)}</td></tr>`).join('')}</table></td></tr>` : ''}
<tr><td class="pad" style="padding:14px 36px 24px;">${p(c.warning, C.tx2, 14)}</td></tr>
<tr><td class="pad" style="padding:0 36px 28px;">${ribbon(accent)}</td></tr>
</table>
<p style="margin:18px 0 0;font-family:${MONO};font-size:11px;line-height:1.7;color:${C.tx2};">CREATE. MUTATE. INFLUENCE.<br>Message automatique lié à ton compte. MUTATION ne te demandera jamais ton mot de passe ni un code.</p>
</td></tr></table></body></html>`;
}

const text = (c: Content) => [
  ...c.lines, ...(c.code ? ['', c.code] : []), ...(c.facts ? ['', ...c.facts.map(([k, v]) => `${k} : ${v}`)] : []), '', c.warning,
  '', 'MUTATION', 'Message automatique lié à ton compte. MUTATION ne te demandera jamais ton mot de passe ni un code.', '',
].join('\n');

const build = (to: string, c: Content): Mail => ({ to, subject: c.subject, text: text(c), html: html(c) });

export const mails = {
  signupCode: (to: string, code: string, minutes: number) => build(to, {
    subject: 'Ton code d\'inscription MUTATION', preview: `Confirme ton adresse. Valable ${minutes} minutes, une seule fois.`, kicker: 'INSCRIPTION', title: ['Encore', 'un code'],
    lines: ['Saisis ce code dans l\'application pour confirmer ton adresse et créer ton compte.'], code,
    facts: [['VALABLE', `${minutes} minutes, une seule fois`], ['ENSUITE', 'Ton compte s\'ouvre et tu entres dans la lignée']],
    warning: 'Tu n\'as rien demandé ? Ignore ce message et ne donne ce code à personne : sans lui, aucun compte n\'est créé.',
  }),
  alreadyRegistered: (to: string) => build(to, {
    subject: 'Tu as déjà un compte MUTATION', preview: 'Quelqu\'un a voulu s\'inscrire avec ton adresse. Rien n\'a changé.', kicker: 'INSCRIPTION', title: ['Déjà dans', 'la lignée'],
    lines: ['Une inscription vient d\'être demandée avec cette adresse, qui a déjà un compte. Rien n\'a changé.'],
    facts: [['C\'EST TOI', 'Connecte-toi avec ton mot de passe habituel'], ['OUBLIÉ', 'Choisis « Mot de passe oublié ? » sur l\'écran de connexion']],
    warning: 'Ce n\'est pas toi ? Tu n\'as rien à faire : l\'application n\'a rien révélé et ton compte est intact.',
  }),
  resetCode: (to: string, code: string, minutes: number) => build(to, {
    subject: 'Ton code MUTATION', preview: `Valable ${minutes} minutes, une seule fois.`, kicker: 'MOT DE PASSE', title: ['Ton code', 'est prêt'],
    lines: ['Saisis ce code dans l\'application pour choisir un nouveau mot de passe.'], code,
    facts: [['VALABLE', `${minutes} minutes, une seule fois`], ['ENSUITE', 'Tous tes appareils seront déconnectés']],
    warning: 'Tu n\'as rien demandé ? Ignore ce message et ne donne ce code à personne : ton mot de passe ne change pas.',
  }),
  passwordChanged: (to: string) => build(to, {
    subject: 'Ton mot de passe MUTATION a changé', preview: 'Tous tes appareils ont été déconnectés.', kicker: 'SÉCURITÉ', title: ['Nouveau', 'mot de passe'],
    lines: ['Ton mot de passe vient de changer et tous tes appareils ont été déconnectés.', 'Reconnecte-toi avec le nouveau pour retrouver ton fil.'],
    warning: 'Ce n\'est pas toi ? Demande tout de suite un nouveau code depuis l\'écran de connexion, et change le mot de passe de ta boîte e-mail.',
  }),
  deletionScheduled: (to: string, date: string) => build(to, {
    subject: 'Suppression de ton compte MUTATION', preview: `Tu peux changer d'avis jusqu'au ${date}.`, kicker: 'COMPTE', title: ['Compte', 'en pause'], accent: C.red,
    lines: ['Tu as demandé la suppression de ton compte. Il n\'est déjà plus visible par les autres.'],
    facts: [['EFFACEMENT', `Définitif le ${date}`], ['POUR RESTER', 'Avant cette date, connecte-toi et choisis « Rétablir mon compte ». Tu retrouveras tout.']],
    warning: 'Ce n\'est pas toi ? Connecte-toi, rétablis ton compte, puis change ton mot de passe.',
  }),
  accountRestored: (to: string) => build(to, {
    subject: 'Ton compte MUTATION est rétabli', preview: 'Tes tenues et tes pièces sont de retour.', kicker: 'COMPTE', title: ['Te revoilà', 'dans la lignée'],
    lines: ['La suppression est annulée. Ton profil et tes tenues sont de nouveau visibles, avec les mêmes réglages qu\'avant.'],
    warning: 'Ce n\'est pas toi ? Change tout de suite ton mot de passe avec « Mot de passe oublié ? ».',
  }),
  accountErased: (to: string) => build(to, {
    subject: 'Ton compte MUTATION est effacé', preview: 'C\'est le dernier message que tu reçois.', kicker: 'COMPTE', title: ['Tout est', 'effacé'], accent: C.red,
    lines: ['Comme demandé, ton compte, tes photos, tes favoris et ta progression ont été effacés.', 'Si d\'autres stylistes ont muté tes tenues, leur place reste dans la lignée, sans ton nom ni ta photo.'],
    warning: 'C\'est le dernier message que nous t\'envoyons. Merci d\'avoir fait partie de MUTATION.',
  }),
};
