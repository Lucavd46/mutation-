import { Injectable, Logger } from '@nestjs/common';
import { createTransport, type Transporter } from 'nodemailer';

export interface Mail { to: string; subject: string; text: string }

const isDev = () => ['development', 'test', undefined].includes(process.env.NODE_ENV);

/**
 * Envoi par SMTP (`SMTP_URL`, `MAIL_FROM`) : n'importe quel fournisseur convient, aucun n'est choisi (D-055).
 * Sans `SMTP_URL`, le message est écrit dans le journal en développement seulement, jamais ailleurs :
 * il contient un code qui ouvre le compte.
 */
@Injectable()
export class Mailer {
  private readonly log = new Logger('Mail');
  private transport?: Transporter;

  /** Ne lève jamais : l'action qui déclenche le message est déjà faite. */
  async send(mail: Mail): Promise<void> {
    const url = process.env.SMTP_URL;
    if (!url) {
      if (isDev()) this.log.warn(`SMTP_URL absent, message non envoyé.\nÀ : ${mail.to}\nObjet : ${mail.subject}\n\n${mail.text}`);
      else this.log.error(`SMTP_URL absent : « ${mail.subject} » n'a pas été envoyé`);
      return;
    }
    try {
      this.transport ??= createTransport(url);
      await this.transport.sendMail({ from: process.env.MAIL_FROM ?? 'MUTATION <no-reply@localhost>', ...mail });
    } catch (e) { this.log.error(`« ${mail.subject} » non envoyé : ${(e as Error).message}`); }
  }
}
