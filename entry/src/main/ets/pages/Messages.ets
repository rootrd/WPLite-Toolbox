import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class SmsMsg {
  text: string = '';
  timeMs: number = 0;
  out: boolean = false;

  constructor(text: string, timeMs: number, out: boolean) {
    this.text = text;
    this.timeMs = timeMs;
    this.out = out;
  }
}

class SmsThread {
  num: string = '';
  name: string = '';
  msgs: SmsMsg[] = [];

  constructor(num: string, name: string) {
    this.num = num;
    this.name = name;
  }
}

@Entry
@Component
struct MessagesPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State threads: SmsThread[] = [];
  @State view: number = 0;
  @State cur: number = -1;
  @State draft: string = '';
  @State showNew: boolean = false;
  @State newNum: string = '';
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    this.load();
  }

  private load(): void {
    const raw: string = Store.getStr('sms.threads', '');
    if (raw.length > 0) {
      try {
        this.threads = JSON.parse(raw) as SmsThread[];
        return;
      } catch (e) {
      }
    }
    const now: number = Date.now();
    const t1: SmsThread = new SmsThread('10086', '中国移动');
    t1.msgs.push(new SmsMsg('【中国移动】您本月已使用流量 3.2GB，剩余 7.8GB，详情请回复 1。', now - 3600000, false));
    const t2: SmsThread = new SmsThread('13800001234', '小王');
    t2.msgs.push(new SmsMsg('周末有空吗？出来吃个饭？', now - 7200000, false));
    t2.msgs.push(new SmsMsg('好呀，周六中午怎么样？', now - 7100000, true));
    const t3: SmsThread = new SmsThread('10010', '中国联通');
    t3.msgs.push(new SmsMsg('【中国联通】您本月话费余额为 46.20 元。', now - 86400000, false));
    this.threads = [t1, t2, t3];
    this.save();
  }

  private save(): void {
    Store.setStr('sms.threads', JSON.stringify(this.threads));
  }

  private fmtTime(ms: number): string {
    const d: Date = new Date(ms);
    const hh: string = d.getHours() < 10 ? '0' + d.getHours() : String(d.getHours());
    const mm: string = d.getMinutes() < 10 ? '0' + d.getMinutes() : String(d.getMinutes());
    return hh + ':' + mm;
  }

  private lastText(t: SmsThread): string {
    if (t.msgs.length === 0) {
      return '';
    }
    return t.msgs[t.msgs.length - 1].text;
  }

  private lastTime(t: SmsThread): number {
    if (t.msgs.length === 0) {
      return 0;
    }
    return t.msgs[t.msgs.length - 1].timeMs;
  }

  private openThread(i: number): void {
    this.cur = i;
    this.view = 1;
    this.draft = '';
    setTimeout(() => {
      try {
        this.scroller.scrollToIndex(this.threads[i].msgs.length > 0 ? this.threads[i].msgs.length - 1 : 0);
      } catch (e) {
      }
    }, 200);
  }

  private sendDraft(): void {
    const text: string = this.draft.trim();
    if (text.length === 0 || this.cur < 0) {
      return;
    }
    const next: SmsThread[] = this.threads.slice();
    const th: SmsThread = next[this.cur];
    const msgs: SmsMsg[] = th.msgs.slice();
    msgs.push(new SmsMsg(text, Date.now(), true));
    th.msgs = msgs;
    this.threads = next;
    this.draft = '';
    this.save();
    setTimeout(() => {
      try {
        this.scroller.scrollToIndex(msgs.length - 1);
      } catch (e) {
      }
    }, 200);
  }

  private startNew(): void {
    const num: string = this.newNum.trim();
    if (num.length === 0) {
      promptAction.showToast({ message: '请输入对方号码' });
      return;
    }
    let idx: number = -1;
    for (let i = 0; i < this.threads.length; i++) {
      if (this.threads[i].num === num) {
        idx = i;
      }
    }
    if (idx < 0) {
      const next: SmsThread[] = this.threads.slice();
      next.push(new SmsThread(num, num));
      this.threads = next;
      idx = next.length - 1;
      this.save();
    }
    this.showNew = false;
    this.newNum = '';
    this.openThread(idx);
  }

  @Builder ListView() {
    Column() {
      Row() {
        Text('短信')
          .fontSize(this.winW * 0.0850)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
          .layoutWeight(1)
        Text('＋ 新短信')
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_ACCENT)
          .onClick(() => {
            this.newNum = '';
            this.showNew = true;
          })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200, bottom: this.winW * 0.0150 })

      List() {
        ForEach(this.threads, (t: SmsThread, i: number) => {
          ListItem() {
            Row() {
              Stack({ alignContent: Alignment.Center }) {
                Circle().width(this.winW * 0.1100).height(this.winW * 0.1100).fill('#0078D7')
                Text((t.name.length > 0 ? t.name.substring(0, 1) : '?'))
                  .fontSize(this.winW * 0.0450)
                  .fontColor('#FFFFFF')
              }
              Column() {
                Row() {
                  Text(t.name.length > 0 ? t.name : t.num)
                    .fontSize(this.winW * 0.0340)
                    .fontColor(WP_TEXT)
                    .maxLines(1)
                    .layoutWeight(1)
                  Text(this.fmtTime(this.lastTime(t)))
                    .fontSize(this.winW * 0.0240)
                    .fontColor(WP_SUB)
                }
                .width('100%')
                Text(this.lastText(t))
                  .fontSize(this.winW * 0.0270)
                  .fontColor(WP_SUB)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: this.winW * 0.0060 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .margin({ left: this.winW * 0.0250 })
            }
            .width('100%')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0160, bottom: this.winW * 0.0160 })
            .backgroundColor(WP_TILE)
            .onClick(() => {
              this.openThread(i);
            })
          }
        }, (t: SmsThread, i: number) => String(i) + t.num + String(this.lastTime(t)))
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      Text('短信保存在本机（演示收件箱/发件箱），不经过运营商。')
        .fontSize(this.winW * 0.0220)
        .fontColor(WP_DIM)
        .width('100%')
        .padding(this.winW * 0.0200)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder ThreadView() {
    Column() {
      WpHeader({
        title: this.threads[this.cur].name.length > 0 ? this.threads[this.cur].name : this.threads[this.cur].num,
        backAction: () => {
          this.view = 0;
        }
      })
      Text(this.threads[this.cur].num)
        .fontSize(this.winW * 0.0260)
        .fontColor(WP_SUB)
        .width('100%')
        .padding({ left: this.winW * 0.0300, bottom: this.winW * 0.0100 })

      List({ scroller: this.scroller }) {
        ForEach(this.threads[this.cur].msgs, (m: SmsMsg, i: number) => {
          ListItem() {
            Row() {
              if (m.out) {
                Blank()
              }
              Column() {
                Text(m.text)
                  .fontSize(this.winW * 0.0300)
                  .fontColor(WP_TEXT)
                  .padding(this.winW * 0.0200)
                  .backgroundColor(m.out ? '#005A9E' : '#1F1F1F')
                  .borderRadius(this.winW * 0.0120)
                  .width(this.winW * 0.6200)
                Text(this.fmtTime(m.timeMs))
                  .fontSize(this.winW * 0.0200)
                  .fontColor(WP_DIM)
                  .margin({ top: this.winW * 0.0040 })
              }
              .alignItems(m.out ? HorizontalAlign.End : HorizontalAlign.Start)
              if (!m.out) {
                Blank()
              }
            }
            .width('100%')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0060, bottom: this.winW * 0.0060 })
          }
        }, (m: SmsMsg, i: number) => String(i) + String(m.timeMs) + m.text)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      Row() {
        TextInput({ text: this.draft, placeholder: '输入短信' })
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#1A1A1A')
          .layoutWeight(1)
          .onChange((v: string) => {
            this.draft = v;
          })
        Text('发送')
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_ACCENT)
          .padding({ left: this.winW * 0.0200 })
          .onClick(() => {
            this.sendDraft();
          })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0100, bottom: this.winW * 0.0150 })
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder NewSheet() {
    Column() {
      Text('新短信')
        .fontSize(this.winW * 0.0400)
        .fontColor(WP_TEXT)
      TextInput({ text: this.newNum, placeholder: '对方号码' })
        .type(InputType.Number)
        .fontSize(this.winW * 0.0340)
        .fontColor(WP_TEXT)
        .placeholderColor(WP_DIM)
        .backgroundColor('#1F1F1F')
        .margin({ top: this.winW * 0.0200 })
        .onChange((v: string) => {
          this.newNum = v;
        })
      Row({ space: this.winW * 0.0250 }) {
        Text('取消')
          .fontSize(this.winW * 0.0320)
          .fontColor(WP_SUB)
          .onClick(() => {
            this.showNew = false;
          })
        Text('开始')
          .fontSize(this.winW * 0.0320)
          .fontColor(WP_ACCENT)
          .onClick(() => {
            this.startNew();
          })
      }
      .margin({ top: this.winW * 0.0250 })
    }
    .width('100%')
    .padding(this.winW * 0.0400)
    .backgroundColor('#1C1C1C')
    .position({ x: 0, y: '35%' })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        if (this.view === 0) {
          this.ListView()
        } else {
          this.ThreadView()
        }
      }
      .width('100%')
      .height('100%')

      if (this.showNew) {
        this.NewSheet()
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
