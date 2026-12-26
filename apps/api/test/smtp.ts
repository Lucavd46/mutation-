import { createServer } from 'node:net';

export interface TestMail { to: string; subject: string; text: string; html: string; raw: string }

/** Ce qu'une messagerie affiche : objet et parties décodés. */
function parse(to: string, raw: string): TestMail {
  const bytes = (s: string) => s.replace(/=([0-9A-F]{2})/g, (_, h) => String.fromCharCode(parseInt(h, 16)));
  const utf8 = (s: string) => Buffer.from(s, 'latin1').toString('utf8');
  const part = (type: string) => {
    const m = new RegExp(`Content-Type: text/${type}[^]*?Content-Transfer-Encoding: (\\S+)\\n\\n([^]*?)\\n----`).exec(raw);
    if (!m) return '';
    return m[1] === 'base64' ? Buffer.from(m[2], 'base64').toString('utf8') : m[1] === 'quoted-printable' ? utf8(bytes(m[2].replace(/=\n/g, ''))) : m[2];
  };
  const subject = /^Subject: ([^]*?)\n(?! )/m.exec(raw)![1].replace(/\n /g, '')
    .replace(/=\?UTF-8\?B\?(.*?)\?=/gi, (_, x) => Buffer.from(x, 'base64').toString('utf8'))
    .replace(/=\?UTF-8\?Q\?(.*?)\?=/gi, (_, x) => utf8(bytes(x.replace(/_/g, ' '))));
  return { to, subject, text: part('plain'), html: part('html'), raw };
}
/** Serveur SMTP minimal : assez pour que le vrai client y dépose ses messages. */
export function smtpServer() {
  const mails: TestMail[] = [];
  const server = createServer((s) => {
    let to = '', data: string | null = null, buf = '';
    s.write('220 test\r\n');
    s.on('error', () => undefined);
    s.on('data', (chunk) => {
      buf += chunk;
      for (let i = buf.indexOf('\r\n'); i >= 0; i = buf.indexOf('\r\n')) {
        const line = buf.slice(0, i); buf = buf.slice(i + 2);
        if (data !== null) {
          if (line === '.') { mails.push(parse(to, data)); data = null; s.write('250 ok\r\n'); } else data += `${line}\n`;
        } else if (/^EHLO|^HELO/i.test(line)) s.write('250 test\r\n');
        else if (/^RCPT TO:<(.+)>/i.test(line)) { to = /<(.+?)>/.exec(line)![1]; s.write('250 ok\r\n'); }
        else if (/^DATA/i.test(line)) { data = ''; s.write('354 go\r\n'); }
        else if (/^QUIT/i.test(line)) { s.write('221 bye\r\n'); s.end(); }
        else s.write('250 ok\r\n');
      }
    });
  });
  return { server, mails };
}
