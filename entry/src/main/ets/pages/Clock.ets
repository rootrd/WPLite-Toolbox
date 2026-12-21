import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';
import { playCue } from '../common/Cues';

class AlarmItem {
  h: number = 0;
  m: number = 0;
  on: boolean = true;
  label: string = '';

  constructor(h: number, m: number, on: boolean, label: string) {
    this.h = h;
    this.m = m;
    this.on = on;
    this.label = label;
  }
}

class CityClock {
  name: string = '';
  off: number = 0;

  constructor(name: string, off: number) {
    this.name = name;
    this.off = off;
  }
}

function p2(n: number): string {
  return n < 10 ? '0' + n : String(n);
}

@Entry
@Component
struct ClockPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State tab: number = 0;
  private tabs: string[] = ['闹钟', '时钟', '计时器', '秒表'];
  @State alarms: AlarmItem[] = [];
  @State showAdd: boolean = false;
  @State pickH: string = '7';
  @State pickM: string = '0';
  @State pickLabel: string = '';
  @State nowMs: number = Date.now();
  private cities: CityClock[] = [new CityClock('北京', 8), new CityClock('东京', 9), new CityClock('伦敦', 0),
    new CityClock('纽约', -5), new CityClock('洛杉矶', -8), new CityClock('巴黎', 1), new CityClock('悉尼', 11),
    new CityClock('迪拜', 4)];
  @State tMin: string = '1';
  @State tSec: string = '0';
  @State tLeft: number = 0;
  @State tTotal: number = 0;
  @State tRunning: boolean = false;
  private tTimer: number = -1;
  @State swRun: boolean = false;
  @State swElapsed: number = 0;
  @State swLaps: string[] = [];
  private swStart: number = 0;
  private swTimer: number = -1;
  private clockTimer: number = -1;
  private lastMinKey: number = -1;
  @State ringText: string = '';

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    this.loadAlarms();
    this.clockTimer = setInterval(() => {
      this.nowMs = Date.now();
      this.checkAlarm();
    }, 1000);
  }

  aboutToDisappear(): void {
    if (this.clockTimer >= 0) {
      clearInterval(this.clockTimer);
      this.clockTimer = -1;
    }
    if (this.tTimer >= 0) {
      clearInterval(this.tTimer);
      this.tTimer = -1;
    }
    if (this.swTimer >= 0) {
      clearInterval(this.swTimer);
      this.swTimer = -1;
    }
  }

  private loadAlarms(): void {
    const raw: string = Store.getStr('clock.alarms', '');
    if (raw.length > 0) {
      try {
        this.alarms = JSON.parse(raw) as AlarmItem[];
      } catch (e) {
      }
    }
  }

  private saveAlarms(): void {
    Store.setStr('clock.alarms', JSON.stringify(this.alarms));
  }

  private checkAlarm(): void {
    const d: Date = new Date();
    const key: number = d.getHours() * 60 + d.getMinutes();
    if (this.lastMinKey === key) {
      return;
    }
    this.lastMinKey = key;
    for (let i = 0; i < this.alarms.length; i++) {
      const a: AlarmItem = this.alarms[i];
      if (a.on && a.h * 60 + a.m === key) {
        this.ringText = (a.label.length > 0 ? a.label : '闹钟') + ' · ' + p2(a.h) + ':' + p2(a.m);
        try {
          playCue(getContext(this) as common.UIAbilityContext, 'notify.wav');
        } catch (e) {
        }
        break;
      }
    }
  }

  private addAlarm(): void {
    const h: number = parseInt(this.pickH);
    const m: number = parseInt(this.pickM);
    if (isNaN(h) || isNaN(m) || h < 0 || h > 23 || m < 0 || m > 59) {
      promptAction.showToast({ message: '请输入 0-23 的小时和 0-59 的分钟' });
      return;
    }
    const next: AlarmItem[] = this.alarms.slice();
    next.push(new AlarmItem(h, m, true, this.pickLabel));
    next.sort((a: AlarmItem, b: AlarmItem) => (a.h * 60 + a.m) - (b.h * 60 + b.m));
    this.alarms = next;
    this.saveAlarms();
    this.showAdd = false;
    this.pickLabel = '';
  }

  private toggleAlarm(i: number, v: boolean): void {
    const next: AlarmItem[] = this.alarms.slice();
    next[i].on = v;
    this.alarms = next;
    this.saveAlarms();
  }

  private delAlarm(i: number): void {
    const next: AlarmItem[] = this.alarms.slice();
    next.splice(i, 1);
    this.alarms = next;
    this.saveAlarms();
  }

  private cityTime(off: number): string {
    const now: Date = new Date(this.nowMs);
    const utc: number = this.nowMs + now.getTimezoneOffset() * 60000;
    const d: Date = new Date(utc + off * 3600000);
    return p2(d.getHours()) + ':' + p2(d.getMinutes());
  }

  private cityDay(off: number): string {
    const now: Date = new Date(this.nowMs);
    const utc: number = this.nowMs + now.getTimezoneOffset() * 60000;
    const d: Date = new Date(utc + off * 3600000);
    const wd: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    let delta: string = '';
    if (off === 8) {
      delta = '本地';
    } else if (off > 8) {
      delta = '+' + String(off - 8) + ' 小时';
    } else {
      delta = String(off - 8) + ' 小时';
    }
    return (d.getMonth() + 1) + '/' + d.getDate() + ' ' + wd[d.getDay()] + ' · ' + delta;
  }

  private fmtTimer(sec: number): string {
    const mm: number = Math.floor(sec / 60);
    const ss: number = sec % 60;
    return p2(mm) + ':' + p2(ss);
  }

  private startTimer(): void {
    if (this.tLeft <= 0) {
      const mm: number = parseInt(this.tMin) || 0;
      const ss: number = parseInt(this.tSec) || 0;
      const total: number = mm * 60 + ss;
      if (total <= 0) {
        promptAction.showToast({ message: '请先输入倒计时时长' });
        return;
      }
      this.tTotal = total;
      this.tLeft = total;
    }
    this.tRunning = true;
    if (this.tTimer < 0) {
      this.tTimer = setInterval(() => {
        this.tickTimer();
      }, 1000);
    }
  }

  private pauseTimer(): void {
    this.tRunning = false;
  }

  private tickTimer(): void {
    if (!this.tRunning || this.tLeft <= 0) {
      return;
    }
    this.tLeft = this.tLeft - 1;
    if (this.tLeft <= 0) {
      this.tLeft = 0;
      this.tRunning = false;
      if (this.tTimer >= 0) {
        clearInterval(this.tTimer);
        this.tTimer = -1;
      }
      promptAction.showToast({ message: '时间到！' });
      try {
        playCue(getContext(this) as common.UIAbilityContext, 'notify.wav');
      } catch (e) {
      }
    }
  }

  private resetTimer(): void {
    this.tRunning = false;
    this.tLeft = 0;
    this.tTotal = 0;
    if (this.tTimer >= 0) {
      clearInterval(this.tTimer);
      this.tTimer = -1;
    }
  }

  private swFmt(ms: number): string {
    const cs: number = Math.floor(ms / 10) % 100;
    const s: number = Math.floor(ms / 1000) % 60;
    const m: number = Math.floor(ms / 60000);
    return p2(m) + ':' + p2(s) + '.' + p2(cs);
  }

  private swToggle(): void {
    if (this.swRun) {
      this.swRun = false;
      if (this.swTimer >= 0) {
        clearInterval(this.swTimer);
        this.swTimer = -1;
      }
    } else {
      this.swRun = true;
      this.swStart = Date.now() - this.swElapsed;
      this.swTimer = setInterval(() => {
        this.swElapsed = Date.now() - this.swStart;
      }, 33);
    }
  }

  private swLap(): void {
    if (!this.swRun) {
      return;
    }
    const n: number = this.swLaps.length + 1;
    const next: string[] = [this.swFmt(this.swElapsed)];
    for (let i = 0; i < this.swLaps.length; i++) {
      next.push(this.swLaps[i]);
    }
    this.swLaps = next;
  }

  private swReset(): void {
    this.swRun = false;
    this.swElapsed = 0;
    this.swLaps = [];
    if (this.swTimer >= 0) {
      clearInterval(this.swTimer);
      this.swTimer = -1;
    }
  }

  @Builder PivotRow() {
    Row() {
      ForEach(this.tabs, (t: string, i: number) => {
        Text(t)
          .fontSize(this.winW * 0.0320)
          .fontFamily(UI_FONT)
          .fontColor(i === this.tab ? WP_TEXT : WP_SUB)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .padding({ top: this.winW * 0.0200, bottom: this.winW * 0.0180 })
          .border({ width: { bottom: i === this.tab ? 2 : 0 }, color: WP_ACCENT })
          .onClick(() => {
            this.tab = i;
          })
      }, (t: string) => t)
    }
    .width('100%')
  }

  @Builder AlarmTab() {
    Column() {
      Row() {
        Text('闹钟')
          .fontSize(this.winW * 0.0400)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
        Blank()
        Text('＋ 添加闹钟')
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_ACCENT)
          .onClick(() => {
            this.pickH = '7';
            this.pickM = '0';
            this.pickLabel = '';
            this.showAdd = true;
          })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200 })

      if (this.alarms.length === 0) {
        Text('还没有闹钟。点右上角「添加闹钟」定一个。')
          .fontSize(this.winW * 0.0280)
          .fontColor(WP_SUB)
          .width('100%')
          .padding(this.winW * 0.0300)
      }

      List() {
        ForEach(this.alarms, (a: AlarmItem, i: number) => {
          ListItem() {
            Row() {
              Text(p2(a.h) + ':' + p2(a.m))
                .fontSize(this.winW * 0.0800)
                .fontWeight(FontWeight.Lighter)
                .fontColor(a.on ? WP_TEXT : WP_DIM)
              Column() {
                Text(a.label.length > 0 ? a.label : '闹钟')
                  .fontSize(this.winW * 0.0280)
                  .fontColor(a.on ? WP_SUB : WP_DIM)
                Text('删除')
                  .fontSize(this.winW * 0.0250)
                  .fontColor('#FF8A8A')
                  .margin({ top: this.winW * 0.0080 })
                  .onClick(() => {
                    this.delAlarm(i);
                  })
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: this.winW * 0.0300 })
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: a.on })
                .onChange((v: boolean) => {
                  this.toggleAlarm(i, v);
                })
            }
            .width('100%')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .backgroundColor(WP_TILE)
          }
        }, (a: AlarmItem, i: number) => String(i) + '#' + String(a.h) + ':' + String(a.m) + a.label + (a.on ? '1' : '0'))
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder WorldTab() {
    Column() {
      Text('世界时钟')
        .fontSize(this.winW * 0.0400)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
        .width('100%')
        .padding({ left: this.winW * 0.0300, top: this.winW * 0.0200, bottom: this.winW * 0.0100 })
      List() {
        ForEach(this.cities, (c: CityClock) => {
          ListItem() {
            Row() {
              Column() {
                Text(c.name)
                  .fontSize(this.winW * 0.0360)
                  .fontColor(WP_TEXT)
                Text(this.cityDay(c.off))
                  .fontSize(this.winW * 0.0240)
                  .fontColor(WP_SUB)
              }
              .alignItems(HorizontalAlign.Start)
              Blank()
              Text(this.cityTime(c.off))
                .fontSize(this.winW * 0.0560)
                .fontWeight(FontWeight.Lighter)
                .fontColor(WP_TEXT)
            }
            .width('100%')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0160, bottom: this.winW * 0.0160 })
            .backgroundColor(WP_TILE)
          }
        }, (c: CityClock) => c.name)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder TimerTab() {
    Column() {
      Text(this.fmtTimer(this.tLeft > 0 ? this.tLeft : (parseInt(this.tMin) || 0) * 60 + (parseInt(this.tSec) || 0)))
        .fontSize(this.winW * 0.1400)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
        .margin({ top: this.winW * 0.0600 })

      if (this.tLeft <= 0) {
        Row({ space: this.winW * 0.0200 }) {
          TextInput({ text: this.tMin, placeholder: '分' })
            .type(InputType.Number)
            .fontSize(this.winW * 0.0400)
            .textAlign(TextAlign.Center)
            .backgroundColor('#1F1F1F')
            .fontColor(WP_TEXT)
            .width(this.winW * 0.2000)
            .onChange((v: string) => {
              this.tMin = v;
            })
          Text('分')
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_SUB)
          TextInput({ text: this.tSec, placeholder: '秒' })
            .type(InputType.Number)
            .fontSize(this.winW * 0.0400)
            .textAlign(TextAlign.Center)
            .backgroundColor('#1F1F1F')
            .fontColor(WP_TEXT)
            .width(this.winW * 0.2000)
            .onChange((v: string) => {
              this.tSec = v;
            })
          Text('秒')
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_SUB)
        }
      } else {
        Text(this.tRunning ? '计时中…' : '已暂停')
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_SUB)
      }

      Row({ space: this.winW * 0.0200 }) {
        if (!this.tRunning) {
          Text(this.tLeft > 0 ? '继续' : '开始')
            .fontSize(this.winW * 0.0340)
            .fontColor('#FFFFFF')
            .padding({ left: this.winW * 0.06, right: this.winW * 0.06, top: this.winW * 0.02, bottom: this.winW * 0.02 })
            .backgroundColor(WP_ACCENT)
            .onClick(() => {
              this.startTimer();
            })
        } else {
          Text('暂停')
            .fontSize(this.winW * 0.0340)
            .fontColor('#FFFFFF')
            .padding({ left: this.winW * 0.06, right: this.winW * 0.06, top: this.winW * 0.02, bottom: this.winW * 0.02 })
            .backgroundColor('#555555')
            .onClick(() => {
              this.pauseTimer();
            })
        }
        Text('重置')
          .fontSize(this.winW * 0.0340)
          .fontColor(WP_TEXT)
          .padding({ left: this.winW * 0.06, right: this.winW * 0.06, top: this.winW * 0.02, bottom: this.winW * 0.02 })
          .backgroundColor('#333333')
          .onClick(() => {
            this.resetTimer();
          })
      }
      .margin({ top: this.winW * 0.0400 })

      Text('计时结束会玩提醒音。')
        .fontSize(this.winW * 0.0240)
        .fontColor(WP_DIM)
        .margin({ top: this.winW * 0.0300 })
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder StopwatchTab() {
    Column() {
      Text(this.swFmt(this.swElapsed))
        .fontSize(this.winW * 0.1300)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
        .margin({ top: this.winW * 0.0500 })

      Row({ space: this.winW * 0.0150 }) {
        Text(this.swRun ? '暂停' : '开始')
          .fontSize(this.winW * 0.0340)
          .fontColor('#FFFFFF')
          .padding({ left: this.winW * 0.05, right: this.winW * 0.05, top: this.winW * 0.018, bottom: this.winW * 0.018 })
          .backgroundColor(this.swRun ? '#555555' : WP_ACCENT)
          .onClick(() => {
            this.swToggle();
          })
        Text('记次')
          .fontSize(this.winW * 0.0340)
          .fontColor(WP_TEXT)
          .padding({ left: this.winW * 0.05, right: this.winW * 0.05, top: this.winW * 0.018, bottom: this.winW * 0.018 })
          .backgroundColor('#333333')
          .onClick(() => {
            this.swLap();
          })
        Text('重置')
          .fontSize(this.winW * 0.0340)
          .fontColor(WP_TEXT)
          .padding({ left: this.winW * 0.05, right: this.winW * 0.05, top: this.winW * 0.018, bottom: this.winW * 0.018 })
          .backgroundColor('#333333')
          .onClick(() => {
            this.swReset();
          })
      }
      .margin({ top: this.winW * 0.0300 })

      List() {
        ForEach(this.swLaps, (l: string, i: number) => {
          ListItem() {
            Row() {
              Text('记次 ' + String(this.swLaps.length - i))
                .fontSize(this.winW * 0.0280)
                .fontColor(WP_SUB)
              Blank()
              Text(l)
                .fontSize(this.winW * 0.0320)
                .fontColor(WP_TEXT)
            }
            .width('100%')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0120, bottom: this.winW * 0.0120 })
            .backgroundColor(WP_TILE)
          }
        }, (l: string, i: number) => String(i) + l)
      }
      .width('100%')
      .layoutWeight(1)
      .margin({ top: this.winW * 0.0200 })
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder AddAlarmSheet() {
    Column() {
      Text('添加闹钟')
        .fontSize(this.winW * 0.0420)
        .fontColor(WP_TEXT)
      Row({ space: this.winW * 0.0150 }) {
        TextInput({ text: this.pickH, placeholder: '时' })
          .type(InputType.Number)
          .fontSize(this.winW * 0.0600)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1F1F1F')
          .fontColor(WP_TEXT)
          .width(this.winW * 0.1800)
          .onChange((v: string) => {
            this.pickH = v;
          })
        Text(':')
          .fontSize(this.winW * 0.0600)
          .fontColor(WP_TEXT)
        TextInput({ text: this.pickM, placeholder: '分' })
          .type(InputType.Number)
          .fontSize(this.winW * 0.0600)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1F1F1F')
          .fontColor(WP_TEXT)
          .width(this.winW * 0.1800)
          .onChange((v: string) => {
            this.pickM = v;
          })
      }
      .margin({ top: this.winW * 0.0200 })
      TextInput({ text: this.pickLabel, placeholder: '标签（可选）' })
        .fontSize(this.winW * 0.0300)
        .fontColor(WP_TEXT)
        .placeholderColor(WP_DIM)
        .backgroundColor('#1F1F1F')
        .margin({ top: this.winW * 0.0200 })
        .onChange((v: string) => {
          this.pickLabel = v;
        })
      Row({ space: this.winW * 0.0200 }) {
        Text('取消')
          .fontSize(this.winW * 0.0320)
          .fontColor(WP_SUB)
          .onClick(() => {
            this.showAdd = false;
          })
        Text('保存')
          .fontSize(this.winW * 0.0320)
          .fontColor(WP_ACCENT)
          .onClick(() => {
            this.addAlarm();
          })
      }
      .margin({ top: this.winW * 0.0250 })
    }
    .width('100%')
    .padding(this.winW * 0.0400)
    .backgroundColor('#1C1C1C')
    .position({ x: 0, y: '50%' })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        WpHeader({ title: '时钟' })
        this.PivotRow()
        if (this.tab === 0) {
          this.AlarmTab()
        } else if (this.tab === 1) {
          this.WorldTab()
        } else if (this.tab === 2) {
          this.TimerTab()
        } else {
          this.StopwatchTab()
        }
      }
      .width('100%')
      .height('100%')

      if (this.showAdd) {
        this.AddAlarmSheet()
      }

      if (this.ringText.length > 0) {
        Column() {
          Text('⏰')
            .fontSize(this.winW * 0.1000)
            .fontColor(WP_ACCENT)
          Text(this.ringText)
            .fontSize(this.winW * 0.0600)
            .fontColor(WP_TEXT)
            .margin({ top: this.winW * 0.0200 })
          Text('停止')
            .fontSize(this.winW * 0.0360)
            .fontColor('#FFFFFF')
            .padding({ left: this.winW * 0.06, right: this.winW * 0.06, top: this.winW * 0.02, bottom: this.winW * 0.02 })
            .backgroundColor(WP_ACCENT)
            .margin({ top: this.winW * 0.0400 })
            .onClick(() => {
              this.ringText = '';
            })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#E6000000')
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
