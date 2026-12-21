import { AngleUnit, CalcEngine, CalcMode, HistoryItem } from '../core/CalcEngine';
import { ProgrammerView } from '../view/ProgrammerView';
import { UnitsView } from '../view/UnitsView';
import { DateView } from '../view/DateView';
import { GraphView } from '../view/GraphView';
import { UI_FONT, UI_FONT_SEMIBOLD, registerCalcFonts } from '../common/Fonts';
import { display } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { Store } from '../core/Store';
import { WpStatusBar } from '../wp/components/WpStatusBar';

const SB_H: number = 27;

const MODE_STANDARD: number = 0;
const MODE_SCIENTIFIC: number = 1;
const MODE_PROGRAMMER: number = 2;
const MODE_DATE: number = 3;
const MODE_UNITS: number = 4;
const MODE_GRAPH: number = 5;

const KIND_NUM: number = 0;
const KIND_FUNC: number = 1;
const KIND_OP: number = 2;
const KIND_EQ: number = 3;

const MI_MODE: number = 0;
const MI_UNITS: number = 1;
const MI_GROUP: number = 2;
const MI_ABOUT: number = 3;

// DEV: force dark theme while matching the WP10 reference (set false for release)
const FORCE_DARK: boolean = true;

const UNIT_TITLES: string[] = ['长度', '面积', '体积', '质量', '温度', '时间', '速度', '数据', '能量', '功率', '压力', '角度'];

interface KeyDef {
  label: string;
  sup: string;
  kind: number;
  action: string;
  arrow: number;
}

interface MenuEntry {
  label: string;
  kind: number;
  mode: number;
  cat: number;
}

function key(label: string, kind: number, action: string): KeyDef {
  const k: KeyDef = { label: label, sup: '', kind: kind, action: action, arrow: 0 };
  return k;
}

function keySup(label: string, sup: string, kind: number, action: string): KeyDef {
  const k: KeyDef = { label: label, sup: sup, kind: kind, action: action, arrow: 0 };
  return k;
}

function keyA(label: string, kind: number, action: string): KeyDef {
  const k: KeyDef = { label: label, sup: '', kind: kind, action: action, arrow: 1 };
  return k;
}

function keySupA(label: string, sup: string, kind: number, action: string): KeyDef {
  const k: KeyDef = { label: label, sup: sup, kind: kind, action: action, arrow: 1 };
  return k;
}

function mkMenu(label: string, kind: number, mode: number, cat: number): MenuEntry {
  const m: MenuEntry = { label: label, kind: kind, mode: mode, cat: cat };
  return m;
}

@Entry
@Component
struct Index {
  private engine: CalcEngine = new CalcEngine();
  @StorageProp('isDark') isDark: boolean = true;
  @State displayText: string = '0';
  @State expressionText: string = '';
  @State mode: number = CalcMode.Standard;
  @State appMode: number = MODE_STANDARD;
  @State angle: number = AngleUnit.DEG;
  @State second: boolean = false;
  @State hyp: boolean = false;
  @State showHistory: boolean = false;
  @State history: HistoryItem[] = [];
  @State hasMemory: boolean = false;
  @State memoryCount: number = 0;
  @State memText: string = '0';
  @State availW: number = 0;
  @State availH: number = 0;
  @State menuOpen: boolean = false;
  @State unitsCat: number = 2;
  @StorageProp('topInsetPx') topInsetPx: number = 0;
  @StorageProp('botInsetPx') botInsetPx: number = 0;
  private lastCalcStamp: number = -1;

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    try {
      const d: display.Display = display.getDefaultDisplaySync();
      this.availW = px2vp(d.width);
      this.availH = px2vp(d.height);
    } catch (e) {
      this.availW = 400;
      this.availH = 800;
    }
    this.engine.setGrouping(true);
    this.refresh();
  }

  private topInset(): number {
    return this.topInsetPx > 0 ? px2vp(this.topInsetPx) : 0;
  }

  private botInset(): number {
    return this.botInsetPx > 0 ? px2vp(this.botInsetPx) : 0;
  }

  // ---------- state ----------

  private refresh(): void {
    this.displayText = this.engine.getDisplayText();
    this.expressionText = this.engine.getExpressionText();
    this.mode = this.engine.getMode();
    if (this.appMode <= MODE_SCIENTIFIC) {
      this.appMode = this.mode === CalcMode.Scientific ? MODE_SCIENTIFIC : MODE_STANDARD;
    }
    this.angle = this.engine.getAngle();
    this.memText = this.engine.getMemoryText();
    this.history = this.engine.getHistory().slice(0);
    if (this.history.length > 0) {
      const top: HistoryItem = this.history[0];
      if (top.stamp !== this.lastCalcStamp) {
        this.lastCalcStamp = top.stamp;
        AppStorage.setOrCreate<string>('calcLastVal', top.result);
        AppStorage.setOrCreate<string>('calcLastExpr', top.expression);
        Store.setStr('calc.last.val', top.result);
        Store.setStr('calc.last.expr', top.expression);
      }
    }
    this.memoryCount = this.engine.getMemoryList().length;
    this.hasMemory = this.memoryCount > 0;
  }

  private selectMode(m: number): void {
    this.appMode = m;
    this.second = false;
    this.hyp = false;
    this.showHistory = false;
    this.menuOpen = false;
    if (m === MODE_SCIENTIFIC) {
      this.engine.setMode(CalcMode.Scientific);
    } else if (m === MODE_STANDARD) {
      this.engine.setMode(CalcMode.Standard);
    }
    this.refresh();
  }

  private selectUnits(cat: number): void {
    this.unitsCat = cat;
    this.appMode = MODE_UNITS;
    this.menuOpen = false;
    this.showHistory = false;
    this.second = false;
    this.hyp = false;
    this.refresh();
  }

  private modeLabel(): string {
    if (this.appMode === MODE_SCIENTIFIC) {
      return '科学';
    }
    if (this.appMode === MODE_PROGRAMMER) {
      return '程序员';
    }
    if (this.appMode === MODE_DATE) {
      return '日期计算';
    }
    if (this.appMode === MODE_UNITS) {
      const n: number = UNIT_TITLES.length;
      if (this.unitsCat >= 0 && this.unitsCat < n) {
        return UNIT_TITLES[this.unitsCat];
      }
      return '单位换算';
    }
    if (this.appMode === MODE_GRAPH) {
      return '绘图';
    }
    return '标准';
  }

  private dark(): boolean {
    return FORCE_DARK ? true : this.isDark;
  }

  private isSci(): boolean {
    return this.appMode === MODE_SCIENTIFIC;
  }

  private isCalc(): boolean {
    return this.appMode === MODE_STANDARD || this.appMode === MODE_SCIENTIFIC;
  }

  private cycleAngle(): void {
    if (this.angle === AngleUnit.DEG) {
      this.engine.setAngle(AngleUnit.RAD);
    } else if (this.angle === AngleUnit.RAD) {
      this.engine.setAngle(AngleUnit.GRAD);
    } else {
      this.engine.setAngle(AngleUnit.DEG);
    }
    this.refresh();
  }

  private angleLabel(): string {
    if (this.angle === AngleUnit.RAD) {
      return 'RAD';
    }
    if (this.angle === AngleUnit.GRAD) {
      return 'GRAD';
    }
    return 'DEG';
  }

  private trigName(base: string): string {
    if (this.hyp && this.second) {
      return 'a' + base + 'h';
    }
    if (this.hyp) {
      return base + 'h';
    }
    if (this.second) {
      return 'a' + base;
    }
    return base;
  }

  private trigLabel(base: string): string {
    if (this.hyp && this.second) {
      return base + 'h\u207B\u00B9';
    }
    if (this.hyp) {
      return base + 'h';
    }
    if (this.second) {
      return base + '\u207B\u00B9';
    }
    return base;
  }

  // ---------- actions ----------

  private onAction(action: string): void {
    const idx = action.indexOf(':');
    const head = idx >= 0 ? action.substring(0, idx) : action;
    const arg = idx >= 0 ? action.substring(idx + 1) : '';
    try {
      if (head === 'mem' && arg === 'list') {
        this.showHistory = true;
        this.refresh();
        return;
      }
      if (head === 'digit') {
        this.engine.inputDigit(Number(arg));
      } else if (head === 'dot') {
        this.engine.inputDot();
      } else if (head === 'op') {
        this.engine.setOperator(arg);
      } else if (head === 'eq') {
        this.engine.equals();
      } else if (head === 'clear') {
        this.engine.clearAll();
      } else if (head === 'ce') {
        this.engine.clearEntry();
      } else if (head === 'bs') {
        this.engine.backspace();
      } else if (head === 'neg') {
        this.engine.toggleSign();
      } else if (head === 'pct') {
        this.engine.percent();
      } else if (head === 'unary') {
        this.engine.unary(arg);
      } else if (head === 'trig') {
        this.engine.unary(this.trigName(arg));
      } else if (head === 'second') {
        this.second = !this.second;
      } else if (head === 'hyp') {
        this.hyp = !this.hyp;
      } else if (head === 'angle') {
        this.cycleAngle();
      } else if (head === 'paren') {
        if (arg === '(') {
          this.engine.openParen();
        } else {
          this.engine.closeParen();
        }
      } else if (head === 'mem') {
        if (arg === 'clear') {
          this.engine.clearMemoryList();
        } else if (arg === 'recall') {
          this.engine.memoryRecall();
        } else if (arg === 'add') {
          this.engine.memoryAdd();
        } else if (arg === 'sub') {
          this.engine.memorySub();
        } else if (arg === 'store') {
          this.engine.memoryStore();
        }
      } else if (head === 'const') {
        this.engine.insertConstant(arg);
      } else if (head === 'rand') {
        this.engine.random();
      }
    } catch (err) {
      // engine keeps its own error state
    }
    this.refresh();
  }


  // ---------- geometry (WP10: 1440 x 2560 reference) ----------

  private winW(): number {
    return this.availW > 0 ? this.availW : 400;
  }

  private winH(): number {
    return this.availH > 0 ? this.availH : 800;
  }

  private headerH(): number {
    return this.winW() * 0.0722;
  }

  private lineH(): number {
    return Math.max(1, this.winW() * 0.0021);
  }

  // the WP10 body (display + memory + keypad) is 1.539x the width tall;
  // a taller phone stretches the whole body vertically, fonts stay the same
  private vScale(): number {
    const lines: number = (this.isSci() ? 0.0042 : 0.0021) * this.winW();
    const ref: number = 1.539 * this.winW();
    const f: number = (this.bodyH() - lines) / ref;
    if (f < 1) {
      return 1;
    }
    return f > 1.55 ? 1.55 : f;
  }

  private memH(): number {
    return this.winW() * 0.1146 * this.vScale();
  }

  private degH(): number {
    return this.winW() * 0.1132 * this.vScale();
  }

  private dispMin(): number {
    return this.winW() * 0.3389 * this.vScale();
  }

  private bodyH(): number {
    const h: number = this.winH() - SB_H - this.botInset() - this.headerH();
    return h > 0 ? h : 0;
  }

  private keyRows(): number {
    return this.isSci() ? 7 : 6;
  }

  private fixedH(): number {
    if (this.isSci()) {
      return this.degH() + this.memH() + this.lineH() * 2;
    }
    return this.memH() + this.lineH();
  }

  private keyRowH(): number {
    const ref: number = (this.isSci() ? 0.1383 : 0.1808) * this.winW() * this.vScale();
    const avail: number = this.bodyH() - this.fixedH() - this.dispMin();
    const fit: number = avail / this.keyRows();
    const h: number = fit < ref ? fit : ref;
    return h > 30 ? h : 30;
  }

  private dispH(): number {
    const h: number = this.bodyH() - this.fixedH() - this.keyRows() * this.keyRowH();
    return h > 40 ? h : 40;
  }

  // ---------- typography ----------

  private keyFs(): number {
    return this.winW() * (this.isSci() ? 0.0496 : 0.0585);
  }

  private keyFsSmall(): number {
    return this.winW() * (this.isSci() ? 0.0380 : 0.0437);
  }

  private dispFs(): number {
    const base: number = this.winW() * 0.1515;
    const n: number = this.displayText.length;
    if (n <= 7) {
      return base;
    }
    const f: number = base * 7.0 / n;
    const floor: number = this.winW() * 0.045;
    return f > floor ? f : floor;
  }

  private exprFs(): number {
    return this.winW() * 0.028;
  }

  private memFs(): number {
    return this.winW() * 0.0248;
  }

  private titleFs(): number {
    return this.winW() * 0.036;
  }

  private menuFs(): number {
    return this.winW() * 0.0345;
  }

  private isBigKey(k: KeyDef): boolean {
    if (k.kind === KIND_NUM || k.kind === KIND_OP || k.kind === KIND_EQ) {
      return true;
    }
    const l: string = k.label;
    return l === '\u00B1' || l === '%' || l === '\u221A' || l === '\u221B';
  }

  private keyFontFor(k: KeyDef): number {
    return this.isBigKey(k) ? this.keyFs() : this.keyFsSmall();
  }

  // ---------- colors ----------

  private pageColor(): string {
    return this.dark() ? '#000000' : '#FFFFFF';
  }

  private panelColor(): string {
    return this.dark() ? '#1F1F1F' : '#F3F3F3';
  }

  private lineColor(): string {
    return this.dark() ? '#191919' : '#E2E2E2';
  }

  private textColor(): string {
    return this.dark() ? '#FFFFFF' : '#1A1A1A';
  }

  private mutedColor(): string {
    return this.dark() ? '#999999' : '#666666';
  }

  private accentColor(): string {
    return '#0D286A';
  }

  private accentTextColor(): string {
    return this.dark() ? '#3F6FBF' : '#0D286A';
  }

  private paneColor(): string {
    return this.dark() ? '#2B2B2B' : '#F0F0F0';
  }

  private paneSelColor(): string {
    return this.dark() ? '#182950' : '#CCDDF5';
  }

  // ---------- key rows ----------

  private standardRows(): KeyDef[][] {
    return [
      [key('%', KIND_FUNC, 'pct'), key('\u221A', KIND_FUNC, 'unary:sqrt'),
        keySup('x', '2', KIND_FUNC, 'unary:sqr'), key('1\u2044x', KIND_FUNC, 'unary:inv')],
      [key('CE', KIND_FUNC, 'ce'), key('C', KIND_FUNC, 'clear'),
        key('\u232B', KIND_FUNC, 'bs'), key('\u00F7', KIND_OP, 'op:/')],
      [key('7', KIND_NUM, 'digit:7'), key('8', KIND_NUM, 'digit:8'), key('9', KIND_NUM, 'digit:9'),
        key('\u00D7', KIND_OP, 'op:*')],
      [key('4', KIND_NUM, 'digit:4'), key('5', KIND_NUM, 'digit:5'), key('6', KIND_NUM, 'digit:6'),
        key('\u2212', KIND_OP, 'op:-')],
      [key('1', KIND_NUM, 'digit:1'), key('2', KIND_NUM, 'digit:2'), key('3', KIND_NUM, 'digit:3'),
        key('+', KIND_OP, 'op:+')],
      [key('\u00B1', KIND_FUNC, 'neg'), key('0', KIND_NUM, 'digit:0'), key('.', KIND_NUM, 'dot'),
        key('=', KIND_EQ, 'eq')]
    ];
  }

  private scientificRows(): KeyDef[][] {
    const sq: string = this.second ? 'x\u00B3' : 'x';
    const sqSup: string = this.second ? '' : '2';
    const rootLabel: string = this.second ? '\u221B' : '\u221A';
    const logLabel: string = this.second ? '10\u02E3' : 'log';
    const rows: KeyDef[][] = [
      [keySupA(sq, sqSup, KIND_FUNC, this.second ? 'unary:cube' : 'unary:sqr'),
        keySupA('x', 'y', KIND_OP, 'op:^'),
        keyA(this.trigLabel('sin'), KIND_FUNC, this.second ? 'trig:asin' : 'trig:sin'),
        keyA(this.trigLabel('cos'), KIND_FUNC, this.second ? 'trig:acos' : 'trig:cos'),
        keyA(this.trigLabel('tan'), KIND_FUNC, this.second ? 'trig:atan' : 'trig:tan')],
      [keyA(rootLabel, KIND_FUNC, this.second ? 'unary:cbrt' : 'unary:sqrt'),
        keySupA('10', 'x', KIND_FUNC, 'unary:pow10'),
        keyA(logLabel, KIND_FUNC, this.second ? 'unary:pow10' : 'unary:log'),
        keyA('Exp', KIND_FUNC, 'unary:exp'),
        keyA('Mod', KIND_FUNC, 'op:mod')],
      [key('\u2191', KIND_FUNC, 'second'), key('CE', KIND_FUNC, 'ce'), key('C', KIND_FUNC, 'clear'),
        key('\u232B', KIND_FUNC, 'bs'), key('\u00F7', KIND_OP, 'op:/')],
      [key('\u03C0', KIND_FUNC, 'const:pi'), key('7', KIND_NUM, 'digit:7'), key('8', KIND_NUM, 'digit:8'),
        key('9', KIND_NUM, 'digit:9'), key('\u00D7', KIND_OP, 'op:*')],
      [key('n!', KIND_FUNC, 'unary:fact'), key('4', KIND_NUM, 'digit:4'), key('5', KIND_NUM, 'digit:5'),
        key('6', KIND_NUM, 'digit:6'), key('\u2212', KIND_OP, 'op:-')],
      [key('\u00B1', KIND_FUNC, 'neg'), key('1', KIND_NUM, 'digit:1'), key('2', KIND_NUM, 'digit:2'),
        key('3', KIND_NUM, 'digit:3'), key('+', KIND_OP, 'op:+')],
      [key('(', KIND_FUNC, 'paren:('), key(')', KIND_FUNC, 'paren:)'), key('0', KIND_NUM, 'digit:0'),
        key('.', KIND_NUM, 'dot'), key('=', KIND_EQ, 'eq')]
    ];
    return rows;
  }

  private isMathVar(s: string): boolean {
    return s === 'x' || s === 'y' || s === 'e' || s === '\u03C0' || s === 'n!';
  }

  private rows(): KeyDef[][] {
    return this.isSci() ? this.scientificRows() : this.standardRows();
  }

  // ---------- menu data ----------

  private menuEntries(): MenuEntry[] {
    return [
      mkMenu('标准', MI_MODE, MODE_STANDARD, 0),
      mkMenu('科学', MI_MODE, MODE_SCIENTIFIC, 0),
      mkMenu('程序员', MI_MODE, MODE_PROGRAMMER, 0),
      mkMenu('日期计算', MI_MODE, MODE_DATE, 0),
      mkMenu('转换器', MI_GROUP, 0, 0),
      mkMenu('体积', MI_UNITS, MODE_UNITS, 2),
      mkMenu('长度', MI_UNITS, MODE_UNITS, 0),
      mkMenu('重量和质量', MI_UNITS, MODE_UNITS, 3),
      mkMenu('温度', MI_UNITS, MODE_UNITS, 4),
      mkMenu('能量', MI_UNITS, MODE_UNITS, 8),
      mkMenu('面积', MI_UNITS, MODE_UNITS, 1),
      mkMenu('速度', MI_UNITS, MODE_UNITS, 6),
      mkMenu('时间', MI_UNITS, MODE_UNITS, 5),
      mkMenu('功率', MI_UNITS, MODE_UNITS, 9),
      mkMenu('数据', MI_UNITS, MODE_UNITS, 7),
      mkMenu('角度', MI_UNITS, MODE_UNITS, 11),
      mkMenu('压力', MI_UNITS, MODE_UNITS, 10),
      mkMenu('绘图', MI_MODE, MODE_GRAPH, 0)
    ];
  }

  private isMenuSel(e: MenuEntry): boolean {
    if (e.kind === MI_UNITS) {
      return this.appMode === MODE_UNITS && this.unitsCat === e.cat;
    }
    if (e.kind === MI_MODE) {
      return this.appMode === e.mode;
    }
    return false;
  }


  // ---------- builders ----------

  @Builder HLine() {
    Column()
      .width('100%')
      .height(this.lineH())
      .backgroundColor(this.lineColor())
  }

  @Builder HeaderBar() {
    Row() {
      Text('\u2630')
        .fontSize(this.winW() * 0.058)
        .fontFamily(UI_FONT)
        .fontColor(this.textColor())
        .width(this.winW() * 0.062)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.menuOpen = true;
        })
      Text(this.modeLabel())
        .fontSize(this.titleFs())
        .fontFamily(UI_FONT)
        .fontColor(this.textColor())
        .margin({ left: this.winW() * 0.048 })
        .layoutWeight(1)
        .maxLines(1)
        .textAlign(TextAlign.Start)
      Text('\u21BA')
        .fontSize(this.winW() * 0.040)
        .fontFamily(UI_FONT)
        .fontColor(this.mutedColor())
        .width(this.winW() * 0.062)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.showHistory = true;
        })
    }
    .width('100%')
    .height(this.headerH())
    .padding({ left: this.winW() * 0.016, right: this.winW() * 0.016 })
  }

  @Builder DisplayArea() {
    Column() {
      if (this.expressionText.length > 0) {
        Text(this.expressionText)
          .fontSize(this.exprFs())
          .fontFamily(UI_FONT)
          .fontColor(this.mutedColor())
          .width('100%')
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ bottom: this.winW() * 0.014 })
      }
      Text(this.displayText)
        .fontSize(this.dispFs())
        .fontFamily(UI_FONT)
        .fontColor(this.textColor())
        .width('100%')
        .textAlign(TextAlign.End)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .height(this.dispH())
    .padding({ left: this.winW() * 0.03, right: this.winW() * 0.025, bottom: this.winW() * 0.0343 })
    .justifyContent(FlexAlign.End)
    .alignItems(HorizontalAlign.End)
  }

  @Builder MemRow() {
    Row() {
      this.MemKey('MC', 'mem:clear', this.hasMemory)
      this.MemKey('MR', 'mem:recall', this.hasMemory)
      this.MemKey('M+', 'mem:add', true)
      this.MemKey('M-', 'mem:sub', true)
      this.MemKey('MS', 'mem:store', true)
      this.MemKey('M\u02C7', 'mem:list', true)
    }
    .width('100%')
    .height(this.memH())
  }

  @Builder MemKey(label: string, action: string, enabled: boolean) {
    Text(label)
      .fontSize(this.memFs())
      .fontFamily(UI_FONT)
      .fontColor(this.mutedColor())
      .opacity(enabled ? 1 : 0.38)
      .textAlign(TextAlign.Center)
      .layoutWeight(1)
      .height('100%')
      .onClick(() => {
        if (enabled) {
          this.onAction(action);
        }
      })
  }

  @Builder DegRow() {
    Row() {
      Text(this.angleLabel())
        .fontSize(this.memFs())
        .fontFamily(UI_FONT)
        .fontColor(this.accentTextColor())
        .textAlign(TextAlign.Center)
        .layoutWeight(1)
        .height('100%')
        .onClick(() => {
          this.cycleAngle();
        })
      Text('HYP')
        .fontSize(this.memFs())
        .fontFamily(UI_FONT)
        .fontColor(this.hyp ? this.accentTextColor() : this.textColor())
        .textAlign(TextAlign.Center)
        .layoutWeight(1)
        .height('100%')
        .onClick(() => {
          this.onAction('hyp');
        })
      Text('F-E')
        .fontSize(this.memFs())
        .fontFamily(UI_FONT)
        .fontColor(this.textColor())
        .textAlign(TextAlign.Center)
        .layoutWeight(1)
        .height('100%')
        .opacity(0.55)
      Blank().layoutWeight(1)
      Blank().layoutWeight(1)
      Blank().layoutWeight(1)
    }
    .width('100%')
    .height(this.degH())
  }

  @Builder KeyCell(k: KeyDef) {
    Stack() {
      Row() {
        Text(k.label)
          .fontSize(this.keyFontFor(k))
          .fontFamily(UI_FONT)
          .fontColor(this.textColor())
          .fontStyle(this.isMathVar(k.label) ? FontStyle.Italic : FontStyle.Normal)
          .maxLines(1)
        if (k.sup !== '') {
          Text(k.sup)
            .fontSize(this.keyFontFor(k) * 0.62)
            .fontFamily(UI_FONT)
            .fontColor(this.textColor())
            .fontStyle(this.isMathVar(k.sup) ? FontStyle.Italic : FontStyle.Normal)
            .maxLines(1)
            .margin({ left: this.winW() * 0.0015 })
            .offset({ x: 0, y: -this.keyFontFor(k) * 0.30 })
        }
      }
      .justifyContent(FlexAlign.Center)

      if (k.arrow === 1) {
        Text('\u2191')
          .fontSize(this.keyFontFor(k) * 0.60)
          .fontFamily(UI_FONT)
          .fontColor(this.mutedColor())
          .offset({ x: 0, y: this.keyFontFor(k) * 0.95 })
      }
    }
    .layoutWeight(1)
    .height('100%')
    .onClick(() => {
      this.onAction(k.action);
    })
  }

  @Builder KeypadBlock() {
    Column() {
      ForEach(this.rows(), (row: KeyDef[], ri: number) => {
        Row() {
          ForEach(row, (k: KeyDef, ci: number) => {
            this.KeyCell(k)
          }, (k: KeyDef, ci: number) => 'k' + String(ri) + '_' + String(ci))
        }
        .width('100%')
        .height(this.keyRowH())
        .backgroundColor(ri >= (this.isSci() ? 2 : 1) ? this.panelColor() : this.pageColor())
      }, (row: KeyDef[], ri: number) => 'r' + String(ri) + '_' + String(Math.round(this.keyRowH())))
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder CalcPage() {
    Column() {
      this.DisplayArea()
      if (this.isSci()) {
        this.DegRow()
        this.HLine()
      }
      this.MemRow()
      this.HLine()
      this.KeypadBlock()
    }
    .width('100%')
    .layoutWeight(1)
  }

  // ---------- menu ----------

  @Builder MenuRow(e: MenuEntry) {
    Column() {
      Text(e.label)
        .fontSize(this.menuFs())
        .fontFamily(e.kind === MI_GROUP ? UI_FONT_SEMIBOLD : UI_FONT)
        .fontColor(this.textColor())
        .maxLines(1)
        .width('100%')
        .textAlign(TextAlign.Start)
    }
    .width('100%')
    .height(this.winW() * 0.0933)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .padding({ left: this.winW() * 0.125, right: this.winW() * 0.02 })
    .backgroundColor(this.isMenuSel(e) ? this.paneSelColor() : '#00000000')
    .onClick(() => {
      if (e.kind === MI_MODE) {
        this.selectMode(e.mode);
      } else if (e.kind === MI_UNITS) {
        this.selectUnits(e.cat);
      }
    })
  }

  @Builder MenuPane() {
    Row() {
      Column() {
        Row() {
          Text('\u2630')
            .fontSize(this.winW() * 0.050)
            .fontFamily(UI_FONT)
            .fontColor(this.textColor())
            .width(this.winW() * 0.062)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.menuOpen = false;
            })
          Text('计算器')
            .fontSize(this.titleFs())
            .fontFamily(UI_FONT)
            .fontColor(this.textColor())
            .margin({ left: this.winW() * 0.048 })
            .layoutWeight(1)
            .maxLines(1)
        }
        .width('100%')
        .height(this.headerH())
        .padding({ left: this.winW() * 0.016, right: this.winW() * 0.016 })

        List() {
          ForEach(this.menuEntries(), (e: MenuEntry, i: number) => {
            ListItem() {
              this.MenuRow(e)
            }
          }, (e: MenuEntry, i: number) => 'mn' + String(i) + e.label)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)

        this.HLine()

        Row() {
          Text('\u24D8')
            .fontSize(this.menuFs())
            .fontFamily(UI_FONT)
            .fontColor(this.textColor())
            .margin({ right: this.winW() * 0.02 })
          Text('关于')
            .fontSize(this.menuFs())
            .fontFamily(UI_FONT)
            .fontColor(this.textColor())
            .maxLines(1)
        }
        .width('100%')
        .height(this.winW() * 0.0933)
        .alignItems(VerticalAlign.Center)
        .padding({ left: this.winW() * 0.125, right: this.winW() * 0.02 })
        .onClick(() => {
          this.menuOpen = false;
          this.showAbout();
        })
      }
      .width(this.winW() * 0.5326)
      .height('100%')
      .padding({ bottom: this.botInset() })
      .backgroundColor(this.paneColor())

      Column()
        .layoutWeight(1)
        .height('100%')
        .onClick(() => {
          this.menuOpen = false;
        })
    }
    .width('100%')
    .height(this.winH() - SB_H)
    .margin({ top: SB_H })
  }

  private showAbout(): void {
    AlertDialog.show({
      title: '计算器',
      message: 'HarmonyOS 移植版。\n算法与交互来自微软开源项目 microsoft/calculator（MIT 许可）。\n内置任意精度十进制运算引擎，不依赖浮点。',
      alignment: DialogAlignment.Center,
      confirm: {
        value: '好',
        action: () => {
        }
      }
    });
  }

  @Builder HistoryPanel() {
    Row() {
      Column()
        .layoutWeight(1)
        .height('100%')
        .onClick(() => {
          this.showHistory = false;
        })
      Column() {
        Row() {
          Text('历史记录')
            .fontSize(this.titleFs())
            .fontFamily(UI_FONT)
            .fontColor(this.textColor())
            .layoutWeight(1)
          Text('清空')
            .fontSize(this.memFs())
            .fontFamily(UI_FONT)
            .fontColor(this.accentTextColor())
            .padding(this.winW() * 0.02)
            .onClick(() => {
              this.engine.clearHistory();
              this.refresh();
            })
          Text('关闭')
            .fontSize(this.memFs())
            .fontFamily(UI_FONT)
            .fontColor(this.mutedColor())
            .padding(this.winW() * 0.02)
            .onClick(() => {
              this.showHistory = false;
            })
        }
        .width('100%')
        .height(this.headerH())
        .padding({ left: this.winW() * 0.03, right: this.winW() * 0.02 })

        this.HLine()

        if (this.history.length === 0) {
          Column() {
            Text('还没有计算记录')
              .fontSize(this.memFs())
              .fontFamily(UI_FONT)
              .fontColor(this.mutedColor())
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.history, (item: HistoryItem, index: number) => {
              ListItem() {
                Column() {
                  Text(item.expression)
                    .fontSize(this.memFs())
                    .fontFamily(UI_FONT)
                    .fontColor(this.mutedColor())
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                    .textAlign(TextAlign.End)
                  Text(item.result)
                    .fontSize(this.winW() * 0.045)
                    .fontFamily(UI_FONT)
                    .fontColor(this.textColor())
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                    .textAlign(TextAlign.End)
                    .margin({ top: this.winW() * 0.004 })
                }
                .width('100%')
                .padding({ left: this.winW() * 0.03, right: this.winW() * 0.03, top: this.winW() * 0.02, bottom: this.winW() * 0.02 })
                .onClick(() => {
                  this.engine.useHistoryValue(item.value);
                  this.showHistory = false;
                  this.refresh();
                })
              }
            }, (item: HistoryItem, index: number) => String(index) + item.stamp)
          }
          .layoutWeight(1)
          .width('100%')
          .scrollBar(BarState.Off)
        }
      }
      .width(this.winW() * 0.5326)
      .height('100%')
      .padding({ bottom: this.botInset() })
      .backgroundColor(this.paneColor())
    }
    .width('100%')
    .height(this.winH() - SB_H)
    .margin({ top: SB_H })
  }

  // ---------- page ----------

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        this.HeaderBar()
        if (this.isCalc()) {
          this.CalcPage()
        } else if (this.appMode === MODE_PROGRAMMER) {
          ProgrammerView({ isDark: this.dark(), bodyW: this.winW(), bodyH: this.bodyH() })
        } else if (this.appMode === MODE_UNITS) {
          UnitsView({ isDark: this.dark(), bodyW: this.winW(), bodyH: this.bodyH(), cat: this.unitsCat })
        } else if (this.appMode === MODE_DATE) {
          DateView({ isDark: this.dark(), bodyW: this.winW(), bodyH: this.bodyH() })
        } else {
          GraphView({ isDark: this.dark(), bodyW: this.winW(), bodyH: this.bodyH() })
        }
      }
      .width('100%')
      .height('100%')
      .padding({ bottom: this.botInset() })
      .backgroundColor(this.pageColor())

      if (this.menuOpen) {
        this.MenuPane()
      }
      if (this.showHistory) {
        this.HistoryPanel()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageColor())
    .onAreaChange((oldArea: Area, newArea: Area) => {
      this.availW = newArea.width as number;
      this.availH = newArea.height as number;
    })
  }
}