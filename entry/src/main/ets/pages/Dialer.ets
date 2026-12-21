import { display, promptAction } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMILIGHT } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class DialRec {
  num: string = '';
  timeMs: number = 0;

  constructor(num: string, timeMs: number) {
    this.num = num;
    this.timeMs = timeMs;
  }
}

@Entry
@Component
struct DialerPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State number: string = '';
  @State recs: DialRec[] = [];

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    const raw: string = Store.getStr('dial.history', '');
    if (raw.length > 0) {
      try {
        this.recs = JSON.parse(raw) as DialRec[];
      } catch (e) {
      }
    }
  }

  private pushDigit(d: string): void {
    if (this.number.length < 24) {
      this.number = this.number + d;
    }
  }

  private backspace(): void {
    if (this.number.length > 0) {
      this.number = this.number.substring(0, this.number.length - 1);
    }
  }

  private dial(): void {
    const num: string = this.number.trim();
    if (num.length === 0) {
      promptAction.showToast({ message: '请输入号码' });
      return;
    }
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const want: Want = { action: 'ohos.want.action.dial', uri: 'tel:' + num };
      ctx.startAbility(want).catch((err: BusinessError) => {
        promptAction.showToast({ message: '无法呼出：' + err.message });
      });
      const next: DialRec[] = [new DialRec(num, Date.now())];
      for (let i = 0; i < this.recs.length && next.length < 20; i++) {
        next.push(this.recs[i]);
      }
      this.recs = next;
      Store.setStr('dial.history', JSON.stringify(next));
    } catch (err) {
      promptAction.showToast({ message: '无法呼出：' + (err as Error).message });
    }
  }

  private fmtTime(ms: number): string {
    const d: Date = new Date(ms);
    const hh: string = d.getHours() < 10 ? '0' + d.getHours() : String(d.getHours());
    const mm: string = d.getMinutes() < 10 ? '0' + d.getMinutes() : String(d.getMinutes());
    return (d.getMonth() + 1) + '/' + d.getDate() + ' ' + hh + ':' + mm;
  }

  @Builder Key(d: string, sub: string) {
    Column() {
      Text(d)
        .fontSize(this.winW * 0.0700)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
      if (sub.length > 0) {
        Text(sub)
          .fontSize(this.winW * 0.0200)
          .fontColor(WP_SUB)
      }
    }
    .width(this.winW * 0.2300)
    .height(this.winW * 0.1700)
    .justifyContent(FlexAlign.Center)
    .borderRadius(this.winW * 0.0100)
    .backgroundColor(WP_TILE)
    .onClick(() => {
      this.pushDigit(d);
    })
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({ title: '拨号' })

      Text(this.number.length > 0 ? this.number : '输入号码')
        .fontSize(this.winW * 0.0800)
        .fontWeight(FontWeight.Lighter)
        .fontColor(this.number.length > 0 ? WP_TEXT : WP_DIM)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: this.winW * 0.0300, bottom: this.winW * 0.0200 })

      Column({ space: this.winW * 0.0120 }) {
        Row({ space: this.winW * 0.0120 }) {
          this.Key('1', '')
          this.Key('2', 'ABC')
          this.Key('3', 'DEF')
        }
        Row({ space: this.winW * 0.0120 }) {
          this.Key('4', 'GHI')
          this.Key('5', 'JKL')
          this.Key('6', 'MNO')
        }
        Row({ space: this.winW * 0.0120 }) {
          this.Key('7', 'PQRS')
          this.Key('8', 'TUV')
          this.Key('9', 'WXYZ')
        }
        Row({ space: this.winW * 0.0120 }) {
          this.Key('*', '')
          this.Key('0', '+')
          this.Key('#', '')
        }
      }

      Row() {
        Text('⌫')
          .fontSize(this.winW * 0.0500)
          .fontColor(WP_SUB)
          .width(this.winW * 0.2000)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.backspace();
          })
        Text('拨打')
          .fontSize(this.winW * 0.0400)
          .fontColor('#FFFFFF')
          .textAlign(TextAlign.Center)
          .width(this.winW * 0.3600)
          .height(this.winW * 0.1200)
          .backgroundColor(WP_ACCENT)
          .borderRadius(this.winW * 0.0600)
          .onClick(() => {
            this.dial();
          })
        Text(' ').width(this.winW * 0.2000)
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ top: this.winW * 0.0200 })

      if (this.recs.length > 0) {
        Text('最近拨出')
          .fontSize(this.winW * 0.0260)
          .fontColor(WP_SUB)
          .width('100%')
          .padding({ left: this.winW * 0.0300, top: this.winW * 0.0200, bottom: this.winW * 0.0080 })
        List() {
          ForEach(this.recs, (r: DialRec, i: number) => {
            ListItem() {
              Row() {
                Text(r.num)
                  .fontSize(this.winW * 0.0320)
                  .fontColor(WP_TEXT)
                  .layoutWeight(1)
                Text(this.fmtTime(r.timeMs))
                  .fontSize(this.winW * 0.0240)
                  .fontColor(WP_SUB)
              }
              .width('100%')
              .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0140, bottom: this.winW * 0.0140 })
              .backgroundColor(WP_TILE)
              .onClick(() => {
                this.number = r.num;
              })
            }
          }, (r: DialRec, i: number) => String(i) + r.num + String(r.timeMs))
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      } else {
        Blank()
      }

      Text('拨打会打开系统电话应用。')
        .fontSize(this.winW * 0.0220)
        .fontColor(WP_DIM)
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: this.winW * 0.0100, bottom: this.winW * 0.0150 })
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
