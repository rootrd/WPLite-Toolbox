import { display, promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMIBOLD, UI_FONT_SEMILIGHT } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store, pad2 } from '../core/Store';
import { MailCfg, MailHead, ImapClient, SmtpClient, FetchedBody, NetDiag, PRESETS, PresetDef } from '../core/MailProto';
import { MsAuth, DevCode, MsToken } from '../core/OAuth';

interface SentRec {
  id: number;
  to: string;
  subject: string;
  body: string;
  timeMs: number;
  ok: boolean;
}

@Entry
@Component
struct Mail {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State phase: number = 0; // 0 登录 1 列表 2 详情 3 写邮件
  @State busy: boolean = false;
  @State status: string = '';
  @State heads: MailHead[] = [];
  @State sent: SentRec[] = [];
  @State tab: number = 0; // 0 收件箱 1 未读 2 已发送
  @State selUid: number = -1;
  @State selFrom: string = '';
  @State selSubject: string = '';
  @State selTime: number = 0;
  @State selBody: string = '';
  @State selSeen: boolean = true;
  // 登录表单
  @State presetIdx: number = 0;
  @State fUser: string = '';
  @State fPass: string = '';
  @State fImapHost: string = 'imap.qq.com';
  @State fImapPort: string = '993';
  @State fSmtpHost: string = 'smtp.qq.com';
  @State fSmtpPort: string = '465';
  @State showPass: boolean = false;
  @State clientId: string = '';
  @State msToken: string = '';
  @State oauthCode: string = '';
  @State authBusy: boolean = false;
  // 写邮件
  @State draftTo: string = '';
  @State draftSubject: string = '';
  @State draftBody: string = '';
  private weekNames: string[] = ['日', '一', '二', '三', '四', '五', '六'];

  aboutToAppear(): void {
    registerCalcFonts();
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    Store.init(getContext(this) as common.Context);
    this.loadSent();
    this.loadCfg();
  }

  private sleep(ms: number): Promise<void> {
    return new Promise<void>((res: () => void) => {
      setTimeout(() => {
        res();
      }, ms);
    });
  }

  private async authImap(imap: ImapClient): Promise<void> {
    if (this.msToken.length > 0) {
      await imap.authXOAuth2(this.fUser.trim(), this.msToken);
    } else {
      await imap.login(this.fUser.trim(), this.fPass);
    }
  }

  private async msLogin(): Promise<void> {
    if (this.authBusy) {
      return;
    }
    const cid: string = this.clientId.trim();
    if (cid.length < 20) {
      promptAction.showToast({ message: '请先填写 Azure 应用程序(客户端) ID' });
      return;
    }
    this.authBusy = true;
    this.status = '正在向微软申请设备代码…';
    try {
      const d: DevCode = await MsAuth.deviceCode(cid);
      const uri: string = d.verification_uri.length > 0 ? d.verification_uri : 'https://microsoft.com/link';
      let iv: number = d.interval > 0 ? d.interval : 5;
      const total: number = d.expires_in > 0 ? d.expires_in : 900;
      this.status = '① 浏览器打开 ' + uri + '\n② 输入代码：' + d.user_code + '\n③ 用 ' + this.fUser.trim() + ' 登录并点「允许」\n等待授权中…（约 ' + String(Math.round(total / 60)) + ' 分钟内有效）';
      let waited: number = 0;
      while (waited < total) {
        await this.sleep(iv * 1000);
        waited += iv;
        const t: MsToken = await MsAuth.poll(cid, d.device_code);
        const tok: string = t.access_token !== undefined ? t.access_token : '';
        if (tok.length > 0) {
          this.msToken = tok;
          Store.setStr('mail.ms.token', tok);
          Store.setStr('mail.ms.client', cid);
          this.status = '微软授权成功，令牌已保存（约 ' + String(Math.round(t.expires_in / 60)) + ' 分钟有效）\n现在点右侧「登录」即可进入收件箱';
          promptAction.showToast({ message: '授权成功' });
          this.authBusy = false;
          return;
        }
        const err: string = t.error !== undefined ? t.error : '';
        if (err === 'authorization_pending') {
          continue;
        }
        if (err === 'slow_down') {
          iv += 5;
          continue;
        }
        if (err === 'expired_token') {
          this.status = '设备代码已过期，请重新点「Outlook 授权」';
          break;
        }
        if (err === 'authorization_declined') {
          this.status = '授权被拒绝';
          break;
        }
        const ed: string = t.error_description !== undefined ? t.error_description : '';
        this.status = '授权失败：' + err + ' ' + ed;
        break;
      }
    } catch (e) {
      this.status = '授权失败：' + (e as Error).message;
    }
    this.authBusy = false;
  }

  private cfgOf(): MailCfg {
    return {
      preset: PRESETS[this.presetIdx].name,
      user: this.fUser.trim(),
      pass: this.fPass,
      imapHost: this.fImapHost.trim(),
      imapPort: Number(this.fImapPort),
      smtpHost: this.fSmtpHost.trim(),
      smtpPort: Number(this.fSmtpPort)
    };
  }

  private loadCfg(): void {
    this.msToken = Store.getStr('mail.ms.token', '');
    this.clientId = Store.getStr('mail.ms.client', '');
    const raw: string = Store.getStr('mail.cfg', '');
    if (raw.length === 0) {
      this.phase = 0;
      return;
    }
    try {
      const c: MailCfg = JSON.parse(raw) as MailCfg;
      if (c.user !== undefined && c.user.length > 0) {
        this.fUser = c.user;
        this.fPass = c.pass;
        this.fImapHost = c.imapHost;
        this.fImapPort = String(c.imapPort);
        this.fSmtpHost = c.smtpHost;
        this.fSmtpPort = String(c.smtpPort);
        for (let i = 0; i < PRESETS.length; i++) {
          if (PRESETS[i].name === c.preset) {
            this.presetIdx = i;
          }
        }
        this.phase = 1;
        this.loadCache();
      }
    } catch (err) {
      this.phase = 0;
    }
  }

  private saveCfg(): void {
    Store.setStr('mail.cfg', JSON.stringify(this.cfgOf()));
  }

  private loadSent(): void {
    const raw: string = Store.getStr('mail.sent', '');
    if (raw.length === 0) {
      return;
    }
    try {
      this.sent = JSON.parse(raw) as SentRec[];
    } catch (err) {
      this.sent = [];
    }
  }

  private saveSent(): void {
    Store.setStr('mail.sent', JSON.stringify(this.sent));
  }

  private saveCache(): void {
    Store.setStr('mail.cache', JSON.stringify(this.heads));
    AppStorage.setOrCreate('mailUnread', this.fUser.trim().length > 0 ? this.unreadCount() : -1);
  }

  private loadCache(): void {
    const raw: string = Store.getStr('mail.cache', '');
    if (raw.length === 0) {
      return;
    }
    try {
      this.heads = JSON.parse(raw) as MailHead[];
    } catch (err) {
      this.heads = [];
    }
  }

  private applyPreset(i: number): void {
    this.presetIdx = i;
    const p: PresetDef = PRESETS[i];
    this.fImapHost = p.imapHost;
    this.fSmtpHost = p.smtpHost;
    this.fImapPort = String(p.imapPort);
    this.fSmtpPort = String(p.smtpPort);
  }

  // ---------- 网络操作 ----------
  private async diag(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.status = '诊断中…';
    const host: string = this.fImapHost.trim();
    const port: number = Number(this.fImapPort);
    const tcp: string = await NetDiag.tcpProbe(host, port, 8000);
    const greet: string = await NetDiag.greetProbe(host, port, 8000);
    const shost: string = this.fSmtpHost.trim();
    const sport: number = Number(this.fSmtpPort);
    const tcp2: string = await NetDiag.tcpProbe(shost, sport, 8000);
    const greet2: string = await NetDiag.greetProbe(shost, sport, 8000);
    this.status = 'IMAP ' + host + ':' + String(port) + '\n' + tcp + '\n' + greet +
      '\nSMTP ' + shost + ':' + String(sport) + '\n' + tcp2 + '\n' + greet2;
    this.busy = false;
  }

  private async testConn(): Promise<void> {
    if (this.busy) {
      return;
    }
    const host: string = this.fImapHost.trim();
    if (host.length === 0) {
      promptAction.showToast({ message: '请先填写 IMAP 服务器' });
      return;
    }
    this.busy = true;
    this.status = '正在连接 ' + host + ':' + this.fImapPort + ' …';
    const imap: ImapClient = new ImapClient();
    let head: string = '';
    try {
      const greeting: string = await imap.connect(host, Number(this.fImapPort), 15000);
      const caps: string = await imap.capability();
      await imap.closeOnly();
      head = 'IMAP 连接成功\n服务器：' + greeting.substring(0, 90) +
        '\n能力：' + (caps.replace(/\r\n/g, ' ').substring(0, 150));
    } catch (e) {
      this.status = 'IMAP 连接失败：' + (e as Error).message;
      await imap.closeOnly();
      this.busy = false;
      return;
    }
    const smtp: SmtpClient = new SmtpClient();
    let smtpMsg: string = '';
    try {
      smtpMsg = await smtp.probe(this.cfgOf());
    } catch (e) {
      smtpMsg = '失败 ' + (e as Error).message;
      await smtp.closeOnly();
    }
    this.status = head + '\nSMTP ' + smtpMsg;
    this.busy = false;
    promptAction.showToast({ message: '收发服务器均可达' });
  }

  private async doLogin(): Promise<void> {
    if (this.busy) {
      return;
    }
    if (this.fUser.trim().length === 0 || this.fPass.length === 0) {
      promptAction.showToast({ message: '请填写邮箱账号与授权码' });
      return;
    }
    this.busy = true;
    this.status = '正在登录 ' + this.fUser.trim() + ' …';
    const imap: ImapClient = new ImapClient();
    try {
      await imap.connect(this.fImapHost.trim(), Number(this.fImapPort), 15000);
      await this.authImap(imap);
      await imap.sendId();
      const exists: number = await imap.selectInbox();
      const list: MailHead[] = await imap.fetchHeads(exists, 20);
      await imap.logout();
      this.heads = list;
      this.saveCache();
      this.saveCfg();
      this.status = '';
      this.phase = 1;
      this.tab = 0;
      promptAction.showToast({ message: '登录成功，共 ' + exists + ' 封邮件' });
    } catch (e) {
      this.status = '登录失败：' + (e as Error).message;
      await imap.closeOnly();
    }
    this.busy = false;
  }

  private async refresh(): Promise<void> {
    if (this.busy) {
      return;
    }
    if (this.fUser.length === 0) {
      this.phase = 0;
      return;
    }
    this.busy = true;
    this.status = '正在收取邮件…';
    const imap: ImapClient = new ImapClient();
    try {
      await imap.connect(this.fImapHost.trim(), Number(this.fImapPort), 15000);
      await this.authImap(imap);
      await imap.sendId();
      const exists: number = await imap.selectInbox();
      const list: MailHead[] = await imap.fetchHeads(exists, 20);
      await imap.logout();
      this.heads = list;
      this.saveCache();
      this.status = '';
      promptAction.showToast({ message: '已同步 ' + list.length + ' 封（服务器共 ' + exists + ' 封）' });
    } catch (e) {
      this.status = '收取失败：' + (e as Error).message + '（当前显示离线缓存）';
      await imap.closeOnly();
    }
    this.busy = false;
  }

  private async openMail(h: MailHead): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.phase = 2;
    this.selUid = h.uid;
    this.selFrom = h.from;
    this.selSubject = h.subject;
    this.selTime = h.timeMs;
    this.selSeen = h.seen;
    this.selBody = '正在下载正文…';
    this.status = '';
    const imap: ImapClient = new ImapClient();
    try {
      await imap.connect(this.fImapHost.trim(), Number(this.fImapPort), 15000);
      await this.authImap(imap);
      await imap.sendId();
      await imap.selectInbox();
      const raw: string = await imap.fetchBody(h.uid);
      const parsed: FetchedBody = ImapClient.extractText(raw);
      this.selBody = parsed.text.length > 0 ? parsed.text : '（这封邮件没有可显示的文本正文，可能是 HTML 或不支持的编码）';
      if (!h.seen) {
        try {
          await imap.setSeen(h.uid, true);
          this.markSeenLocal(h.uid, true);
          this.selSeen = true;
        } catch (err) {
          // ignore flag errors
        }
      }
      await imap.logout();
    } catch (e) {
      this.selBody = '正文下载失败：' + (e as Error).message;
      await imap.closeOnly();
    }
    this.busy = false;
  }

  private markSeenLocal(uid: number, seen: boolean): void {
    const next: MailHead[] = [];
    for (let i = 0; i < this.heads.length; i++) {
      const h: MailHead = this.heads[i];
      if (h.uid === uid) {
        next.push({
          uid: h.uid, from: h.from, fromAddr: h.fromAddr, subject: h.subject,
          dateText: h.dateText, timeMs: h.timeMs, seen: seen, size: h.size
        });
      } else {
        next.push(h);
      }
    }
    this.heads = next;
    this.saveCache();
  }

  private async delMail(uid: number): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.status = '正在删除…';
    const imap: ImapClient = new ImapClient();
    try {
      await imap.connect(this.fImapHost.trim(), Number(this.fImapPort), 15000);
      await this.authImap(imap);
      await imap.sendId();
      await imap.selectInbox();
      await imap.deleteMail(uid);
      await imap.logout();
      const next: MailHead[] = [];
      for (let i = 0; i < this.heads.length; i++) {
        if (this.heads[i].uid !== uid) {
          next.push(this.heads[i]);
        }
      }
      this.heads = next;
      this.saveCache();
      this.phase = 1;
      this.status = '';
      promptAction.showToast({ message: '已从服务器删除' });
    } catch (e) {
      this.status = '删除失败：' + (e as Error).message;
      await imap.closeOnly();
    }
    this.busy = false;
  }

  private async sendMail(): Promise<void> {
    if (this.busy) {
      return;
    }
    const to: string = this.draftTo.trim();
    if (to.indexOf('@') <= 0) {
      promptAction.showToast({ message: '请填写正确的收件人地址' });
      return;
    }
    if (this.draftSubject.trim().length === 0 && this.draftBody.trim().length === 0) {
      promptAction.showToast({ message: '主题和正文不能都为空' });
      return;
    }
    this.busy = true;
    this.status = '正在通过 SMTP 发送…';
    const smtp: SmtpClient = new SmtpClient();
    const cfg: MailCfg = this.cfgOf();
    try {
      await smtp.send(cfg, to, this.draftSubject, this.draftBody, this.msToken);
      this.status = '';
      const rec: SentRec = {
        id: Date.now(),
        to: to,
        subject: this.draftSubject.trim().length > 0 ? this.draftSubject : '(无主题)',
        body: this.draftBody,
        timeMs: Date.now(),
        ok: true
      };
      this.sent = [rec].concat(this.sent);
      this.saveSent();
      this.phase = 1;
      this.tab = 2;
      this.draftTo = '';
      this.draftSubject = '';
      this.draftBody = '';
      promptAction.showToast({ message: '发送成功' });
    } catch (e) {
      this.status = '发送失败：' + (e as Error).message;
      await smtp.closeOnly();
      promptAction.showToast({ message: '发送失败，详见状态栏' });
    }
    this.busy = false;
  }

  private logout(): void {
    Store.setStr('mail.cfg', '');
    this.fPass = '';
    this.heads = [];
    this.phase = 0;
    this.status = '';
    Store.setStr('mail.cache', '');
  }

  // ---------- 视图工具 ----------
  private unreadCount(): number {
    let n: number = 0;
    for (let i = 0; i < this.heads.length; i++) {
      if (!this.heads[i].seen) {
        n++;
      }
    }
    return n;
  }

  private listOf(): MailHead[] {
    if (this.tab === 1) {
      const out: MailHead[] = [];
      for (let i = 0; i < this.heads.length; i++) {
        if (!this.heads[i].seen) {
          out.push(this.heads[i]);
        }
      }
      return out;
    }
    return this.heads;
  }

  private fmtTime(ms: number): string {
    if (ms <= 0) {
      return '';
    }
    const d: Date = new Date(ms);
    const now: Date = new Date();
    if (d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate()) {
      return pad2(d.getHours()) + ':' + pad2(d.getMinutes());
    }
    const y: Date = new Date(now.getTime() - 86400000);
    if (d.getFullYear() === y.getFullYear() && d.getMonth() === y.getMonth() && d.getDate() === y.getDate()) {
      return '昨天';
    }
    if (now.getTime() - ms < 7 * 86400000 && now.getTime() > ms) {
      return '周' + this.weekNames[d.getDay()];
    }
    return (d.getMonth() + 1) + '/' + d.getDate();
  }

  private fmtSize(n: number): string {
    if (n <= 0) {
      return '';
    }
    if (n < 1024) {
      return String(n) + ' B';
    }
    if (n < 1024 * 1024) {
      return (n / 1024).toFixed(1) + ' KB';
    }
    return (n / 1024 / 1024).toFixed(1) + ' MB';
  }

  // ---------- 组件 ----------
  @Builder LoginPage() {
    Scroll() {
      Column() {
        Text('登录邮箱')
          .fontSize(this.winW * 0.0500)
          .fontFamily(UI_FONT_SEMILIGHT)
          .fontColor(WP_TEXT)
          .width('100%')

        Text('通过 IMAP 收取、SMTP 发送，走真实邮件服务器。密码请填各家的「授权码 / 应用专用密码」，不是网页登录密码。')
          .fontSize(this.winW * 0.0260)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
          .width('100%')
          .lineHeight(this.winW * 0.0400)
          .margin({ top: this.winW * 0.0150, bottom: this.winW * 0.0350 })

        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(PRESETS, (p: PresetDef, i: number) => {
            Text(p.name)
              .fontSize(this.winW * 0.0270)
              .fontFamily(this.presetIdx === i ? UI_FONT_SEMIBOLD : UI_FONT)
              .fontColor(this.presetIdx === i ? '#FFFFFF' : WP_TEXT)
              .backgroundColor(this.presetIdx === i ? WP_ACCENT : '#2B2B2B')
              .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0150, bottom: this.winW * 0.0150 })
              .margin({ right: this.winW * 0.0200, bottom: this.winW * 0.0180 })
              .onClick(() => {
                this.applyPreset(i);
              })
          }, (p: PresetDef) => p.name)
        }
        .width('100%')
        .margin({ bottom: this.winW * 0.0150 })

        Text(PRESETS[this.presetIdx].hint)
          .fontSize(this.winW * 0.0240)
          .fontFamily(UI_FONT)
          .fontColor(WP_DIM)
          .width('100%')
          .lineHeight(this.winW * 0.0360)
          .margin({ bottom: this.winW * 0.0300 })

        Column() {
          Text('邮箱地址')
            .fontSize(this.winW * 0.0260)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .width('100%')
          TextInput({ placeholder: 'your@mail.com', text: $$this.fUser })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#2B2B2B')
            .height(this.winW * 0.1000)
            .margin({ top: this.winW * 0.0080 })
        }
        .width('100%')
        .margin({ bottom: this.winW * 0.0250 })
        .alignItems(HorizontalAlign.Start)

        Column() {
          Text('授权码 / 密码')
            .fontSize(this.winW * 0.0260)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .width('100%')
          Row() {
            TextInput({ placeholder: '授权码', text: $$this.fPass })
              .type(this.showPass ? InputType.Normal : InputType.Password)
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#00000000')
              .height(this.winW * 0.1000)
              .layoutWeight(1)
            Text(this.showPass ? '隐藏' : '显示')
              .fontSize(this.winW * 0.0250)
              .fontColor(WP_SUB)
              .padding({ left: this.winW * 0.0200 })
              .onClick(() => {
                this.showPass = !this.showPass;
              })
          }
          .width('100%')
          .backgroundColor('#2B2B2B')
          .margin({ top: this.winW * 0.0080 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .margin({ bottom: this.winW * 0.0250 })
        .alignItems(HorizontalAlign.Start)

        Row({ space: this.winW * 0.0200 }) {
          Column() {
            Text('IMAP 服务器')
              .fontSize(this.winW * 0.0260)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .width('100%')
            TextInput({ placeholder: 'imap.example.com', text: $$this.fImapHost })
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#2B2B2B')
              .height(this.winW * 0.1000)
              .margin({ top: this.winW * 0.0080 })
          }
          .layoutWeight(3)
          .alignItems(HorizontalAlign.Start)
          Column() {
            Text('端口')
              .fontSize(this.winW * 0.0260)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .width('100%')
            TextInput({ placeholder: '993', text: $$this.fImapPort })
              .type(InputType.Number)
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#2B2B2B')
              .height(this.winW * 0.1000)
              .margin({ top: this.winW * 0.0080 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
        .margin({ bottom: this.winW * 0.0250 })

        Row({ space: this.winW * 0.0200 }) {
          Column() {
            Text('SMTP 服务器')
              .fontSize(this.winW * 0.0260)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .width('100%')
            TextInput({ placeholder: 'smtp.example.com', text: $$this.fSmtpHost })
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#2B2B2B')
              .height(this.winW * 0.1000)
              .margin({ top: this.winW * 0.0080 })
          }
          .layoutWeight(3)
          .alignItems(HorizontalAlign.Start)
          Column() {
            Text('端口')
              .fontSize(this.winW * 0.0260)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .width('100%')
            TextInput({ placeholder: '465', text: $$this.fSmtpPort })
              .type(InputType.Number)
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#2B2B2B')
              .height(this.winW * 0.1000)
              .margin({ top: this.winW * 0.0080 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
        .margin({ bottom: this.winW * 0.0250 })

        if (this.presetIdx === 3) {
          Column() {
            Text('Azure 应用程序(客户端) ID')
              .fontSize(this.winW * 0.0260)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .width('100%')
            TextInput({ placeholder: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx', text: $$this.clientId })
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0250)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#2B2B2B')
              .height(this.winW * 0.1000)
              .margin({ top: this.winW * 0.0080 })
            Row() {
              Text(this.authBusy ? '等待授权…' : 'Outlook 授权')
                .fontSize(this.winW * 0.0300)
                .fontFamily(UI_FONT_SEMIBOLD)
                .fontColor('#FFFFFF')
                .backgroundColor(this.authBusy ? '#2A5C8A' : '#107C10')
                .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
                .onClick(() => {
                  this.msLogin();
                })
              Text(this.msToken.length > 0 ? '已授权' : '未授权')
                .fontSize(this.winW * 0.0250)
                .fontFamily(UI_FONT)
                .fontColor(this.msToken.length > 0 ? '#7BD88F' : WP_DIM)
                .margin({ left: this.winW * 0.0300 })
              Blank()
            }
            .width('100%')
            .margin({ top: this.winW * 0.0180 })
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .margin({ bottom: this.winW * 0.0250 })
          .alignItems(HorizontalAlign.Start)
        }

        Row({ space: this.winW * 0.0200 }) {
          Text(this.busy ? '请稍候…' : '测试连接')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor(this.busy ? WP_DIM : WP_TEXT)
            .border({ width: 1, color: '#3A3A3A' })
            .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
            .onClick(() => {
              this.testConn();
            })
          Text('网络诊断')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor(this.busy ? WP_DIM : WP_TEXT)
            .border({ width: 1, color: '#3A3A3A' })
            .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
            .margin({ left: this.winW * 0.0200 })
            .onClick(() => {
              this.diag();
            })
          Blank()
          Text(this.busy ? '登录中…' : '登录')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor('#FFFFFF')
            .backgroundColor(this.busy ? '#2A5C8A' : WP_ACCENT)
            .padding({ left: this.winW * 0.0600, right: this.winW * 0.0600, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
            .onClick(() => {
              this.doLogin();
            })
        }
        .width('100%')
        .margin({ top: this.winW * 0.0100 })
        .alignItems(VerticalAlign.Center)

        if (this.status.length > 0) {
          Text(this.status)
            .fontSize(this.winW * 0.0250)
            .fontFamily(UI_FONT)
            .fontColor('#9AD1FF')
            .width('100%')
            .lineHeight(this.winW * 0.0380)
            .margin({ top: this.winW * 0.0400 })
        }

        Text('账号与授权码只保存在本机应用沙箱（preferences），不会上传到任何第三方服务器。')
          .fontSize(this.winW * 0.0220)
          .fontFamily(UI_FONT)
          .fontColor(WP_DIM)
          .width('100%')
          .lineHeight(this.winW * 0.0330)
          .margin({ top: this.winW * 0.0350, bottom: this.winW * 0.0600 })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450, top: this.winW * 0.0300 })
      .alignItems(HorizontalAlign.Start)
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.TopStart)
    .scrollBar(BarState.Off)
  }

  @Builder TabBtn(label: string, idx: number) {
    Column() {
      Text(label)
        .fontSize(this.winW * 0.0340)
        .fontFamily(this.tab === idx ? UI_FONT_SEMIBOLD : UI_FONT)
        .fontColor(this.tab === idx ? WP_TEXT : WP_SUB)
      Row() {
      }
      .width('100%')
      .height(this.winW * 0.0050)
      .backgroundColor(this.tab === idx ? WP_ACCENT : '#00000000')
      .margin({ top: this.winW * 0.0100 })
    }
    .width(this.winW * 0.1700)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      this.tab = idx;
    })
  }

  @Builder SentRow(item: SentRec) {
    Column() {
      Row() {
        Text('发给 ' + item.to)
          .fontSize(this.winW * 0.0320)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.fmtTime(item.timeMs))
          .fontSize(this.winW * 0.0240)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(item.subject)
        .fontSize(this.winW * 0.0300)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: this.winW * 0.0100 })

      Text('已通过 SMTP 发送')
        .fontSize(this.winW * 0.0240)
        .fontFamily(UI_FONT)
        .fontColor(WP_DIM)
        .width('100%')
        .margin({ top: this.winW * 0.0080 })
    }
    .width('100%')
    .height(this.winW * 0.1750)
    .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450 })
    .alignItems(HorizontalAlign.Start)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.selSubject = item.subject;
      this.selFrom = '我 → ' + item.to;
      this.selTime = item.timeMs;
      this.selBody = item.body;
      this.selUid = -1;
      this.selSeen = true;
      this.phase = 2;
    })
  }

  @Builder MailRow(h: MailHead) {
    Column() {
      Row() {
        Text(h.from)
          .fontSize(this.winW * 0.0320)
          .fontFamily(h.seen ? UI_FONT : UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (!h.seen) {
          Row()
            .width(this.winW * 0.0140)
            .height(this.winW * 0.0140)
            .borderRadius(this.winW * 0.0070)
            .backgroundColor(WP_ACCENT)
            .margin({ right: this.winW * 0.0140 })
        }
        Text(this.fmtTime(h.timeMs))
          .fontSize(this.winW * 0.0240)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(h.subject)
        .fontSize(this.winW * 0.0300)
        .fontFamily(h.seen ? UI_FONT : UI_FONT_SEMIBOLD)
        .fontColor(WP_TEXT)
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: this.winW * 0.0100 })

      Text(this.fmtSize(h.size) + (h.fromAddr.length > 0 ? '  ·  ' + h.fromAddr : ''))
        .fontSize(this.winW * 0.0230)
        .fontFamily(UI_FONT)
        .fontColor(WP_DIM)
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: this.winW * 0.0080 })
    }
    .width('100%')
    .height(this.winW * 0.1750)
    .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450 })
    .alignItems(HorizontalAlign.Start)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.openMail(h);
    })
    .gesture(LongPressGesture().onAction(() => {
      this.delMail(h.uid);
    }))
  }

  @Builder ListPage() {
    Column() {
      Row() {
        this.TabBtn('收件箱', 0)
        this.TabBtn('未读 ' + this.unreadCount(), 1)
        this.TabBtn('已发送', 2)
        Blank()
        Text('↻')
          .fontSize(this.winW * 0.0480)
          .fontColor(this.busy ? WP_DIM : WP_SUB)
          .width(this.winW * 0.0900)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.refresh();
          })
      }
      .width('100%')
      .height(this.winW * 0.1100)
      .padding({ left: this.winW * 0.0450, right: this.winW * 0.0300 })
      .alignItems(VerticalAlign.Center)

      if (this.status.length > 0) {
        Text(this.status)
          .fontSize(this.winW * 0.0240)
          .fontFamily(UI_FONT)
          .fontColor('#9AD1FF')
          .width('100%')
          .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450, bottom: this.winW * 0.0150 })
          .maxLines(3)
      }

      Scroll() {
        Column() {
          if (this.tab === 2) {
            ForEach(this.sent, (item: SentRec) => {
              this.SentRow(item)
              Column()
                .width('100%')
                .height(1)
                .backgroundColor('#262626')
            }, (item: SentRec) => String(item.id))
            if (this.sent.length === 0) {
              Text('还没有发送记录')
                .fontSize(this.winW * 0.0290)
                .fontFamily(UI_FONT)
                .fontColor(WP_DIM)
                .width('100%')
                .textAlign(TextAlign.Center)
                .margin({ top: this.winW * 0.1500 })
            }
          } else {
            ForEach(this.listOf(), (h: MailHead) => {
              this.MailRow(h)
              Column()
                .width('100%')
                .height(1)
                .backgroundColor('#262626')
            }, (h: MailHead) => String(h.uid) + (h.seen ? 's' : 'u') + h.subject)
            if (this.listOf().length === 0) {
              Text(this.tab === 1 ? '没有未读邮件' : '收件箱为空，点右上角 ↻ 同步')
                .fontSize(this.winW * 0.0290)
                .fontFamily(UI_FONT)
                .fontColor(WP_DIM)
                .width('100%')
                .textAlign(TextAlign.Center)
                .margin({ top: this.winW * 0.1500 })
            }
          }
          Blank()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder DetailPage() {
    Column() {
      Scroll() {
        Column() {
          Text(this.selSubject)
            .fontSize(this.winW * 0.0480)
            .fontFamily(UI_FONT_SEMILIGHT)
            .fontColor(WP_TEXT)
            .width('100%')
            .lineHeight(this.winW * 0.0640)

          Row() {
            Text(this.selFrom)
              .fontSize(this.winW * 0.0280)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.fmtTime(this.selTime))
              .fontSize(this.winW * 0.0240)
              .fontFamily(UI_FONT)
              .fontColor(WP_DIM)
          }
          .width('100%')
          .margin({ top: this.winW * 0.0200 })
          .alignItems(VerticalAlign.Center)

          Column()
            .width('100%')
            .height(1)
            .backgroundColor('#262626')
            .margin({ top: this.winW * 0.0250 })

          Text(this.selBody)
            .fontSize(this.winW * 0.0310)
            .fontFamily(UI_FONT)
            .fontColor('#E0E0E0')
            .width('100%')
            .lineHeight(this.winW * 0.0500)
            .margin({ top: this.winW * 0.0300 })
        }
        .width('100%')
        .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450, bottom: this.winW * 0.0600 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)

      Row({ space: this.winW * 0.0200 }) {
        Text('回复')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor('#FFFFFF')
          .backgroundColor(WP_ACCENT)
          .padding({ left: this.winW * 0.0500, right: this.winW * 0.0500, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
          .onClick(() => {
            this.draftTo = this.selFrom.indexOf('@') > 0 ? this.selFrom : '';
            this.draftSubject = this.selSubject.indexOf('Re:') === 0 ? this.selSubject : 'Re: ' + this.selSubject;
            this.draftBody = '\n\n------------------\n在 ' + this.fmtTime(this.selTime) + '，' + this.selFrom + ' 写道：\n' + this.selBody;
            this.phase = 3;
          })
        Text('写邮件')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
          .onClick(() => {
            this.draftTo = '';
            this.draftSubject = '';
            this.draftBody = '';
            this.phase = 3;
          })
        Blank()
        if (this.selUid > 0) {
          Text('删除')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor('#FF6B6B')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0400, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
            .onClick(() => {
              this.delMail(this.selUid);
            })
        }
      }
      .width('100%')
      .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450, top: this.winW * 0.0200, bottom: this.winW * 0.0300 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder ComposePage() {
    Column() {
      Scroll() {
        Column({ space: this.winW * 0.0200 }) {
          Text('新邮件')
            .fontSize(this.winW * 0.0400)
            .fontFamily(UI_FONT_SEMILIGHT)
            .fontColor(WP_TEXT)
            .width('100%')

          TextInput({ placeholder: '收件人', text: this.draftTo })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#2B2B2B')
            .height(this.winW * 0.1100)
            .onChange((v: string) => {
              this.draftTo = v;
            })

          TextInput({ placeholder: '主题', text: this.draftSubject })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#2B2B2B')
            .height(this.winW * 0.1100)
            .onChange((v: string) => {
              this.draftSubject = v;
            })

          TextArea({ placeholder: '正文', text: this.draftBody })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#2B2B2B')
            .height(this.winW * 0.5000)
            .onChange((v: string) => {
              this.draftBody = v;
            })

          if (this.status.length > 0) {
            Text(this.status)
              .fontSize(this.winW * 0.0250)
              .fontFamily(UI_FONT)
              .fontColor('#9AD1FF')
              .width('100%')
          }
        }
        .width('100%')
        .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450, top: this.winW * 0.0300, bottom: this.winW * 0.0400 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)

      Row() {
        Text('取消')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT)
          .fontColor('#CCCCCC')
          .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
          .onClick(() => {
            this.phase = 1;
            this.status = '';
          })
        Blank()
        Text(this.busy ? '发送中…' : '发送')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor('#FFFFFF')
          .backgroundColor(WP_ACCENT)
          .padding({ left: this.winW * 0.0550, right: this.winW * 0.0550, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
          .onClick(() => {
            this.sendMail();
          })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0450, right: this.winW * 0.0450, bottom: this.winW * 0.0300 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({
        title: this.phase === 0 ? '邮箱登录' : (this.phase === 3 ? '写邮件' : '邮箱'),
        rightIcon: this.phase === 1 ? '\uFF0B' : '',
        backAction: () => {
          if (this.phase === 0) {
            router.back();
          } else if (this.phase === 3) {
            this.phase = 1;
            this.status = '';
          } else {
            this.phase = 1;
            this.status = '';
          }
        },
        rightAction: () => {
          this.draftTo = '';
          this.draftSubject = '';
          this.draftBody = '';
          this.phase = 3;
        }
      })

      if (this.phase === 0) {
        this.LoginPage()
      } else if (this.phase === 1) {
        this.ListPage()
      } else if (this.phase === 2) {
        this.DetailPage()
      } else {
        this.ComposePage()
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
