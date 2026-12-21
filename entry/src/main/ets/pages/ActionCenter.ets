import { display, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class QuickAct {
  key: string = '';
  label: string = '';
  glyph: string = '';
  isLock: boolean = false;

  constructor(key: string, label: string, glyph: string, isLock: boolean) {
    this.key = key;
    this.label = label;
    this.glyph = glyph;
    this.isLock = isLock;
  }
}

@Entry
@Component
struct ActionCenterPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State locked: boolean = false;
  @State wifi: boolean = true;
  @State bluetooth: boolean = false;
  @State airplane: boolean = false;
  @State quiet: boolean = false;
  @State locate: boolean = true;
  @State bright: boolean = true;
  @State torch: boolean = false;
  @State notes: string[] = [];
  private acts: QuickAct[] = [
    new QuickAct('wifi', 'WLAN', '\uE701', false),
    new QuickAct('bluetooth', '蓝牙', '\uE702', false),
    new QuickAct('airplane', '飞行模式', '\uE709', false),
    new QuickAct('quiet', '夜间模式', '\uE708', false),
    new QuickAct('locate', '定位', '\uE707', false),
    new QuickAct('bright', '亮度', '\uE706', false),
    new QuickAct('torch', '手电筒', '\uE7E8', false),
    new QuickAct('lock', '锁定', '\uE72E', true)
  ];

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    this.wifi = Store.getBool('ac.wifi', true);
    this.bluetooth = Store.getBool('ac.bluetooth', false);
    this.airplane = Store.getBool('ac.airplane', false);
    this.quiet = Store.getBool('ac.quiet', false);
    this.locate = Store.getBool('ac.locate', true);
    this.bright = Store.getBool('ac.bright', true);
    this.torch = Store.getBool('ac.torch', false);
    this.buildNotes();
  }

  private buildNotes(): void {
    const out: string[] = [];
    try {
      const raw: string = Store.getStr('mail.items', '[]');
      const arr: object[] = JSON.parse(raw) as object[];
      let unread: number = 0;
      for (let i = 0; i < arr.length; i++) {
        const it = arr[i] as Record<string, Object>;
        if (it['unread'] === true) {
          unread++;
        }
      }
      if (unread > 0) {
        out.push('邮箱 · ' + String(unread) + ' 封未读邮件');
      }
    } catch (e) {
    }
    try {
      const raw: string = Store.getStr('cortana.tasks', '[]');
      const arr: object[] = JSON.parse(raw) as object[];
      let pending: number = 0;
      for (let i = 0; i < arr.length; i++) {
        const it = arr[i] as Record<string, Object>;
        if (it['done'] !== true) {
          pending++;
        }
      }
      if (pending > 0) {
        out.push('小娜 · 还有 ' + String(pending) + ' 个待办');
      }
    } catch (e) {
    }
    try {
      const now: Date = new Date();
      const y: string = String(now.getFullYear());
      const m: string = now.getMonth() + 1 < 10 ? '0' + (now.getMonth() + 1) : String(now.getMonth() + 1);
      const dd: string = now.getDate() < 10 ? '0' + now.getDate() : String(now.getDate());
      const today: string = y + '-' + m + '-' + dd;
      const raw: string = Store.getStr('cal.events', '[]');
      const arr: object[] = JSON.parse(raw) as object[];
      for (let i = 0; i < arr.length; i++) {
        const it = arr[i] as Record<string, Object>;
        if (it['day'] === today) {
          out.push('日历 · 今天 ' + String(it['start']) + ' ' + String(it['title']));
        }
      }
    } catch (e) {
    }
    try {
      const raw: string = Store.getStr('sms.threads', '[]');
      const arr: object[] = JSON.parse(raw) as object[];
      if (arr.length > 0) {
        out.push('短信 · ' + String(arr.length) + ' 个会话');
      }
    } catch (e) {
    }
    if (out.length === 0) {
      out.push('没有新通知');
    }
    this.notes = out;
  }

  private isOn(key: string): boolean {
    if (key === 'wifi') {
      return this.wifi;
    }
    if (key === 'bluetooth') {
      return this.bluetooth;
    }
    if (key === 'airplane') {
      return this.airplane;
    }
    if (key === 'quiet') {
      return this.quiet;
    }
    if (key === 'locate') {
      return this.locate;
    }
    if (key === 'bright') {
      return this.bright;
    }
    return this.torch;
  }

  private toggle(key: string): void {
    const v: boolean = !this.isOn(key);
    if (key === 'wifi') {
      this.wifi = v;
    } else if (key === 'bluetooth') {
      this.bluetooth = v;
    } else if (key === 'airplane') {
      this.airplane = v;
    } else if (key === 'quiet') {
      this.quiet = v;
    } else if (key === 'locate') {
      this.locate = v;
    } else if (key === 'bright') {
      this.bright = v;
    } else {
      this.torch = v;
    }
    Store.setBool('ac.' + key, v);
  }

  @Builder QuickCell(a: QuickAct) {
    Column() {
      Text(a.glyph)
        .fontSize(this.winW * 0.0450)
        .fontFamily('SegoeMDL2')
        .fontColor((!a.isLock && this.isOn(a.key)) ? '#FFFFFF' : WP_SUB)
      Text(a.label)
        .fontSize(this.winW * 0.0240)
        .fontColor((!a.isLock && this.isOn(a.key)) ? '#FFFFFF' : WP_SUB)
        .margin({ top: this.winW * 0.0060 })
    }
    .width(this.winW * 0.2000)
    .height(this.winW * 0.1800)
    .justifyContent(FlexAlign.Center)
    .borderRadius(this.winW * 0.0080)
    .backgroundColor((!a.isLock && this.isOn(a.key)) ? WP_ACCENT : WP_TILE)
    .onClick(() => {
      if (a.isLock) {
        this.locked = true;
      } else {
        this.toggle(a.key);
      }
    })
  }

  @Builder LockScreen() {
    Column() {
      Text('\uE72E')
        .fontSize(this.winW * 0.0500)
        .fontFamily('SegoeMDL2')
        .fontColor(WP_SUB)
      Text(this.timeStr())
        .fontSize(this.winW * 0.2800)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
        .margin({ top: this.winW * 0.0600 })
      Text(this.dateStr())
        .fontSize(this.winW * 0.0400)
        .fontColor(WP_SUB)
      Text(this.notes.length > 1 ? String(this.notes.length) + ' 条通知' : '没有新通知')
        .fontSize(this.winW * 0.0300)
        .fontColor(WP_DIM)
        .margin({ top: this.winW * 0.0400 })
      Blank()
      Text('向上滑动解锁')
        .fontSize(this.winW * 0.0300)
        .fontColor(WP_SUB)
        .margin({ bottom: this.winW * 0.0500 })
      Text('点此解锁')
        .fontSize(this.winW * 0.0320)
        .fontColor(WP_ACCENT)
        .margin({ bottom: this.winW * 0.0500 })
        .onClick(() => {
          this.locked = false;
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(WP_BG)
    .gesture(
      PanGesture({ fingers: 1, direction: PanDirection.Up, distance: 30 })
        .onActionEnd(() => {
          this.locked = false;
        })
    )
  }

  private timeStr(): string {
    const d: Date = new Date();
    const h: number = d.getHours();
    const m: number = d.getMinutes();
    return String(h) + ':' + (m < 10 ? '0' + String(m) : String(m));
  }

  private dateStr(): string {
    const d: Date = new Date();
    const wd: string[] = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
    return String(d.getMonth() + 1) + '月' + String(d.getDate()) + '日  ' + wd[d.getDay()];
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.locked) {
        this.LockScreen()
      } else {
      Column() {
        WpStatusBar()
        WpHeader({ title: '操作中心' })
        Scroll() {
          Column() {
            Text('快速操作')
              .fontSize(this.winW * 0.0260)
              .fontColor(WP_SUB)
              .width('100%')
              .padding({ bottom: this.winW * 0.0100 })
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
              ForEach(this.acts, (a: QuickAct) => {
                this.QuickCell(a)
              }, (a: QuickAct) => a.key)
            }
            .width('100%')

            Text('通知')
              .fontSize(this.winW * 0.0260)
              .fontColor(WP_SUB)
              .width('100%')
              .margin({ top: this.winW * 0.0300, bottom: this.winW * 0.0100 })

            ForEach(this.notes, (n: string, i: number) => {
              Row() {
                Text(n)
                  .fontSize(this.winW * 0.0300)
                  .fontColor(WP_TEXT)
              }
              .width('100%')
              .padding(this.winW * 0.0200)
              .backgroundColor(WP_TILE)
              .margin({ bottom: 4 })
            }, (n: string, i: number) => String(i) + n)

            Text('快捷开关只在界面里保存状态，不会真的切换硬件。')
              .fontSize(this.winW * 0.0220)
              .fontColor(WP_DIM)
              .width('100%')
              .padding({ top: this.winW * 0.0200 })
          }
          .width('100%')
          .padding(this.winW * 0.0300)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
