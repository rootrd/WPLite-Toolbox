import { DateCalc, DateDiff, DateYmd } from '../core/DateCalc';
import { UI_FONT } from '../common/Fonts';

/**
 * WP10 日期计算页 —— 视觉层 1:1 复刻。
 * 参考真机截图 wp_ss_20261212_0006.png（1440x2560，body = 截图 y 200..2416）。
 * 几何基准 W = 1440，所有 y / 字号 / 图标尺寸统一乘 k = bodyW / 1440，
 * 内容全部左对齐贴 body 顶部（x = 40 = 0.0278W），整页纯黑，无键盘、无面板。
 */

const BASE_W: number = 1440;
const PAD_L: number = 40;

@Component
export struct DateView {
  @Prop isDark: boolean = true;
  @Prop bodyW: number = 360;
  @Prop bodyH: number = 560;
  @State mode: number = 0;
  @State fromY: number = 2024;
  @State fromM: number = 1;
  @State fromD: number = 1;
  @State toY: number = 2025;
  @State toM: number = 1;
  @State toD: number = 1;
  @State addY: number = 0;
  @State addM: number = 0;
  @State addD: number = 30;
  @State subtract: boolean = false;
  @State mainText: string = '';
  @State subText: string = '';
  @State detailText: string = '';
  // 日期 / 加减量 选择层（自定义弹层，复用既有 bump 步进交互）
  @State pickOpen: boolean = false;
  @State pickWhich: number = 0;

  aboutToAppear(): void {
    const now: Date = new Date();
    this.fromY = now.getFullYear();
    this.fromM = now.getMonth() + 1;
    this.fromD = now.getDate();
    // WP10 首屏 至 = 自，差异显示「相同日期」
    this.toY = this.fromY;
    this.toM = this.fromM;
    this.toD = this.fromD;
    this.refresh();
  }

  // ---------- 主题（深色为 WP10 真机取色） ----------

  private pageColor(): string {
    return this.isDark ? '#000000' : '#FFFFFF';
  }

  private textColor(): string {
    return this.isDark ? '#FFFFFF' : '#1A1A1A';
  }

  private mutedColor(): string {
    return this.isDark ? '#999999' : '#666666';
  }

  private accentColor(): string {
    return this.isDark ? '#0D286A' : '#0078D7';
  }

  /** 日历图标的蓝色比文字强调色亮一档，深色背景上才看得清（WP10 真机同色） */
  private iconColor(): string {
    return this.isDark ? '#3E6FBF' : '#0078D7';
  }

  private panelColor(): string {
    return this.isDark ? '#1F1F1F' : '#F3F3F3';
  }

  private scrimColor(): string {
    return this.isDark ? '#B3000000' : '#66000000';
  }

  // ---------- 几何（1440 设计空间 -> bodyW 缩放） ----------

  private k(): number {
    return this.bodyW / BASE_W;
  }

  private px(v: number): number {
    return v * this.k();
  }

  private fMode(): number {
    return this.px(47);
  }

  private fLabel(): number {
    return this.px(47);
  }

  private fDate(): number {
    return this.px(47);
  }

  private fResult(): number {
    return this.px(79);
  }

  private fSub(): number {
    return this.px(40);
  }

  private lh(f: number): number {
    return f * 1.3;
  }

  /** 顶部各块 y（组件左上角，已把行内留白折算进 0.2 倍字号） */
  private yMode(): number {
    return this.px(48);
  }

  private yLabel1(): number {
    return this.px(178);
  }

  private yDate1(): number {
    return this.px(257);
  }

  private yLabel2(): number {
    return this.px(415);
  }

  private yDate2(): number {
    return this.px(489);
  }

  private yLabel3(): number {
    return this.px(646);
  }

  private yResult(): number {
    return this.px(704);
  }

  private ySub(): number {
    return this.px(812);
  }

  // ---------- 状态 ----------

  private dateOf(which: number): DateYmd {
    if (which === 0) {
      const a: DateYmd = { year: this.fromY, month: this.fromM, day: this.fromD };
      return a;
    }
    const b: DateYmd = { year: this.toY, month: this.toM, day: this.toD };
    return b;
  }

  private setDate(which: number, d: DateYmd): void {
    if (d.year < 1 || d.year > 9999) {
      return;
    }
    if (which === 0) {
      this.fromY = d.year;
      this.fromM = d.month;
      this.fromD = d.day;
    } else {
      this.toY = d.year;
      this.toM = d.month;
      this.toD = d.day;
    }
    this.refresh();
  }

  private bump(which: number, field: number, delta: number): void {
    if (which === 2) {
      if (field === 0) {
        this.addY = Math.max(0, Math.min(999, this.addY + delta));
      } else if (field === 1) {
        this.addM = Math.max(0, Math.min(999, this.addM + delta));
      } else {
        this.addD = Math.max(0, Math.min(9999, this.addD + delta));
      }
      this.refresh();
      return;
    }
    const base: DateYmd = this.dateOf(which);
    let r: DateYmd = base;
    const up: boolean = delta > 0;
    if (field === 0) {
      r = DateCalc.add(base, 1, 0, 0, !up);
    } else if (field === 1) {
      r = DateCalc.add(base, 0, 1, 0, !up);
    } else {
      r = DateCalc.add(base, 0, 0, 1, !up);
    }
    this.setDate(which, r);
  }

  private fieldValue(which: number, field: number): number {
    if (which === 2) {
      if (field === 0) {
        return this.addY;
      }
      if (field === 1) {
        return this.addM;
      }
      return this.addD;
    }
    if (which === 0) {
      if (field === 0) {
        return this.fromY;
      }
      if (field === 1) {
        return this.fromM;
      }
      return this.fromD;
    }
    if (field === 0) {
      return this.toY;
    }
    if (field === 1) {
      return this.toM;
    }
    return this.toD;
  }

  // ---------- 结果文案 ----------

  /** 差值文案：0 年 0 月 0 天 -> 相同日期；否则省略为 0 的部分，如 1 天、3 年 2 个月 5 天。 */
  private diffText(d: DateDiff): string {
    if (d.years === 0 && d.months === 0 && d.days === 0) {
      return '相同日期';
    }
    let s: string = '';
    if (d.years > 0) {
      s = s + String(d.years) + ' 年 ';
    }
    if (d.months > 0) {
      s = s + String(d.months) + ' 个月 ';
    }
    if (d.days > 0) {
      s = s + String(d.days) + ' 天';
    }
    while (s.length > 0 && s.charAt(s.length - 1) === ' ') {
      s = s.substring(0, s.length - 1);
    }
    return (d.negative ? '-' : '') + s;
  }

  private refresh(): void {
    const f: DateYmd = this.dateOf(0);
    if (this.mode === 0) {
      const t: DateYmd = this.dateOf(1);
      const d: DateDiff = DateCalc.diff(f, t);
      this.mainText = this.diffText(d);
      const same: boolean = d.years === 0 && d.months === 0 && d.days === 0;
      const tot: number = d.totalDays < 0 ? -d.totalDays : d.totalDays;
      this.subText = same ? '' : '共 ' + String(tot) + ' 天';
      // WP10 只显示「差异」+ 结果，不额外显示起止日期行
      this.detailText = '';
    } else {
      const r: DateYmd = DateCalc.add(f, this.addY, this.addM, this.addD, this.subtract);
      this.mainText = DateCalc.format(r);
      this.subText = DateCalc.weekdayName(r);
      this.detailText = (this.subtract ? '减去 ' : '加上 ') + String(this.addY) + ' 年 ' +
        String(this.addM) + ' 个月 ' + String(this.addD) + ' 天';
    }
  }

  private modeName(): string {
    return this.mode === 0 ? '日期之间的相隔时间' : '加减日期';
  }

  private amountText(): string {
    return String(this.addY) + ' 年 ' + String(this.addM) + ' 个月 ' + String(this.addD) + ' 天';
  }

  // ---------- 选择层 ----------

  private openPick(which: number): void {
    this.pickWhich = which;
    this.pickOpen = true;
  }

  private pickValue(field: number): number {
    if (this.pickWhich === 2) {
      return this.fieldValue(2, field);
    }
    return this.fieldValue(this.pickWhich, field);
  }

  // ---------- 图形（Path，全部按 k 缩放） ----------

  private rectCmd(x0: number, y0: number, x1: number, y1: number): string {
    return 'M' + String(this.px(x0)) + ' ' + String(this.px(y0)) +
      ' H' + String(this.px(x1)) + ' V' + String(this.px(y1)) +
      ' H' + String(this.px(x0)) + ' Z ';
  }

  /** 48x45 日历图标（外框 + 顶部双耳 + 表头分隔线 + 日期点阵），整块填充。 */
  private calendarCommands(): string {
    let c: string = '';
    c = c + this.rectCmd(0, 0, 48, 3);
    c = c + this.rectCmd(0, 0, 3, 45);
    c = c + this.rectCmd(45, 0, 48, 45);
    c = c + this.rectCmd(0, 42, 48, 45);
    c = c + this.rectCmd(3, 12, 45, 15);
    c = c + this.rectCmd(9, 0, 12, 9);
    c = c + this.rectCmd(36, 0, 39, 9);
    c = c + this.rectCmd(18, 18, 21, 21);
    c = c + this.rectCmd(27, 18, 30, 21);
    c = c + this.rectCmd(36, 18, 39, 21);
    c = c + this.rectCmd(9, 24, 12, 27);
    c = c + this.rectCmd(18, 24, 21, 27);
    c = c + this.rectCmd(27, 24, 30, 27);
    c = c + this.rectCmd(36, 24, 39, 27);
    c = c + this.rectCmd(9, 30, 12, 33);
    c = c + this.rectCmd(18, 30, 21, 33);
    c = c + this.rectCmd(27, 30, 30, 33);
    c = c + this.rectCmd(36, 30, 39, 33);
    c = c + this.rectCmd(9, 36, 12, 39);
    c = c + this.rectCmd(18, 36, 21, 39);
    c = c + this.rectCmd(27, 36, 30, 39);
    return c;
  }

  /** 下拉箭头：开口 V，宽 wDesign 高 hDesign。 */
  private chevCommands(wDesign: number, hDesign: number): string {
    const w: number = this.px(wDesign);
    const h: number = this.px(hDesign);
    const sw: number = this.px(3.6);
    return 'M' + String(sw / 2) + ' ' + String(sw / 2) +
      ' L' + String(w / 2) + ' ' + String(h - sw / 2) +
      ' L' + String(w - sw / 2) + ' ' + String(sw / 2);
  }

  // ---------- 菜单 / 弹层 ----------

  @Builder
  ModeMenu() {
    Menu() {
      MenuItem({ content: '日期之间的相隔时间' })
        .onClick(() => {
          this.mode = 0;
          this.refresh();
        })
      MenuItem({ content: '加减日期' })
        .onClick(() => {
          this.mode = 1;
          this.refresh();
        })
    }
  }

  @Builder
  PickRow(unit: string, field: number) {
    Row() {
      Text(unit)
        .fontSize(this.fLabel()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fLabel()))
        .fontColor(this.mutedColor())
        .width(this.px(96))
      Text('\u2212')
        .fontSize(this.fLabel()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fLabel()))
        .fontColor(this.accentColor())
        .width(this.px(88))
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.bump(this.pickWhich, field, -1);
        })
      Text(String(this.pickValue(field)))
        .fontSize(this.fLabel()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fLabel()))
        .fontColor(this.textColor())
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
      Text('+')
        .fontSize(this.fLabel()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fLabel()))
        .fontColor(this.accentColor())
        .width(this.px(88))
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.bump(this.pickWhich, field, 1);
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ top: this.px(10) })
  }

  @Builder
  PickerOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.scrimColor())
        .onClick(() => {
          this.pickOpen = false;
        })
      Column() {
        Text(this.pickWhich === 2 ? '加减数量' : '选择日期')
          .fontSize(this.px(34)).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.px(34)))
          .fontColor(this.mutedColor())
          .width('100%')
        this.PickRow('年', 0);
        this.PickRow('月', 1);
        this.PickRow('日', 2);
        Text('完成')
          .fontSize(this.px(38)).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.px(38)))
          .fontColor(this.accentColor())
          .width('100%')
          .textAlign(TextAlign.End)
          .margin({ top: this.px(14) })
          .onClick(() => {
            this.pickOpen = false;
          })
      }
      .width(this.bodyW * 0.82)
      .padding({
        left: this.px(34), right: this.px(34),
        top: this.px(28), bottom: this.px(22)
      })
      .backgroundColor(this.panelColor())
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 48x49 日历图标（WP10 日期行右侧的小蓝日历）。用 Rect 拼装而不是 Path：
   * ArkUI 的 Path commands 在 fill 模式下这条复合路径不落笔，Rect 稳定可控。
   */
  @Builder
  CalendarIcon() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 两个挂耳
      Column()
        .width(this.px(4))
        .height(this.px(10))
        .backgroundColor(this.iconColor())
        .position({ x: this.px(10), y: 0 })
      Column()
        .width(this.px(4))
        .height(this.px(10))
        .backgroundColor(this.iconColor())
        .position({ x: this.px(34), y: 0 })
      // 外框 + 表头
      Column()
        .width(this.px(48))
        .height(this.px(43))
        .border({ width: this.px(3), color: this.iconColor() })
        .position({ x: 0, y: this.px(6) })
      Column()
        .width(this.px(42))
        .height(this.px(8))
        .backgroundColor(this.iconColor())
        .position({ x: this.px(3), y: this.px(12) })
      // 日期点阵 3x3
      ForEach([0, 1, 2], (r: number) => {
        ForEach([0, 1, 2], (c: number) => {
          Column()
            .width(this.px(5))
            .height(this.px(5))
            .backgroundColor(this.iconColor())
            .position({ x: this.px(9 + c * 11), y: this.px(26 + r * 8) })
        }, (c: number) => 'dot' + r + '_' + c)
      }, (r: number) => 'dotrow' + r)
    }
    .width(this.px(48))
    .height(this.px(49))
    .margin({ left: this.px(30) })
  }

  // ---------- 页面 ----------

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 模式下拉：日期之间的相隔时间 + 蓝色小箭头
      Row() {
        Text(this.modeName())
          .fontSize(this.fMode()).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.fMode()))
          .fontColor(this.accentColor())
        Path()
          .width(this.px(34))
          .height(this.px(17))
          .commands(this.chevCommands(34, 17))
          .fill(Color.Transparent)
          .stroke(this.accentColor())
          .strokeWidth(this.px(3.6))
          .strokeLineCap(LineCapStyle.Round)
          .margin({ left: this.px(30) })
      }
      .alignItems(VerticalAlign.Center)
      .position({ x: this.px(PAD_L), y: this.yMode() })
      .bindMenu(this.ModeMenu())

      // 自
      Text('自')
        .fontSize(this.fLabel()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fLabel()))
        .fontColor(this.mutedColor())
        .position({ x: this.px(PAD_L), y: this.yLabel1() })

      // 日期 1（整行可点）
      Row() {
        Text(DateCalc.format(this.dateOf(0)))
          .fontSize(this.fDate()).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.fDate()))
          .fontColor(this.textColor())
        this.CalendarIcon()
      }
      .width(this.bodyW - this.px(PAD_L))
      .alignItems(VerticalAlign.Center)
      .position({ x: this.px(PAD_L), y: this.yDate1() })
      .onClick(() => {
        this.openPick(0);
      })

      if (this.mode === 0) {
        // 至
        Text('至')
          .fontSize(this.fLabel()).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.fLabel()))
          .fontColor(this.mutedColor())
          .position({ x: this.px(PAD_L), y: this.yLabel2() })

        // 日期 2
        Row() {
          Text(DateCalc.format(this.dateOf(1)))
            .fontSize(this.fDate()).fontFamily(UI_FONT)
            .lineHeight(this.lh(this.fDate()))
            .fontColor(this.textColor())
          this.CalendarIcon()
        }
        .width(this.bodyW - this.px(PAD_L))
        .alignItems(VerticalAlign.Center)
        .position({ x: this.px(PAD_L), y: this.yDate2() })
        .onClick(() => {
          this.openPick(1);
        })
      } else {
        // 加上 / 减去
        Row() {
          Text('加上')
            .fontSize(this.fLabel()).fontFamily(UI_FONT)
            .lineHeight(this.lh(this.fLabel()))
            .fontColor(this.subtract ? this.mutedColor() : this.accentColor())
            .onClick(() => {
              this.subtract = false;
              this.refresh();
            })
          Text('减去')
            .fontSize(this.fLabel()).fontFamily(UI_FONT)
            .lineHeight(this.lh(this.fLabel()))
            .fontColor(this.subtract ? this.accentColor() : this.mutedColor())
            .margin({ left: this.px(60) })
            .onClick(() => {
              this.subtract = true;
              this.refresh();
            })
        }
        .alignItems(VerticalAlign.Center)
        .position({ x: this.px(PAD_L), y: this.yLabel2() })

        // 加减量（整行可点）
        Row() {
          Text(this.amountText())
            .fontSize(this.fDate()).fontFamily(UI_FONT)
            .lineHeight(this.lh(this.fDate()))
            .fontColor(this.textColor())
          Path()
            .width(this.px(24))
            .height(this.px(12))
            .commands(this.chevCommands(24, 12))
            .fill(Color.Transparent)
            .stroke(this.accentColor())
            .strokeWidth(this.px(3.2))
            .strokeLineCap(LineCapStyle.Round)
            .margin({ left: this.px(30) })
        }
        .width(this.bodyW - this.px(PAD_L))
        .alignItems(VerticalAlign.Center)
        .position({ x: this.px(PAD_L), y: this.yDate2() })
        .onClick(() => {
          this.openPick(2);
        })
      }

      // 差异 / 结果
      Text(this.mode === 0 ? '差异' : '结果')
        .fontSize(this.fLabel()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fLabel()))
        .fontColor(this.mutedColor())
        .position({ x: this.px(PAD_L), y: this.yLabel3() })

      // 结果大字
      Text(this.mainText)
        .fontSize(this.fResult()).fontFamily(UI_FONT)
        .lineHeight(this.lh(this.fResult()))
        .fontColor(this.textColor())
        .maxLines(1)
        .width(this.bodyW - this.px(PAD_L * 2))
        .position({ x: this.px(PAD_L), y: this.yResult() })

      // 补充信息
      if (this.subText !== '') {
        Text(this.subText)
          .fontSize(this.fSub()).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.fSub()))
          .fontColor(this.mutedColor())
          .width(this.bodyW - this.px(PAD_L * 2))
          .maxLines(2)
          .position({ x: this.px(PAD_L), y: this.ySub() })
      }
      if (this.detailText !== '') {
        Text(this.detailText)
          .fontSize(this.fSub()).fontFamily(UI_FONT)
          .lineHeight(this.lh(this.fSub()))
          .fontColor(this.mutedColor())
          .width(this.bodyW - this.px(PAD_L * 2))
          .maxLines(2)
          .position({
            x: this.px(PAD_L),
            y: this.subText !== '' ? this.px(864) : this.ySub()
          })
      }

      if (this.pickOpen) {
        this.PickerOverlay();
      }
    }
    .width(this.bodyW)
    .height(this.bodyH)
    .backgroundColor(this.pageColor())
  }
}
