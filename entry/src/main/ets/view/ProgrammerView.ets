import { BASE_BIN, BASE_DEC, BASE_HEX, BASE_OCT, ProgrammerEngine, U64, WORD_BYTE, WORD_DWORD, WORD_QWORD, WORD_WORD } from '../core/Programmer';
import { UI_FONT, UI_FONT_SEMILIGHT } from '../common/Fonts';

/**
 * WP10（Windows 10 Mobile）计算器「程序员」页 1:1 复刻。
 *
 * 全部几何按 1440px 宽的真机截图量得，统一用 u(v) = v * bodyW / 1440 换算成 vp。
 * 纵向也按 bodyW 缩放（k = bodyW / 1440），整页设计高度 2216 = 1.539 * 1440。
 *
 * 纵向分带（设计像素，y 从 body 顶部算起）：
 *   0     .. 440.5   显示区（吸收多余高度，数值在其中居中）
 *   440.5 .. 860.5   进制列表 4 行 x 105
 *   860.5 .. 867     间隙
 *   867   .. 870     分隔线 #191919 3px
 *   870   .. 1013    工具条（底部 6px 强调色下划线）
 *   1013  .. 1016    分隔线 #191919 3px
 *   1016  .. 1214    函数行 Lsh Rsh Or Xor Not And
 *   1214  .. 2216    键盘 5 行 x 200.4，行高自适应
 */

/** 参考设计宽度（真机截图 1440px） */
const REF_W: number = 1440;

interface PKey {
  label: string;
  weight: number;
  action: string;
  minBase: number;
}

function pk(label: string, weight: number, action: string, minBase: number): PKey {
  const k: PKey = { label: label, weight: weight, action: action, minBase: minBase };
  return k;
}

export class ProgMetrics {
  static bodyHeight(cw: number): number {
    const w: number = cw - 8;
    return Math.max(420, w * 1.45);
  }
}

@Component
export struct ProgrammerView {
  private engine: ProgrammerEngine = new ProgrammerEngine();
  @Prop isDark: boolean = true;
  @Prop bodyW: number = 360;
  @Prop bodyH: number = 600;
  @State displayText: string = '0';
  @State exprText: string = '';
  @State base: number = BASE_DEC;
  @State word: number = WORD_DWORD;
  @State showBits: boolean = false;
  @State bits: number[] = [];
  /** 参考图里位网格图标是点亮状态（强调色 + 下划线），首次点击后跟随面板开关 */
  @State bitsToggleLit: boolean = true;
  /** 按下高亮用（键 id） */
  @State pressedId: string = '';
  /** 强制刷新计数（ForEach key 里带上它，保证配色重算） */
  @State gen: number = 0;
  /** 记忆值（十进制字符串，空串表示无） */
  private memText: string = '';

  aboutToAppear(): void {
    this.refresh();
  }

  private refresh(): void {
    this.displayText = this.engine.display();
    this.exprText = this.engine.getPendingText();
    this.base = this.engine.getBase();
    this.word = this.engine.getWordBits();
    this.bits = this.engine.bits();
    this.gen = this.gen + 1;
  }

  // ---------- 主题（严格按参考图取色） ----------

  private pageColor(): string {
    return this.isDark ? '#000000' : '#FFFFFF';
  }

  private panelColor(): string {
    return this.isDark ? '#1F1F1F' : '#F3F3F3';
  }

  private textColor(): string {
    return this.isDark ? '#FFFFFF' : '#1A1A1A';
  }

  private mutedColor(): string {
    return this.isDark ? '#999999' : '#666666';
  }

  private disabledColor(): string {
    return this.isDark ? '#4C4C4C' : '#B4B4B4';
  }

  private accentColor(): string {
    return this.isDark ? '#0D286A' : '#0078D7';
  }

  private dividerColor(): string {
    return this.isDark ? '#191919' : '#E4E4E4';
  }

  private pressColor(): string {
    return this.isDark ? '#2B2B2B' : '#E9E9E9';
  }

  private arrowColor(): string {
    return this.isDark ? '#666666' : '#8C8C8C';
  }

  // ---------- 单位换算 ----------

  /** 1440 设计像素 -> vp */
  private u(v: number): number {
    return v * this.bodyW / REF_W;
  }

  // ---------- 纵向几何常量（1440 设计像素） ----------

  private displayRefH(): number {
    return 440.5;
  }

  private baseListH(): number {
    return 420;
  }

  private baseRowH(): number {
    return 105;
  }

  private gapH(): number {
    return 6.5;
  }

  private lineH(): number {
    return 3;
  }

  private toolbarH(): number {
    return 143;
  }

  private funcH(): number {
    return 198;
  }

  private keyTopRef(): number {
    return 1214;
  }

  private keyRowRef(): number {
    return 200.4;
  }

  /** 键盘行高：上限 1.18 倍参考行高，底线为把 body 剩余高度均分给 5 行 */
  private keyRowH(): number {
    const cap: number = this.u(this.keyRowRef() * 1.18);
    const avail: number = (this.bodyH - this.u(this.keyTopRef())) / 5;
    let r: number = avail < cap ? avail : cap;
    const floor: number = this.u(56);
    if (r < floor) {
      r = floor;
    }
    return r;
  }

  /** 显示区以下（不含键盘）的固定高度 */
  private belowDisplayH(): number {
    return this.u(this.baseListH() + this.gapH() + this.lineH() * 2 + this.toolbarH() + this.funcH());
  }

  /** 显示区高度 = body 剩余高度（数值在其中居中，多余高度全部给显示区） */
  private displayH(): number {
    let h: number = this.bodyH - this.belowDisplayH() - this.keyRowH() * 5;
    const minH: number = this.u(120);
    if (h < minH) {
      h = minH;
    }
    return h;
  }

  private displayExtra(): number {
    const e: number = this.displayH() - this.u(this.displayRefH());
    return e > 0 ? e : 0;
  }

  // ---------- 字号 ----------

  /** 字符宽度系数（em），用于按字符串长度收缩字号 */
  private charFactor(ch: string): number {
    if (ch === ' ') {
      return 0.30;
    }
    if (ch === ',') {
      return 0.28;
    }
    if (ch === '.') {
      return 0.28;
    }
    if (ch === '-') {
      return 0.34;
    }
    return 0.58;
  }

  private fitFont(text: string, baseFont: number, availW: number, minFont: number): number {
    let sum: number = 0;
    for (let i = 0; i < text.length; i++) {
      sum = sum + this.charFactor(text.charAt(i));
    }
    if (sum <= 0) {
      return baseFont;
    }
    let f: number = availW / sum;
    if (f > baseFont) {
      f = baseFont;
    }
    if (f < minFont) {
      f = minFont;
    }
    return f;
  }

  /** 大数值字号：参考图 0 的墨迹 104x157，按字高 0.725em 反算 216.6，取 219（0.152W）；过长按字符数收缩 */
  private displayFont(): number {
    return this.fitFont(this.displayText, this.u(219), this.bodyW - this.u(90), this.u(28));
  }

  private displayLineH(): number {
    return this.displayFont() * 1.332;
  }

  private displayPadTop(): number {
    return this.u(54) + this.displayExtra() / 2;
  }

  private baseValueFont(text: string): number {
    return this.fitFont(text, this.u(38), this.bodyW - this.u(190), this.u(20));
  }

  private keyFontOf(k: PKey): number {
    if (k.label.length !== 1) {
      return this.u(38);
    }
    const c: string = k.label;
    if (c === '\u00F7' || c === '\u00D7' || c === '\u2212' || c === '+' || c === '=') {
      // 参考图里 + − × ÷ = 的墨迹宽 35（0.465em 的 75%），比数字字号大约 1.24 倍
      return this.u(68);
    }
    return this.u(55);
  }

  private keyColorOf(k: PKey): string {
    if (k.minBase > 2) {
      return this.hexEnabled(k.minBase) ? this.textColor() : this.disabledColor();
    }
    return this.textColor();
  }

  // ---------- 键盘布局（5 行 x 6 列） ----------

  private rows(): PKey[][] {
    return [
      [pk('\u2191', 1, 'up', 2), pk('Mod', 1, 'mod', 2), pk('CE', 1, 'ce', 2), pk('C', 1, 'clear', 2),
        pk('\u232B', 1, 'bs', 2), pk('\u00F7', 1, 'op:/', 2)],
      [pk('A', 1, 'd:10', 16), pk('B', 1, 'd:11', 16), pk('7', 1, 'd:7', 2), pk('8', 1, 'd:8', 2),
        pk('9', 1, 'd:9', 2), pk('\u00D7', 1, 'op:*', 2)],
      [pk('C', 1, 'd:12', 16), pk('D', 1, 'd:13', 16), pk('4', 1, 'd:4', 2), pk('5', 1, 'd:5', 2),
        pk('6', 1, 'd:6', 2), pk('\u2212', 1, 'op:-', 2)],
      [pk('E', 1, 'd:14', 16), pk('F', 1, 'd:15', 16), pk('1', 1, 'd:1', 2), pk('2', 1, 'd:2', 2),
        pk('3', 1, 'd:3', 2), pk('+', 1, 'op:+', 2)],
      [pk('(', 1, 'lp', 2), pk(')', 1, 'rp', 2), pk('\u00B1', 1, 'neg', 2), pk('0', 1, 'd:0', 2),
        pk('.', 1, 'dp', 2), pk('=', 1, 'eq', 2)]
    ];
  }

  private onAction(action: string): void {
    const idx: number = action.indexOf(':');
    const head: string = idx >= 0 ? action.substring(0, idx) : action;
    const arg: string = idx >= 0 ? action.substring(idx + 1) : '';
    const e: ProgrammerEngine = this.engine;
    if (head === 'd') {
      e.inputDigit(Number(arg));
    } else if (head === 'op') {
      e.setOperator(arg);
    } else if (head === 'eq') {
      e.equals();
    } else if (head === 'not') {
      e.bitNot();
    } else if (head === 'neg') {
      e.negate();
    } else if (head === 'bs') {
      e.backspace();
    } else if (head === 'ce') {
      e.clearEntry();
    } else if (head === 'clear') {
      e.clearAll();
    } else if (head === 'base') {
      e.setBase(Number(arg));
    } else if (head === 'word') {
      e.setWordBits(Number(arg));
    }
    this.refresh();
  }

  private hexEnabled(minBase: number): boolean {
    return this.base >= minBase;
  }

  private gridActive(): boolean {
    return this.showBits || this.bitsToggleLit;
  }

  // ---------- 位网格数据 ----------

  private bitCols(): number {
    return this.word <= 8 ? 8 : 16;
  }

  private bitRows(): number[] {
    const per: number = this.bitCols();
    const n: number = Math.ceil(this.word / per);
    const out: number[] = [];
    for (let i = 0; i < n; i++) {
      out.push(i);
    }
    return out;
  }

  private bitColsIdx(): number[] {
    const n: number = this.bitCols();
    const out: number[] = [];
    for (let i = 0; i < n; i++) {
      out.push(i);
    }
    return out;
  }

  private bitIndex(row: number, col: number): number {
    return this.word - 1 - (row * this.bitCols() + col);
  }

  // ---------- 记忆 ----------

  private storeMemory(): void {
    this.memText = this.engine.getValue().toBaseString(BASE_DEC);
  }

  private recallMemory(): void {
    if (this.memText.length > 0) {
      this.engine.setValueFromBase(this.memText, BASE_DEC);
      this.refresh();
    }
  }

  private clearMemory(): void {
    this.memText = '';
  }

  // ---------- 组件 ----------

  @Builder
  Dot(c: string) {
    Column()
      .width(this.u(6))
      .height(this.u(6))
      .backgroundColor(c)
  }

  @Builder
  Ring(c: string) {
    Column()
      .width(this.u(12))
      .height(this.u(12))
      .borderRadius(this.u(6))
      .border({ width: this.u(3), color: c })
  }

  @Builder
  SolidSquare(c: string) {
    Column()
      .width(this.u(12))
      .height(this.u(12))
      .borderRadius(this.u(2))
      .backgroundColor(c)
  }

  /** 列0 图标：3x3 方点 + 正下方 1 点（参考图 30x42） */
  @Builder
  GridIcon(c: string) {
    Column({ space: this.u(6) }) {
      Row({ space: this.u(6) }) {
        this.Dot(c)
        this.Dot(c)
        this.Dot(c)
      }
      Row({ space: this.u(6) }) {
        this.Dot(c)
        this.Dot(c)
        this.Dot(c)
      }
      Row({ space: this.u(6) }) {
        this.Dot(c)
        this.Dot(c)
        this.Dot(c)
      }
      Row({ space: this.u(6) }) {
        this.Dot(c)
      }
    }
    .width(this.u(30))
    .alignItems(HorizontalAlign.Center)
  }

  /** 列1 图标：4 个圆环 + 1 个实心方块（参考图 29x42） */
  @Builder
  FlipIcon(c: string) {
    Column({ space: this.u(3) }) {
      Row({ space: this.u(5) }) {
        this.Ring(c)
        this.Ring(c)
      }
      Row({ space: this.u(5) }) {
        this.Ring(c)
        this.SolidSquare(c)
      }
      Row({ space: this.u(5) }) {
        this.Ring(c)
      }
    }
    .width(this.u(29))
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  ToolUnderline() {
    Column()
      .width('100%')
      .height(this.u(6))
      .backgroundColor(this.accentColor())
  }

  @Builder
  BaseRow(label: string, b: number, value: string, active: boolean) {
    Row() {
      Text(label)
        .fontSize(this.u(38))
        .fontFamily(UI_FONT)
        .fontColor(active ? this.accentColor() : this.textColor())
        .width(this.u(106))
        .textAlign(TextAlign.Start)
        .maxLines(1)
      Text(value)
        .fontSize(this.baseValueFont(value))
        .fontFamily(UI_FONT)
        .fontColor(active ? this.accentColor() : this.textColor())
        .layoutWeight(1)
        .textAlign(TextAlign.Start)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .height(this.u(this.baseRowH()))
    .padding({ left: this.u(39), right: this.u(45) })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.onAction('base:' + String(b));
    })
  }

  @Builder
  KeyCell(k: PKey, rid: number, cid: number, fs: number, color: string) {
    Column() {
      Text(k.label)
        .fontSize(fs)
        .fontFamily(UI_FONT)
        .fontColor(color)
        .maxLines(1)
        .scale({ x: k.label === '\u2191' ? 1.5 : 1, y: 1 })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.pressedId === ('k' + String(rid) + '_' + String(cid)) ? this.pressColor() : this.panelColor())
    .onTouch((e: TouchEvent) => {
      if (e.type === TouchType.Down) {
        this.pressedId = 'k' + String(rid) + '_' + String(cid);
      } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
        this.pressedId = '';
      }
    })
    .onClick(() => {
      if (this.hexEnabled(k.minBase)) {
        this.onAction(k.action);
      }
    })
  }

  @Builder
  FuncCell(label: string, action: string, arrow: boolean) {
    Column() {
      Text(label)
        .fontSize(this.u(38))
        .fontFamily(UI_FONT)
        .fontColor(this.textColor())
        .maxLines(1)
      if (arrow) {
        Text('\u2191')
          .fontSize(this.u(28))
          .fontFamily(UI_FONT)
          .fontColor(this.arrowColor())
          .maxLines(1)
          .scale({ x: 1.3, y: 1 })
          .margin({ top: this.u(37) })
      }
    }
    .layoutWeight(1)
    .height('100%')
    .padding({ top: this.u(68) })
    .justifyContent(FlexAlign.Start)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.pressedId === action ? this.pressColor() : this.pageColor())
    .onTouch((e: TouchEvent) => {
      if (e.type === TouchType.Down) {
        this.pressedId = action;
      } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
        this.pressedId = '';
      }
    })
    .onClick(() => {
      this.onAction(action);
    })
  }

  @Builder
  Toolbar() {
    Row() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.GridIcon(this.gridActive() ? this.accentColor() : this.mutedColor())
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        if (this.gridActive()) {
          this.ToolUnderline()
        }
      }
      .layoutWeight(1)
      .height('100%')
      .onClick(() => {
        this.showBits = !this.showBits;
        this.bitsToggleLit = this.showBits;
        this.bits = this.engine.bits();
      })

      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.FlipIcon(this.mutedColor())
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1)
      .height('100%')
      .onClick(() => {
        this.onAction('not');
      })

      Column() {
        Text(this.engine.wordLabel())
          .fontSize(this.u(38))
          .fontFamily(UI_FONT)
          .fontColor(this.accentColor())
          .maxLines(1)
      }
      .layoutWeight(2)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .bindMenu(this.WordMenu)

      Column() {
        Text('MS')
          .fontSize(this.u(38))
          .fontFamily(UI_FONT)
          .fontColor(this.mutedColor())
          .maxLines(1)
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.pressedId === 'ms' ? this.pressColor() : this.pageColor())
      .onTouch((e: TouchEvent) => {
        if (e.type === TouchType.Down) {
          this.pressedId = 'ms';
        } else if (e.type === TouchType.Up || e.type === TouchType.Cancel) {
          this.pressedId = '';
        }
      })
      .onClick(() => {
        this.storeMemory();
      })

      Column() {
        Row() {
          Text('M')
            .fontSize(this.u(38))
            .fontFamily(UI_FONT)
            .fontColor(this.mutedColor())
            .maxLines(1)
          Text('\u25BC')
            .fontSize(this.u(20))
            .fontFamily(UI_FONT)
            .fontColor(this.mutedColor())
            .maxLines(1)
            .scale({ x: 0.9, y: 0.5 })
            .margin({ left: this.u(5), top: this.u(4) })
        }
        .alignItems(VerticalAlign.Top)
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .bindMenu(this.MemoryMenu)
    }
    .width('100%')
    .height(this.u(this.toolbarH()))
  }

  @Builder
  WordMenu() {
    Menu() {
      MenuItem({ content: 'QWORD (64 位)' })
        .onClick(() => {
          this.onAction('word:' + String(WORD_QWORD));
        })
      MenuItem({ content: 'DWORD (32 位)' })
        .onClick(() => {
          this.onAction('word:' + String(WORD_DWORD));
        })
      MenuItem({ content: 'WORD (16 位)' })
        .onClick(() => {
          this.onAction('word:' + String(WORD_WORD));
        })
      MenuItem({ content: 'BYTE (8 位)' })
        .onClick(() => {
          this.onAction('word:' + String(WORD_BYTE));
        })
    }
  }

  @Builder
  MemoryMenu() {
    Menu() {
      MenuItem({ content: 'MR 读取记忆' })
        .onClick(() => {
          this.recallMemory();
        })
      MenuItem({ content: 'MC 清除记忆' })
        .onClick(() => {
          this.clearMemory();
        })
    }
  }

  /** 位网格：替换进制列表区域，最高位在左，每 4 位一组 */
  @Builder
  BitPanel() {
    Column() {
      ForEach(this.bitRows(), (r: number) => {
        Row() {
          ForEach(this.bitColsIdx(), (c: number) => {
            Text(String(this.bits[this.bitIndex(r, c)]))
              .fontSize(this.u(34))
              .fontFamily(UI_FONT)
              .fontColor(this.bits[this.bitIndex(r, c)] === 1 ? this.accentColor() : this.mutedColor())
              .textAlign(TextAlign.Center)
              .width(this.u(56))
              .height(this.u(56))
              .margin({ left: (c > 0 && c % 4 === 0) ? this.u(16) : 0 })
              .onClick(() => {
                this.engine.toggleBit(this.bitIndex(r, c));
                this.refresh();
              })
          }, (c: number) => 'bc' + String(r) + '_' + String(c) + '_' + String(this.gen))
        }
        .margin({ bottom: this.u(8) })
      }, (r: number) => 'br' + String(r) + '_' + String(this.word) + '_' + String(this.gen))
    }
    .width('100%')
    .height(this.u(this.baseListH()))
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  Keypad() {
    Column() {
      ForEach(this.rows(), (row: PKey[], rowIndex: number) => {
        Row() {
          ForEach(row, (k: PKey, colIndex: number) => {
            this.KeyCell(k, rowIndex, colIndex, this.keyFontOf(k), this.keyColorOf(k))
          }, (k: PKey, colIndex: number) => 'kc' + String(rowIndex) + '_' + String(colIndex) + '_' + String(this.gen))
        }
        .width('100%')
        .height(this.keyRowH())
      }, (row: PKey[], rowIndex: number) => 'kr' + String(rowIndex) + '_' + String(this.gen))
    }
    .width('100%')
    .height(this.keyRowH() * 5)
    .backgroundColor(this.panelColor())
  }

  build() {
    Column() {
      // ---------- 1. 显示区 ----------
      Column() {
        Text(this.exprText)
          .fontSize(this.u(40))
          .fontFamily(UI_FONT)
          .fontColor(this.mutedColor())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.End)
          .height(this.u(56))
        Text(this.displayText)
          .fontSize(this.displayFont())
          .fontFamily(UI_FONT)
          .fontColor(this.engine.hasError() ? (this.isDark ? '#FF99A4' : '#C42B1C') : this.textColor())
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.End)
          .height(this.displayLineH())
      }
      .width('100%')
      .height(this.displayH())
      .padding({ left: this.u(45), right: this.u(45), top: this.displayPadTop() })
      .alignItems(HorizontalAlign.End)
      .justifyContent(FlexAlign.Start)

      // ---------- 2. 进制列表 / 位网格 ----------
      if (this.showBits) {
        this.BitPanel()
      } else {
        Column() {
          this.BaseRow('HEX', BASE_HEX, this.engine.formatIn(BASE_HEX, true), this.base === BASE_HEX)
          this.BaseRow('DEC', BASE_DEC, this.engine.formatIn(BASE_DEC, true), this.base === BASE_DEC)
          this.BaseRow('OCT', BASE_OCT, this.engine.formatIn(BASE_OCT, true), this.base === BASE_OCT)
          this.BaseRow('BIN', BASE_BIN, this.engine.formatIn(BASE_BIN, true), this.base === BASE_BIN)
        }
        .width('100%')
        .height(this.u(this.baseListH()))
      }

      // ---------- 3. 间隙 + 分隔线 ----------
      Column()
        .width('100%')
        .height(this.u(this.gapH()))
      Column()
        .width('100%')
        .height(this.u(this.lineH()))
        .backgroundColor(this.dividerColor())

      // ---------- 4. 工具条 ----------
      this.Toolbar()

      Column()
        .width('100%')
        .height(this.u(this.lineH()))
        .backgroundColor(this.dividerColor())

      // ---------- 5. 函数行 ----------
      Row() {
        this.FuncCell('Lsh', 'op:lsh', true)
        this.FuncCell('Rsh', 'op:rsh', true)
        this.FuncCell('Or', 'op:or', false)
        this.FuncCell('Xor', 'op:xor', false)
        this.FuncCell('Not', 'not', false)
        this.FuncCell('And', 'op:and', false)
      }
      .width('100%')
      .height(this.u(this.funcH()))

      // ---------- 6. 键盘 ----------
      this.Keypad()
    }
    .width(this.bodyW)
    .height(this.bodyH)
    .backgroundColor(this.pageColor())
    .alignItems(HorizontalAlign.Start)
    .focusable(true)
    .defaultFocus(true)
    .focusOnTouch(true)
    .onKeyEvent((event: KeyEvent) => {
      if (event.type !== KeyType.Down) {
        return;
      }
      const code: number = event.keyCode;
      const text: string = event.keyText;
      if (code >= 2000 && code <= 2009) {
        const d: number = code - 2000;
        if (d < this.base) {
          this.onAction('d:' + String(d));
        }
        event.stopPropagation();
        return;
      }
      if (code === 2054 || code === 2119) {
        this.onAction('eq');
        event.stopPropagation();
        return;
      }
      if (code === 2055) {
        this.onAction('bs');
        event.stopPropagation();
        return;
      }
      if (text === '+') {
        this.onAction('op:+');
      } else if (text === '-') {
        this.onAction('op:-');
      } else if (text === '*') {
        this.onAction('op:*');
      } else if (text === '/') {
        this.onAction('op:/');
      } else if (this.base === BASE_HEX) {
        const v: number = U64.digitValue(text);
        if (v >= 0 && v < 16) {
          this.onAction('d:' + String(v));
        }
      }
    })
  }
}
