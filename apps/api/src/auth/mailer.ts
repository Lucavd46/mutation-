import { Injectable, Logger, OnApplicationBootstrap } from '@nestjs/common';
import { createTransport, type Transporter } from 'nodemailer';

export interface Mail { to: string; subject: string; text: string; html: string }

export const isDev = () => ['development', 'test', undefined].includes(process.env.NODE_ENV);
/** Machine elle-même ou service voisin de Docker Compose (nom sans point) : seul cas où le chiffrement est facultatif. */
const isLocal = (host: string) => !host.includes('.') || /^127\./.test(host);
const RETRY_MS = [2_000, 10_000];

/** `SMTP_URL` comprise et sans danger, ou la raison de la refuser. Ne reprend jamais l'adresse complète : elle contient la clé. */
export function smtpOptions(raw: string): { url: string; host: string } {
  let u: URL;
  try { u = new URL(raw); } catch { throw new Error('SMTP_URL illisible (attendu : smtps://identifiant:clé@serveur:465)'); }
  if (!['smtp:', 'smtps:'].includes(u.protocol) || !u.hostname) throw new Error('SMTP_URL doit commencer par smtps:// ou smtp://');
  // Sans cela, un intermédiaire réseau pourrait faire passer la clé et les codes en clair (port 587).
  if (u.protocol === 'smtp:' && !isLocal(u.hostname)) u.searchParams.set('requireTLS', 'true');
  return { url: u.toString(), host: `${u.hostname}:${u.port || (u.protocol === 'smtps:' ? 465 : 587)}` };
}

/** Réglage complet, ou la raison de le refuser. Renvoie le serveur. */
export function checkMailConfig(): string {
  const { host } = smtpOptions(process.env.SMTP_URL!);
  if (!isLocal(host.split(':')[0]) && !process.env.MAIL_FROM) throw new Error('MAIL_FROM manquant : le fournisseur refusera les messages');
  return host;
}

/**
 * Envoi par SMTP (`SMTP_URL`, `MAIL_FROM`) : Mailpit en local, Brevo ensuite (D-060).
 * Sans `SMTP_URL`, le message est écrit dans le journal en développement seulement, jamais ailleurs :
 * il contient un code qui ouvre le compte.
 */
@Injectable()
export class Mailer implements OnApplicationBootstrap {
  private readonly log = new Logger('Mail');
  private transport?: Transporter;

  /** Une mauvaise configuration se voit au démarrage, pas au premier mot de passe oublié. */
  onApplicationBootstrap() {
    if (process.env.NODE_ENV === 'test' || !process.env.SMTP_URL) return;
    void (async () => {
      try {
        const host = checkMailConfig();
        await this.client().verify();
        this.log.log(`Envoi des e-mails prêt (${host})`);
      } catch (e) { this.log.error(`E-mails indisponibles : ${(e as Error).message}`); }
    })();
  }

  private client() { return this.transport ??= createTransport(smtpOptions(process.env.SMTP_URL!).url); }

  /** Ne lève jamais : l'action qui déclenche le message est déjà faite. */
  async send(mail: Mail): Promise<void> {
    if (!process.env.SMTP_URL) {
      if (isDev()) this.log.warn(`SMTP_URL absent, message non envoyé.\nÀ : ${mail.to}\nObjet : ${mail.subject}\n\n${mail.text}`);
      else this.log.error(`SMTP_URL absent : « ${mail.subject} » n'a pas été envoyé`);
      return;
    }
    for (let attempt = 0; ; attempt++) {
      try {
        await this.client().sendMail({ from: process.env.MAIL_FROM || 'MUTATION <no-reply@mutation.invalid>', headers: { 'Auto-Submitted': 'auto-generated' }, ...mail });
        return;
      } catch (e) {
        // Refus définitif (5xx) : inutile d'insister. Coupure ou 4xx : le fournisseur demande de réessayer.
        const refused = ((e as { responseCode?: number }).responseCode ?? 0) >= 500;
        if (refused || attempt >= RETRY_MS.length) return this.log.error(`« ${mail.subject} » non envoyé : ${(e as Error).message}`);
        await new Promise((r) => setTimeout(r, RETRY_MS[attempt]).unref());
      }
    }
  }
}
