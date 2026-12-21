import { socket } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';

export interface MailCfg {
  preset: string;
  user: string;
  pass: string;
  imapHost: string;
  imapPort: number;
  smtpHost: string;
  smtpPort: number;
}

export interface MailHead {
  uid: number;
  from: string;
  fromAddr: string;
  subject: string;
  dateText: string;
  timeMs: number;
  seen: boolean;
  size: number;
}

export interface ImapResp {
  text: string;
  lits: string[];
}

export interface FetchedBody {
  text: string;
  html: boolean;
}

const READ_TIMEOUT: number = 20000;

export class Codec {
  static b64Enc(s: string): string {
    const enc: util.TextEncoder = new util.TextEncoder();
    const helper: util.Base64Helper = new util.Base64Helper();
    return helper.encodeToStringSync(enc.encodeInto(s));
  }

  static b64Dec(s: string): string {
    const clean: string = s.split('\r').join('').split('\n').join('').split(' ').join('').split('\t').join('');
    if (clean.length === 0) {
      return '';
    }
    let body: string = clean;
    while (body.length % 4 !== 0) {
      body += '=';
    }
    try {
      const helper: util.Base64Helper = new util.Base64Helper();
      const bytes: Uint8Array = helper.decodeSync(body);
      const dec: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return dec.decodeToString(bytes);
    } catch (err) {
      return '';
    }
  }

  static qpDec(s: string): string {
    let out: string = '';
    let i: number = 0;
    while (i < s.length) {
      const c: string = s.charAt(i);
      if (c === '=' && i + 2 < s.length) {
        const nx: string = s.charAt(i + 1);
        if (nx === '\r' || nx === '\n') {
          i += 2;
          if (nx === '\r' && i < s.length && s.charAt(i) === '\n') {
            i++;
          }
          continue;
        }
        const hex: string = s.substring(i + 1, i + 3);
        const v: number = parseInt(hex, 16);
        if (!Number.isNaN(v)) {
          out += String.fromCharCode(v);
          i += 3;
          continue;
        }
      }
      out += c;
      i++;
    }
    return Codec.utf8Fix(out);
  }

  static utf8Fix(s: string): string {
    let need: boolean = false;
    for (let i = 0; i < s.length; i++) {
      if (s.charCodeAt(i) > 127) {
        need = true;
        break;
      }
    }
    if (!need) {
      return s;
    }
    const bytes: Uint8Array = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) {
      bytes[i] = s.charCodeAt(i) & 0xFF;
    }
    try {
      const dec: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return dec.decodeToString(bytes);
    } catch (err) {
      return s;
    }
  }

  // =?UTF-8?B?xxxx?=  /  =?GBK?Q?...?=
  static headerDec(s: string): string {
    if (s.indexOf('=?') < 0) {
      return s;
    }
    let out: string = '';
    let i: number = 0;
    while (i < s.length) {
      const a: number = s.indexOf('=?', i);
      if (a < 0) {
        out += s.substring(i);
        break;
      }
      out += s.substring(i, a);
      const b: number = s.indexOf('?=', a + 2);
      if (b < 0) {
        out += s.substring(a);
        break;
      }
      const token: string = s.substring(a + 2, b);
      const parts: string[] = token.split('?');
      if (parts.length >= 3) {
        const enc: string = parts[1].toUpperCase();
        const data: string = parts.slice(2).join('?');
        let dec: string = data;
        if (enc === 'B') {
          dec = Codec.b64Dec(data);
        } else if (enc === 'Q') {
          dec = Codec.qpDec(data.split('_').join(' '));
        }
        out += dec;
      } else {
        out += s.substring(a, b + 2);
      }
      i = b + 2;
    }
    return out.split('\r').join('').split('\n').join('');
  }

  static htmlToText(s: string): string {
    let out: string = '';
    let inTag: boolean = false;
    for (let i = 0; i < s.length; i++) {
      const c: string = s.charAt(i);
      if (c === '<') {
        inTag = true;
        const close: number = s.indexOf('>', i);
        if (close > 0) {
          const tag: string = s.substring(i + 1, close).toLowerCase().trim();
          if (tag.indexOf('br') === 0 || tag.indexOf('/p') === 0 || tag.indexOf('/div') === 0 || tag.indexOf('/tr') === 0) {
            out += '\n';
          }
          i = close;
        }
        continue;
      }
      if (inTag) {
        continue;
      }
      out += c;
    }
    out = out.split('&nbsp;').join(' ')
      .split('&lt;').join('<')
      .split('&gt;').join('>')
      .split('&quot;').join('"')
      .split('&amp;').join('&');
    const lines: string[] = out.split('\n');
    const kept: string[] = [];
    for (let i = 0; i < lines.length; i++) {
      const t: string = lines[i].split('\r').join('').trim();
      if (t.length > 0) {
        kept.push(t);
      }
    }
    return kept.join('\n');
  }

  static parseDate(d: string): number {
    // 12-Dec-2026 09:24:00 +0800
    const months: string[] = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
    try {
      const s: string = d.trim();
      const sp: string[] = s.split(' ');
      if (sp.length < 5) {
        return 0;
      }
      const dd: number = parseInt(sp[0], 10);
      const mon: string = sp[1].substring(0, 3).toLowerCase();
      const mm: number = months.indexOf(mon);
      const yy: number = parseInt(sp[2], 10);
      const hhmm: string[] = sp[3].split(':');
      const zone: string = sp[4];
      if (mm < 0 || Number.isNaN(dd) || Number.isNaN(yy)) {
        return 0;
      }
      let sign: number = 1;
      let zoneMin: number = 0;
      if (zone.length === 5) {
        sign = zone.charAt(0) === '-' ? -1 : 1;
        zoneMin = (parseInt(zone.substring(1, 3), 10) * 60 + parseInt(zone.substring(3, 5), 10)) * sign;
      }
      const utc: number = Date.UTC(yy, mm, dd, parseInt(hhmm[0], 10), parseInt(hhmm[1], 10), parseInt(hhmm[2], 10));
      return utc - zoneMin * 60000;
    } catch (err) {
      return 0;
    }
  }

  static parseRfcDate(d: string): number {
    // Thu, 12 Dec 2026 09:24:00 +0800
    try {
      const s: string = d.trim();
      const comma: number = s.indexOf(',');
      const rest: string = comma >= 0 ? s.substring(comma + 1).trim() : s;
      const sp: string[] = rest.split(' ');
      if (sp.length < 4) {
        return 0;
      }
      const months: string[] = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
      const dd: number = parseInt(sp[0], 10);
      const mm: number = months.indexOf(sp[1].substring(0, 3).toLowerCase());
      const yy: number = parseInt(sp[2], 10);
      const hhmm: string[] = sp[3].split(':');
      if (mm < 0 || Number.isNaN(dd) || Number.isNaN(yy)) {
        return 0;
      }
      let zoneMin: number = 0;
      if (sp.length >= 5) {
        const zone: string = sp[4];
        if (zone.length === 5) {
          const sign: number = zone.charAt(0) === '-' ? -1 : 1;
          zoneMin = (parseInt(zone.substring(1, 3), 10) * 60 + parseInt(zone.substring(3, 5), 10)) * sign;
        }
      }
      const utc: number = Date.UTC(yy, mm, dd, parseInt(hhmm[0], 10), parseInt(hhmm[1], 10), 0);
      return utc - zoneMin * 60000;
    } catch (err) {
      return 0;
    }
  }
}

export class NetConn {
  private tcp: socket.TCPSocket | null = null;
  private tls: socket.TLSSocket | null = null;
  private str: string = '';
  private pos: number = 0;
  private errMsg: string = '';
  private closed: boolean = false;
  private host: string = '';
  private port: number = 993;

  private push(msg: ArrayBuffer): void {
    try {
      const dec: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      this.str += dec.decodeToString(new Uint8Array(msg));
    } catch (err) {
      // ignore decode errors
    }
  }

  async connectPlain(host: string, port: number, timeoutMs: number): Promise<void> {
    this.errMsg = '';
    this.closed = false;
    this.host = host;
    this.port = port;
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    const bindAddr: socket.NetAddress = { address: '0.0.0.0', port: 0, family: 1 };
    const addr: socket.NetAddress = { address: host, port: port, family: 1 };
    try {
      await tcp.bind(bindAddr);
      const tcpOpts: socket.TCPConnectOptions = { address: addr, timeout: timeoutMs };
      await tcp.connect(tcpOpts);
    } catch (e) {
      const be: BusinessError = e as BusinessError;
      try {
        await tcp.close();
      } catch (err0) {
        // ignore
      }
      throw new Error('连接 ' + host + ':' + port + ' 失败 (' + String(be.code) + ')');
    }
    tcp.on('message', (info: socket.SocketMessageInfo) => {
      this.push(info.message);
    });
    tcp.on('close', () => {
      this.closed = true;
    });
    tcp.on('error', (e: BusinessError) => {
      this.errMsg = '网络错误 ' + String(e.code);
    });
    this.tcp = tcp;
  }

  async startTls(timeoutMs: number): Promise<void> {
    const tcp: socket.TCPSocket | null = this.tcp;
    if (tcp === null) {
      throw new Error('未建立 TCP 连接');
    }
    try {
      tcp.off('message');
    } catch (err) {
      // ignore
    }
    try {
      tcp.off('close');
    } catch (err) {
      // ignore
    }
    try {
      tcp.off('error');
    } catch (err) {
      // ignore
    }
    const tls: socket.TLSSocket = socket.constructTLSSocketInstance(tcp);
    this.tls = tls;
    tls.on('message', (info: socket.SocketMessageInfo) => {
      this.push(info.message);
    });
    tls.on('close', () => {
      this.closed = true;
    });
    tls.on('error', (e: BusinessError) => {
      this.errMsg = '网络错误 ' + String(e.code);
    });
    const addr: socket.NetAddress = { address: this.host, port: this.port, family: 1 };
    const sec: socket.TLSSecureOptions = { protocols: socket.Protocol.TLSv1_2 };
    const opts: socket.TLSConnectOptions = { address: addr, secureOptions: sec, timeout: timeoutMs };
    try {
      await tls.connect(opts);
    } catch (e) {
      const be: BusinessError = e as BusinessError;
      try {
        await tls.close();
      } catch (err1) {
        // ignore
      }
      this.tls = null;
      throw new Error('TLS 握手失败 (' + String(be.code) + ')');
    }
  }

  async connect(host: string, port: number, timeoutMs: number): Promise<void> {
    await this.connectPlain(host, port, timeoutMs);
    await this.startTls(timeoutMs);
  }

  async send(s: string): Promise<void> {
    if (this.tls !== null) {
      await this.tls.send(s);
      return;
    }
    const tcp: socket.TCPSocket | null = this.tcp;
    if (tcp === null) {
      throw new Error('连接已关闭');
    }
    const opt: socket.TCPSendOptions = { data: s };
    await tcp.send(opt);
  }

  private sleep(ms: number): Promise<void> {
    return new Promise<void>((res: () => void) => {
      setTimeout(() => {
        res();
      }, ms);
    });
  }

  async readLine(ms: number): Promise<string> {
    const t0: number = Date.now();
    while (true) {
      const idx: number = this.str.indexOf('\r\n', this.pos);
      if (idx >= 0) {
        const line: string = this.str.substring(this.pos, idx);
        this.pos = idx + 2;
        return line;
      }
      if (this.errMsg.length > 0) {
        throw new Error(this.errMsg);
      }
      if (Date.now() - t0 > ms) {
        throw new Error('读取超时（' + Math.round(ms / 1000) + ' 秒）');
      }
      await this.sleep(20);
    }
  }

  async readExact(n: number, ms: number): Promise<string> {
    const t0: number = Date.now();
    while (true) {
      if (this.str.length - this.pos >= n) {
        const out: string = this.str.substring(this.pos, this.pos + n);
        this.pos += n;
        return out;
      }
      if (this.errMsg.length > 0) {
        throw new Error(this.errMsg);
      }
      if (Date.now() - t0 > ms) {
        throw new Error('读取数据超时');
      }
      await this.sleep(20);
    }
  }

  async close(): Promise<void> {
    if (this.tls !== null) {
      try {
        this.tls.off('message');
      } catch (err) {
        // ignore
      }
      try {
        await this.tls.close();
      } catch (err) {
        // ignore
      }
      this.tls = null;
    }
    const tcp: socket.TCPSocket | null = this.tcp;
    if (tcp !== null) {
      try {
        tcp.off('message');
      } catch (err) {
        // ignore
      }
      try {
        await tcp.close();
      } catch (err) {
        // ignore
      }
      this.tcp = null;
    }
  }
}

export class NetDiag {
  static async tcpProbe(host: string, port: number, ms: number): Promise<string> {
    const sock: socket.TCPSocket = socket.constructTCPSocketInstance();
    try {
      const bindAddr: socket.NetAddress = { address: '0.0.0.0', port: 0, family: 1 };
      await sock.bind(bindAddr);
      const addr: socket.NetAddress = { address: host, port: port, family: 1 };
      const opts: socket.TCPConnectOptions = { address: addr, timeout: ms };
      await sock.connect(opts);
      const ok: socket.SocketRemoteInfo = await sock.getRemoteAddress();
      await sock.close();
      return 'TCP 连接成功 → ' + ok.address + ':' + ok.port;
    } catch (e) {
      const be: BusinessError = e as BusinessError;
      try {
        await sock.close();
      } catch (err) {
        // ignore
      }
      return 'TCP 失败 (' + be.code + ') ' + be.message;
    }
  }

  static async greetProbe(host: string, port: number, ms: number): Promise<string> {
    const conn: NetConn = new NetConn();
    try {
      await conn.connect(host, port, ms);
      const line: string = await conn.readLine(ms);
      await conn.close();
      return '服务器问候：' + line;
    } catch (e) {
      await conn.close();
      return '问候读取失败：' + (e as Error).message;
    }
  }

}

export class ImapClient {
  private conn: NetConn = new NetConn();
  private tagN: number = 1;
  greeting: string = '';
  lastErr: string = '';

  private nextTag(): string {
    this.tagN++;
    return 'a' + String(this.tagN).padStart(3, '0');
  }

  async connect(host: string, port: number, timeoutMs: number): Promise<string> {
    await this.conn.connect(host, port, timeoutMs);
    this.greeting = await this.conn.readLine(READ_TIMEOUT);
    return this.greeting;
  }

  private async collect(tag: string, ms: number): Promise<ImapResp> {
    let out: string = '';
    const lits: string[] = [];
    while (true) {
      const line: string = await this.conn.readLine(ms);
      out += line;
      if (line.length > 0 && line.charAt(line.length - 1) === '}') {
        const lb: number = line.lastIndexOf('{');
        if (lb >= 0) {
          const n: number = Number(line.substring(lb + 1, line.length - 1));
          if (!Number.isNaN(n) && n > 0) {
            const lit: string = await this.conn.readExact(n, ms);
            lits.push(lit);
            out += '\u0001' + String(lits.length - 1) + '\u0001' + lit;
            await this.conn.readLine(ms);
            out += '\r\n';
            if (line.indexOf(tag + ' ') === 0) {
              // not possible, tag lines carry no literal
            }
            continue;
          }
        }
      }
      out += '\r\n';
      if (line.indexOf(tag + ' ') === 0) {
        const rest: string = line.substring(tag.length + 1).trim();
        let code: string = rest;
        const sp: number = rest.indexOf(' ');
        if (sp > 0) {
          code = rest.substring(0, sp);
        }
        code = code.toUpperCase();
        if (code === 'OK') {
          const r: ImapResp = { text: out, lits: lits };
          return r;
        }
        this.lastErr = sp > 0 ? rest.substring(sp + 1).trim() : '';
        throw new Error(code + ' ' + this.lastErr);
      }
    }
  }

  private async raw(text: string, ms: number): Promise<ImapResp> {
    const tag: string = this.nextTag();
    await this.conn.send(tag + ' ' + text + '\r\n');
    return await this.collect(tag, ms);
  }

  async capability(): Promise<string> {
    const r: ImapResp = await this.raw('CAPABILITY', READ_TIMEOUT);
    return r.text;
  }

  async login(user: string, pass: string): Promise<void> {
    const u: string = user.split('\\').join('\\\\').split('"').join('\\"');
    const p: string = pass.split('\\').join('\\\\').split('"').join('\\"');
    await this.raw('LOGIN "' + u + '" "' + p + '"', READ_TIMEOUT);
  }

  // XOAUTH2：Outlook / Office365 用 OAuth2 访问令牌登录
  async authXOAuth2(user: string, token: string): Promise<void> {
    const raw: string = 'user=' + user + '\u0001auth=Bearer ' + token + '\u0001\u0001';
    const b64: string = Codec.b64Enc(raw);
    const tag: string = this.nextTag();
    await this.conn.send(tag + ' AUTHENTICATE XOAUTH2 ' + b64 + '\r\n');
    let challenges: number = 0;
    const t0: number = Date.now();
    while (true) {
      const line: string = await this.conn.readLine(READ_TIMEOUT);
      if (line.length > 0 && line.charAt(0) === '+') {
        challenges++;
        if (challenges === 1) {
          await this.conn.send(b64 + '\r\n');
        } else {
          await this.conn.send('\r\n');
        }
        continue;
      }
      if (line.indexOf(tag + ' ') === 0) {
        const rest: string = line.substring(tag.length + 1).trim();
        let code: string = rest;
        const sp: number = rest.indexOf(' ');
        if (sp > 0) {
          code = rest.substring(0, sp);
        }
        code = code.toUpperCase();
        if (code === 'OK') {
          return;
        }
        this.lastErr = sp > 0 ? rest.substring(sp + 1).trim() : '';
        throw new Error(code + ' ' + this.lastErr);
      }
      if (Date.now() - t0 > READ_TIMEOUT) {
        throw new Error('OAuth2 认证超时');
      }
    }
  }

  // 163 / 126 / yeah need ID before SELECT
  async sendId(): Promise<void> {
    try {
      await this.raw('ID ("name" "wplite" "version" "1.0.0" "vendor" "ohwp" "contact" "rootrd")', READ_TIMEOUT);
    } catch (err) {
      // server may not support ID
    }
  }

  async selectInbox(): Promise<number> {
    const r: ImapResp = await this.raw('SELECT INBOX', READ_TIMEOUT);
    const lines: string[] = r.text.split('\r\n');
    let exists: number = 0;
    for (let i = 0; i < lines.length; i++) {
      const t: string = lines[i].trim();
      if (t.indexOf('* ') === 0 && t.toUpperCase().indexOf(' EXISTS') > 0) {
        const numText: string = t.substring(2, t.indexOf(' '));
        const n: number = Number(numText);
        if (!Number.isNaN(n)) {
          exists = n;
        }
      }
    }
    return exists;
  }

  async fetchHeads(exists: number, limit: number): Promise<MailHead[]> {
    const start: number = exists - limit + 1 > 0 ? exists - limit + 1 : 1;
    const r: ImapResp = await this.raw(
      'FETCH ' + String(start) + ':* (UID FLAGS INTERNALDATE RFC822.SIZE BODY.PEEK[HEADER])', 30000);
    return ImapClient.parseHeads(r);
  }

  static fieldOf(headers: string, name: string): string {
    const lines: string[] = headers.split('\r\n');
    const key: string = name.toLowerCase() + ':';
    let cur: string = '';
    let found: boolean = false;
    for (let i = 0; i < lines.length; i++) {
      const l: string = lines[i];
      if (l.length === 0) {
        if (found) {
          break;
        }
        continue;
      }
      if (l.charAt(0) === ' ' || l.charAt(0) === '\t') {
        if (found) {
          cur += l.trim();
        }
        continue;
      }
      if (l.toLowerCase().indexOf(key) === 0) {
        found = true;
        cur = l.substring(name.length + 1).trim();
      } else if (found) {
        break;
      }
    }
    return Codec.headerDec(cur);
  }

  private static parseHeads(r: ImapResp): MailHead[] {
    const out: MailHead[] = [];
    const parts: string[] = r.text.split('\r\n* ');
    for (let i = 0; i < parts.length; i++) {
      const rec: string = parts[i];
      if (rec.indexOf('FETCH') < 0) {
        continue;
      }
      let uid: number = 0;
      let seen: boolean = false;
      let size: number = 0;
      let internal: string = '';
      const uIdx: number = rec.indexOf('UID ');
      if (uIdx >= 0) {
        const sub: string = rec.substring(uIdx + 4);
        const sp: number = sub.indexOf(' ');
        uid = Number(sp > 0 ? sub.substring(0, sp) : sub);
      }
      const fIdx: number = rec.indexOf('FLAGS (');
      if (fIdx >= 0) {
        const close: number = rec.indexOf(')', fIdx);
        const flags: string = rec.substring(fIdx + 7, close).toUpperCase();
        seen = flags.indexOf('\\SEEN') >= 0;
      }
      const sIdx: number = rec.indexOf('RFC822.SIZE ');
      if (sIdx >= 0) {
        const sub: string = rec.substring(sIdx + 11);
        const sp: number = sub.indexOf(' ');
        size = Number(sp > 0 ? sub.substring(0, sp) : sub);
      }
      const dIdx: number = rec.indexOf('INTERNALDATE "');
      if (dIdx >= 0) {
        const end: number = rec.indexOf('"', dIdx + 14);
        internal = rec.substring(dIdx + 14, end);
      }
      let headers: string = '';
      const m1: number = rec.indexOf('\u0001');
      if (m1 >= 0) {
        const m2: number = rec.indexOf('\u0001', m1 + 1);
        if (m2 > m1) {
          const idx: number = Number(rec.substring(m1 + 1, m2));
          if (!Number.isNaN(idx) && idx >= 0 && idx < r.lits.length) {
            headers = r.lits[idx];
          }
          const m3: number = rec.indexOf('\u0001', m2 + 1);
          if (m3 > m2) {
            headers = rec.substring(m2 + 1, m3);
          }
        }
      }
      const fromRaw: string = ImapClient.fieldOf(headers, 'From');
      const subj: string = ImapClient.fieldOf(headers, 'Subject');
      const dateHdr: string = ImapClient.fieldOf(headers, 'Date');
      let t: number = Codec.parseDate(internal);
      if (t === 0 && dateHdr.length > 0) {
        t = Codec.parseRfcDate(dateHdr);
      }
      let dispName: string = fromRaw;
      let addr: string = '';
      const lt: number = fromRaw.indexOf('<');
      const gt: number = fromRaw.indexOf('>');
      if (lt >= 0 && gt > lt) {
        addr = fromRaw.substring(lt + 1, gt);
        const namePart: string = fromRaw.substring(0, lt).trim().split('"').join('');
        dispName = namePart.length > 0 ? namePart : addr;
      }
      out.push({
        uid: Number.isNaN(uid) ? 0 : uid,
        from: dispName.length > 0 ? dispName : '(未知发件人)',
        fromAddr: addr,
        subject: subj.length > 0 ? subj : '(无主题)',
        dateText: dateHdr,
        timeMs: t,
        seen: seen,
        size: Number.isNaN(size) ? 0 : size
      });
    }
    return out;
  }

  async fetchBody(uid: number): Promise<string> {
    const r: ImapResp = await this.raw('UID FETCH ' + String(uid) + ' (BODY.PEEK[])', 30000);
    if (r.lits.length === 0) {
      return '';
    }
    return r.lits[0];
  }

  async setSeen(uid: number, seen: boolean): Promise<void> {
    const op: string = seen ? '+FLAGS' : '-FLAGS';
    await this.raw('UID STORE ' + String(uid) + ' ' + op + ' (\\Seen)', READ_TIMEOUT);
  }

  async deleteMail(uid: number): Promise<void> {
    await this.raw('UID STORE ' + String(uid) + ' +FLAGS (\\Deleted)', READ_TIMEOUT);
    await this.raw('EXPUNGE', READ_TIMEOUT);
  }

  async logout(): Promise<void> {
    try {
      await this.raw('LOGOUT', 5000);
    } catch (err) {
      // ignore
    }
    await this.conn.close();
  }

  async closeOnly(): Promise<void> {
    await this.conn.close();
  }

  static extractText(msg: string): FetchedBody {
    // split headers / body
    const idx: number = msg.indexOf('\r\n\r\n');
    const headers: string = idx >= 0 ? msg.substring(0, idx) : '';
    const body: string = idx >= 0 ? msg.substring(idx + 4) : msg;
    const ctype: string = ImapClient.fieldRaw(headers, 'Content-Type').toLowerCase();
    const cte: string = ImapClient.fieldRaw(headers, 'Content-Transfer-Encoding').toLowerCase();
    if (ctype.indexOf('multipart/') >= 0) {
      const bIdx: number = ctype.indexOf('boundary=');
      let boundary: string = '';
      if (bIdx >= 0) {
        boundary = ctype.substring(bIdx + 9).trim();
        boundary = boundary.split('"').join('');
        const semi: number = boundary.indexOf(';');
        if (semi > 0) {
          boundary = boundary.substring(0, semi);
        }
      }
      if (boundary.length > 0) {
        return ImapClient.walkParts(body, boundary, 0);
      }
    }
    return ImapClient.decodePart(body, cte, ctype);
  }

  private static fieldRaw(headers: string, name: string): string {
    const lines: string[] = headers.split('\r\n');
    const key: string = name.toLowerCase() + ':';
    for (let i = 0; i < lines.length; i++) {
      const l: string = lines[i];
      if (l.toLowerCase().indexOf(key) === 0) {
        return l.substring(name.length + 1).trim();
      }
    }
    return '';
  }

  private static walkParts(body: string, boundary: string, depth: number): FetchedBody {
    let text: string = '';
    let html: string = '';
    const delim: string = '--' + boundary;
    const chunks: string[] = body.split(delim);
    for (let i = 1; i < chunks.length; i++) {
      let part: string = chunks[i];
      if (part.indexOf('--') === 0) {
        break;
      }
      if (part.indexOf('\r\n') === 0) {
        part = part.substring(2);
      }
      const split: number = part.indexOf('\r\n\r\n');
      if (split < 0) {
        continue;
      }
      const ph: string = part.substring(0, split);
      const pb: string = part.substring(split + 4);
      const pc: string = ImapClient.fieldRaw(ph, 'Content-Type').toLowerCase();
      const pe: string = ImapClient.fieldRaw(ph, 'Content-Transfer-Encoding').toLowerCase();
      if (pc.indexOf('multipart/') >= 0 && depth < 3) {
        const bIdx: number = pc.indexOf('boundary=');
        if (bIdx >= 0) {
          let inner: string = pc.substring(bIdx + 9).trim().split('"').join('');
          const semi: number = inner.indexOf(';');
          if (semi > 0) {
            inner = inner.substring(0, semi);
          }
          const sub: FetchedBody = ImapClient.walkParts(pb, inner, depth + 1);
          if (text.length === 0 && sub.text.length > 0 && !sub.html) {
            text = sub.text;
          }
          if (html.length === 0 && sub.html) {
            html = sub.text;
          }
        }
        continue;
      }
      if (pc.indexOf('text/plain') >= 0 && text.length === 0) {
        text = ImapClient.decodePart(pb, pe, pc).text;
      } else if (pc.indexOf('text/html') >= 0 && html.length === 0) {
        html = ImapClient.decodePart(pb, pe, pc).text;
      }
    }
    if (text.length > 0) {
      return { text: text, html: false };
    }
    if (html.length > 0) {
      return { text: Codec.htmlToText(html), html: true };
    }
    return { text: '', html: false };
  }

  private static decodePart(body: string, cte: string, ctype: string): FetchedBody {
    let raw: string = body;
    if (cte.indexOf('base64') >= 0) {
      raw = Codec.b64Dec(body);
    } else if (cte.indexOf('quoted-printable') >= 0) {
      raw = Codec.qpDec(body);
    }
    if (ctype.indexOf('text/html') >= 0) {
      return { text: Codec.htmlToText(raw), html: true };
    }
    return { text: raw.trim(), html: false };
  }
}

export class SmtpClient {
  private conn: NetConn = new NetConn();
  private buf: string[] = [];
  lastErr: string = '';

  private async readReply(ms: number): Promise<string> {
    let out: string = '';
    const t0: number = Date.now();
    while (true) {
      const line: string = await this.conn.readLine(ms);
      out += line + '\n';
      if (line.length >= 4 && line.charAt(3) === ' ') {
        const code: number = Number(line.substring(0, 3));
        if (code >= 400) {
          this.lastErr = line.substring(4).trim();
          throw new Error(line.substring(0, 3) + ' ' + this.lastErr);
        }
        return out;
      }
      if (Date.now() - t0 > ms) {
        throw new Error('SMTP 响应超时');
      }
    }
  }

  async probe(cfg: MailCfg): Promise<string> {
    await this.conn.connectPlain(cfg.smtpHost, cfg.smtpPort, 20000);
    const greet: string = await this.readReply(READ_TIMEOUT);
    await this.conn.send('EHLO wplite\r\n');
    let ehlo: string = await this.readReply(READ_TIMEOUT);
    if (cfg.smtpPort === 587) {
      await this.conn.send('STARTTLS\r\n');
      await this.readReply(READ_TIMEOUT);
      await this.conn.startTls(20000);
      await this.conn.send('EHLO wplite\r\n');
      ehlo = 'STARTTLS 升级成功 | ' + (await this.readReply(READ_TIMEOUT));
    }
    try {
      await this.conn.send('QUIT\r\n');
      await this.readReply(5000);
    } catch (err) {
      // ignore
    }
    await this.conn.close();
    const g: string = greet.split('\n').join(' ').trim();
    const e: string = ehlo.split('\n').join(' ').trim();
    return g + ' | ' + e;
  }

  async send(cfg: MailCfg, to: string, subject: string, body: string, token: string): Promise<void> {
    await this.conn.connectPlain(cfg.smtpHost, cfg.smtpPort, 20000);
    await this.readReply(READ_TIMEOUT);
    await this.conn.send('EHLO wplite\r\n');
    await this.readReply(READ_TIMEOUT);
    if (cfg.smtpPort === 587) {
      await this.conn.send('STARTTLS\r\n');
      await this.readReply(READ_TIMEOUT);
      await this.conn.startTls(20000);
      await this.conn.send('EHLO wplite\r\n');
      await this.readReply(READ_TIMEOUT);
    }
    if (token.length > 0) {
      const raw: string = 'user=' + cfg.user + '\u0001auth=Bearer ' + token + '\u0001\u0001';
      await this.conn.send('AUTH XOAUTH2 ' + Codec.b64Enc(raw) + '\r\n');
      await this.readReply(READ_TIMEOUT);
    } else {
      await this.conn.send('AUTH LOGIN\r\n');
      await this.readReply(READ_TIMEOUT);
      await this.conn.send(Codec.b64Enc(cfg.user) + '\r\n');
      await this.readReply(READ_TIMEOUT);
      await this.conn.send(Codec.b64Enc(cfg.pass) + '\r\n');
      await this.readReply(READ_TIMEOUT);
    }

    await this.conn.send('MAIL FROM:<' + cfg.user + '>\r\n');
    await this.readReply(READ_TIMEOUT);
    await this.conn.send('RCPT TO:<' + to + '>\r\n');
    await this.readReply(READ_TIMEOUT);
    await this.conn.send('DATA\r\n');
    await this.readReply(READ_TIMEOUT);

    const encSubj: string = '=?UTF-8?B?' + Codec.b64Enc(subject) + '?=';
    const encBody: string = Codec.b64Enc(body);
    const head: string = 'From: ' + cfg.user + '\r\n' +
      'To: ' + to + '\r\n' +
      'Subject: ' + encSubj + '\r\n' +
      'Date: ' + new Date().toUTCString() + '\r\n' +
      'MIME-Version: 1.0\r\n' +
      'Content-Type: text/plain; charset=UTF-8\r\n' +
      'Content-Transfer-Encoding: base64\r\n' +
      '\r\n';
    const wrapped: string = SmtpClient.wrap76(encBody);
    await this.conn.send(head + wrapped + '\r\n.\r\n');
    await this.readReply(60000);
    try {
      await this.conn.send('QUIT\r\n');
    } catch (err) {
      // ignore
    }
    await this.conn.close();
  }

  private static wrap76(s: string): string {
    let out: string = '';
    let i: number = 0;
    while (i < s.length) {
      const end: number = i + 76 < s.length ? i + 76 : s.length;
      out += s.substring(i, end) + '\r\n';
      i = end;
    }
    return out;
  }

  async closeOnly(): Promise<void> {
    await this.conn.close();
  }
}

export class PresetDef {
  name: string;
  imapHost: string;
  imapPort: number;
  smtpHost: string;
  smtpPort: number;
  hint: string;

  constructor(name: string, imapHost: string, imapPort: number, smtpHost: string, smtpPort: number, hint: string) {
    this.name = name;
    this.imapHost = imapHost;
    this.imapPort = imapPort;
    this.smtpHost = smtpHost;
    this.smtpPort = smtpPort;
    this.hint = hint;
  }
}

export const PRESETS: PresetDef[] = [
  new PresetDef('QQ 邮箱', 'imap.qq.com', 993, 'smtp.qq.com', 465, '密码处填写「授权码」，在 QQ 邮箱网页版 设置-账户 中开启 IMAP 服务后生成'),
  new PresetDef('163 邮箱', 'imap.163.com', 993, 'smtp.163.com', 465, '密码处填写「客户端授权密码」，需先在网页版开启 IMAP/SMTP 服务'),
  new PresetDef('126 邮箱', 'imap.126.com', 993, 'smtp.126.com', 465, '密码处填写「客户端授权密码」，需先在网页版开启 IMAP/SMTP 服务'),
  new PresetDef('Outlook', 'outlook.office365.com', 993, 'smtp.office365.com', 587, '微软已关闭基本认证，必须点下方「Outlook 授权」走 OAuth2（设备代码），授权后再点登录；发信走 587 STARTTLS'),
  new PresetDef('自定义', '', 993, '', 465, '填写任意支持 IMAP over TLS(993) 与 SMTP over TLS(465) 的服务器')
];
