import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMIBOLD } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store, pad2, dayKey } from '../core/Store';

interface CalEvent {
  id: string;
  day: string;
  start: string;
  end: string;
  title: string;
  note: string;
}

@Entry
@Component
struct CalendarPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State year: number = 2026;
  @State month: number = 11;
  @State selYear: number = 2026;
  @State selMonth: number = 11;
  @State selDay: number = 13;
  @State events: CalEvent[] = [];
  @State showEdit: boolean = false;
  @State edId: string = '';
  @State edDay: string = '';
  @State edStart: string = '09:00';
  @State edEnd: string = '10:00';
  @State edTitle: string = '';
  @State edNote: string = '';
  private weekNames: string[] = ['日', '一', '二', '三', '四', '五', '六'];

  aboutToAppear(): void {
    registerCalcFonts();
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    Store.init(getContext(this) as common.Context);
    this.load();
    const now: Date = new Date();
    this.year = now.getFullYear();
    this.month = now.getMonth();
    this.selYear = this.year;
    this.selMonth = this.month;
    this.selDay = now.getDate();
  }

  // ---------- 存储 ----------
  private load(): void {
    const raw: string = Store.getStr('cal.events', '');
    if (raw.length === 0) {
      this.events = [];
      return;
    }
    try {
      const arr: CalEvent[] = JSON.parse(raw) as CalEvent[];
      const out: CalEvent[] = [];
      for (let i = 0; i < arr.length; i++) {
        const e: CalEvent = arr[i];
        if (typeof e === 'object' && typeof e.day === 'string' && typeof e.title === 'string') {
          out.push({
            id: typeof e.id === 'string' ? e.id : 'e' + i + '_' + e.day,
            day: e.day,
            start: typeof e.start === 'string' ? e.start : '09:00',
            end: typeof e.end === 'string' ? e.end : '',
            title: e.title,
            note: typeof e.note === 'string' ? e.note : ''
          });
        }
      }
      this.events = out;
    } catch (err) {
      this.events = [];
    }
  }

  private save(): void {
    Store.setStr('cal.events', JSON.stringify(this.events));
  }

  // ---------- 日期工具 ----------
  private firstWeekday(): number {
    return new Date(this.year, this.month, 1).getDay();
  }

  private daysInMonth(y: number, m: number): number {
    return new Date(y, m + 1, 0).getDate();
  }

  private prevMonth(): void {
    if (this.month === 0) {
      this.month = 11;
      this.year = this.year - 1;
    } else {
      this.month = this.month - 1;
    }
  }

  private nextMonth(): void {
    if (this.month === 11) {
      this.month = 0;
      this.year = this.year + 1;
    } else {
      this.month = this.month + 1;
    }
  }

  private cells(): number[] {
    const out: number[] = [];
    const lead: number = this.firstWeekday();
    const dim: number = this.daysInMonth(this.year, this.month);
    const prevDim: number = this.daysInMonth(this.month === 0 ? this.year - 1 : this.year, this.month === 0 ? 11 : this.month - 1);
    for (let i = 0; i < lead; i++) {
      out.push(-(prevDim - lead + 1 + i));
    }
    for (let d = 1; d <= dim; d++) {
      out.push(d);
    }
    let next: number = 1;
    while (out.length % 7 !== 0 || out.length < 35) {
      out.push(-1000 - next);
      next = next + 1;
    }
    return out;
  }

  private rowCount(): number {
    return this.cells().length / 7;
  }

  private isToday(d: number): boolean {
    const now: Date = new Date();
    return d === now.getDate() && this.month === now.getMonth() && this.year === now.getFullYear();
  }

  private isSel(d: number): boolean {
    return d === this.selDay && this.month === this.selMonth && this.year === this.selYear;
  }

  private weekNameOf(d: number): string {
    const w: number = new Date(this.selYear, this.selMonth, d).getDay();
    return this.weekNames[w];
  }

  private selKey(): string {
    return dayKey(this.selYear, this.selMonth, this.selDay);
  }

  private eventsOf(key: string): CalEvent[] {
    const out: CalEvent[] = [];
    for (let i = 0; i < this.events.length; i++) {
      if (this.events[i].day === key) {
        out.push(this.events[i]);
      }
    }
    out.sort((a: CalEvent, b: CalEvent) => a.start < b.start ? -1 : (a.start > b.start ? 1 : 0));
    return out;
  }

  private dayEvents(): CalEvent[] {
    return this.eventsOf(this.selKey());
  }

  private hasDot(y: number, m: number, d: number): boolean {
    const key: string = dayKey(y, m, d);
    for (let i = 0; i < this.events.length; i++) {
      if (this.events[i].day === key) {
        return true;
      }
    }
    return false;
  }

  private gotoToday(): void {
    const now: Date = new Date();
    this.year = now.getFullYear();
    this.month = now.getMonth();
    this.selYear = this.year;
    this.selMonth = this.month;
    this.selDay = now.getDate();
  }

  // ---------- 编辑 ----------
  private openAdd(): void {
    this.edId = '';
    this.edDay = this.selKey();
    this.edStart = '09:00';
    this.edEnd = '10:00';
    this.edTitle = '';
    this.edNote = '';
    this.showEdit = true;
  }

  private openEdit(e: CalEvent): void {
    this.edId = e.id;
    this.edDay = e.day;
    this.edStart = e.start;
    this.edEnd = e.end;
    this.edTitle = e.title;
    this.edNote = e.note;
    this.showEdit = true;
  }

  private isTimeOk(t: string): boolean {
    if (t.length === 0) {
      return true;
    }
    const parts: string[] = t.split(':');
    if (parts.length !== 2) {
      return false;
    }
    if (parts[0].length === 0 || parts[0].length > 2 || parts[1].length !== 2) {
      return false;
    }
    const h: number = Number(parts[0]);
    const mi: number = Number(parts[1]);
    if (Number.isNaN(h) || Number.isNaN(mi)) {
      return false;
    }
    return h >= 0 && h < 24 && mi >= 0 && mi < 60;
  }

  private normTime(t: string): string {
    const parts: string[] = t.split(':');
    if (parts.length !== 2) {
      return t;
    }
    return pad2(Number(parts[0])) + ':' + parts[1];
  }

  private doSave(): void {
    const title: string = this.edTitle.trim();
    if (title.length === 0) {
      promptAction.showToast({ message: '请填写日程标题' });
      return;
    }
    if (!this.isTimeOk(this.edStart) || !this.isTimeOk(this.edEnd)) {
      promptAction.showToast({ message: '时间格式 HH:mm' });
      return;
    }
    const start: string = this.normTime(this.edStart.trim());
    const end: string = this.normTime(this.edEnd.trim());
    const note: string = this.edNote.trim();
    const next: CalEvent[] = [];
    let replaced: boolean = false;
    for (let i = 0; i < this.events.length; i++) {
      const e: CalEvent = this.events[i];
      if (this.edId.length > 0 && e.id === this.edId) {
        next.push({ id: e.id, day: this.edDay, start: start, end: end, title: title, note: note });
        replaced = true;
      } else {
        next.push(e);
      }
    }
    if (!replaced) {
      next.push({
        id: 'e' + Date.now() + '_' + Math.floor(Math.random() * 1000),
        day: this.edDay,
        start: start,
        end: end,
        title: title,
        note: note
      });
    }
    this.events = next;
    this.save();
    this.showEdit = false;
    promptAction.showToast({ message: replaced ? '已保存' : '已添加' });
  }

  private doDelete(): void {
    if (this.edId.length === 0) {
      return;
    }
    const next: CalEvent[] = [];
    for (let i = 0; i < this.events.length; i++) {
      if (this.events[i].id !== this.edId) {
        next.push(this.events[i]);
      }
    }
    this.events = next;
    this.save();
    this.showEdit = false;
    promptAction.showToast({ message: '已删除' });
  }

  // ---------- 视图 ----------
  @Builder DayCell(v: number, idx: number) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        if (v > 0 && this.isSel(v)) {
          Row() {
          }
          .width(this.winW * 0.0980)
          .height(this.winW * 0.0980)
          .borderRadius(this.winW * 0.0490)
          .backgroundColor(this.isToday(v) ? WP_ACCENT : '#FFFFFF')
        }
        if (v > 0) {
          Text(String(v))
            .fontSize(this.winW * 0.0360)
            .fontFamily(this.isSel(v) || this.isToday(v) ? UI_FONT_SEMIBOLD : UI_FONT)
            .fontColor(this.isSel(v) ? (this.isToday(v) ? '#FFFFFF' : '#000000') : (this.isToday(v) ? WP_ACCENT : WP_TEXT))
        }
      }
      .width('100%')
      .height(this.winW * 0.0900)

      Row() {
      }
      .width(this.winW * 0.0120)
      .height(this.winW * 0.0120)
      .borderRadius(this.winW * 0.0060)
      .backgroundColor(v > 0 && this.hasDot(this.year, this.month, v) ? WP_ACCENT : '#00000000')
    }
    .layoutWeight(1)
    .height(this.winW * 0.1200)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (v > 0) {
        this.selDay = v;
        this.selMonth = this.month;
        this.selYear = this.year;
      }
    })
  }

  @Builder EventRow(e: CalEvent) {
    Row() {
      Column() {
        Text(e.start + (e.end.length > 0 ? ' - ' + e.end : ''))
          .fontSize(this.winW * 0.0270)
          .fontFamily(UI_FONT)
          .fontColor(WP_ACCENT)
          .width('100%')
        Text(e.title)
          .fontSize(this.winW * 0.0320)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: this.winW * 0.0080 })
        if (e.note.length > 0) {
          Text(e.note)
            .fontSize(this.winW * 0.0260)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .width('100%')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: this.winW * 0.0060 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('\u203A')
        .fontSize(this.winW * 0.0400)
        .fontColor(WP_DIM)
    }
    .width('100%')
    .padding({ top: this.winW * 0.0300, bottom: this.winW * 0.0300, left: this.winW * 0.0450, right: this.winW * 0.0450 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.openEdit(e);
    })
  }

  @Builder DayPanel() {
    Column() {
      Row() {
        Column() {
          Text(this.selYear + ' 年 ' + (this.selMonth + 1) + ' 月 ' + this.selDay + ' 日')
            .fontSize(this.winW * 0.0400)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor(WP_TEXT)
          Text('星期' + this.weekNameOf(this.selDay) + ' · ' +
            (this.dayEvents().length === 0 ? '无日程' : this.dayEvents().length + ' 个日程'))
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .margin({ top: this.winW * 0.0080 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text('\uFF0B')
          .fontSize(this.winW * 0.0450)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .width(this.winW * 0.1200)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.openAdd();
          })
      }
      .width('100%')
      .padding(this.winW * 0.0450)
      .alignItems(VerticalAlign.Center)

      ForEach(this.dayEvents(), (e: CalEvent) => {
        this.EventRow(e)
        Column()
          .width('100%')
          .height(1)
          .backgroundColor('#262626')
      }, (e: CalEvent) => e.id + e.start + e.title)
    }
    .width('100%')
    .backgroundColor(WP_TILE)
  }

  @Builder EditSheet() {
    Stack({ alignContent: Alignment.Center }) {
      Column({ space: this.winW * 0.0180 }) {
        Text(this.edId.length > 0 ? '编辑日程' : '新建日程')
          .fontSize(this.winW * 0.0400)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
          .width('100%')
        Text(this.edDay + '  星期' + this.weekNameOf(Number(this.edDay.substring(8))))
          .fontSize(this.winW * 0.0270)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
          .width('100%')

        TextInput({ placeholder: '标题', text: this.edTitle })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#2B2B2B')
          .height(this.winW * 0.1100)
          .onChange((v: string) => {
            this.edTitle = v;
          })

        Row({ space: this.winW * 0.0200 }) {
          TextInput({ placeholder: '开始 09:00', text: this.edStart })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#2B2B2B')
            .height(this.winW * 0.1100)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.edStart = v;
            })
          TextInput({ placeholder: '结束 10:00', text: this.edEnd })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#2B2B2B')
            .height(this.winW * 0.1100)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.edEnd = v;
            })
        }
        .width('100%')

        TextArea({ placeholder: '备注', text: this.edNote })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#2B2B2B')
          .height(this.winW * 0.2200)
          .onChange((v: string) => {
            this.edNote = v;
          })

        Row() {
          if (this.edId.length > 0) {
            Text('删除')
              .fontSize(this.winW * 0.0300)
              .fontFamily(UI_FONT)
              .fontColor('#FF6B6B')
              .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
              .onClick(() => {
                this.doDelete();
              })
          }
          Blank()
          Text('取消')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor('#CCCCCC')
            .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .onClick(() => {
              this.showEdit = false;
            })
          Text('保存')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor('#FFFFFF')
            .backgroundColor(WP_ACCENT)
            .padding({ left: this.winW * 0.0550, right: this.winW * 0.0550, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .margin({ left: this.winW * 0.0200 })
            .onClick(() => {
              this.doSave();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width(this.winW * 0.8600)
      .padding(this.winW * 0.0450)
      .backgroundColor(WP_TILE)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#CC000000')
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        WpHeader({ title: '日历' })

        Row() {
          Text('\u2039')
            .fontSize(this.winW * 0.0560)
            .fontColor(WP_SUB)
            .width(this.winW * 0.1400)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.prevMonth();
            })
          Text(this.year + ' 年 ' + (this.month + 1) + ' 月')
            .fontSize(this.winW * 0.0420)
            .fontFamily(UI_FONT)
            .fontColor(WP_TEXT)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.gotoToday();
            })
          Text('\u203A')
            .fontSize(this.winW * 0.0560)
            .fontColor(WP_SUB)
            .width(this.winW * 0.1400)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.nextMonth();
            })
        }
        .width('100%')
        .height(this.winW * 0.1200)
        .alignItems(VerticalAlign.Center)

        Row() {
          ForEach(this.weekNames, (w: string, i: number) => {
            Text(w)
              .fontSize(this.winW * 0.0300)
              .fontFamily(UI_FONT)
              .fontColor(WP_DIM)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
          }, (w: string) => w)
        }
        .width('100%')
        .height(this.winW * 0.0800)
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            ForEach(this.rowCount() === 5 ? [0, 1, 2, 3, 4] : [0, 1, 2, 3, 4, 5], (r: number) => {
              Row() {
                ForEach([0, 1, 2, 3, 4, 5, 6], (c: number) => {
                  this.DayCell(this.cells()[r * 7 + c], r * 7 + c)
                }, (c: number) => 'c' + c)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }, (r: number) => 'r' + r)

            Column()
              .width('100%')
              .height(this.winW * 0.0300)

            this.DayPanel()

            Column()
              .width('100%')
              .height(this.winW * 0.1000)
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
      .height('100%')

      if (this.showEdit) {
        this.EditSheet()
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset, left: this.winW * 0.0300, right: this.winW * 0.0300 })
    .backgroundColor(WP_BG)
  }
}
