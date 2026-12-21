import { UnitConverter, UnitCategory, UnitDef } from '../core/Units';
import { Dec, decRound } from '../core/Dec';
import { UI_FONT, UI_FONT_SEMILIGHT } from '../common/Fonts';

/**
 * 退格键标记：U+232B。仅作行内标记用——SegoeUI 无此字形（会退回 .notdef 方框），
 * SegoeUI Symbol 的字形又偏宽，因此实际图标用 Path 精确绘制（见 BsIcon）。
 */
const K_BS: string = '\u232B';

/** 换算结果对外显示的位数（WP10 只显示十余位，避免整行被长尾小数撑爆） */
const DISP_SIG: number = 12;
/** 「约等于 … K」提示的位数 */
const HINT_SIG: number = 4;

/** 正负号键：WP10 只在允许负值的类别（温度）显示，其余类别该格留空。 */
const K_PM: string = '\u00B1';

/**
 * 键盘内容：5 行 × 3 列，'' 表示空位。
 * WP10 单位换算键盘没有 ±、没有 =、没有运算符——输入即换算。
 */
const ROWS: string[][] = [
  ['', 'CE', K_BS],
  ['7', '8', '9'],
  ['4', '5', '6'],
  ['1', '2', '3'],
  [K_PM, '0', '.']
];
const ROW_IDX: number[] = [0, 1, 2, 3, 4];
const COL_IDX: number[] = [0, 1, 2];

/* ------------------------------------------------------------------
 * 1440 参考空间几何（截图 W=1440，body 高 2216 = 1.539W）。
 * 全部为“墨迹带”坐标，运行时乘以 k = bodyW / 1440。
 * ------------------------------------------------------------------ */
/** 数值左对齐 x */
const G_LEFT_VALUE: number = 40;
/** 单位下拉左对齐 x */
const G_LEFT_UNIT: number = 37;
/** 数值 1 文字带 y 148..222（高 75，字号 107 = 0.0743W） */
const G_V1_TOP: number = 148;
const G_V1_BOT: number = 222;
/** 单位 1 文字带 y 293..338（字号 48 = 0.033W） */
const G_U1_TOP: number = 293;
const G_U1_BOT: number = 338;
/** 数值 2 文字带 y 541..615 */
const G_V2_TOP: number = 541;
const G_V2_BOT: number = 615;
/** 单位 2 文字带 y 684..728 */
const G_U2_TOP: number = 684;
const G_U2_BOT: number = 728;
/** 数值字号（107 / 1440 = 0.0743W） */
const G_VALUE_SIZE: number = 107;
/** 单位下拉字号（48 / 1440 = 0.033W） */
const G_UNIT_SIZE: number = 48;
/** 键盘面板顶部（body 内 y），面板贴底时由 bodyH 反推 */
const G_PANEL_TOP: number = 1010;
/** 键盘行高（241 / 1440 = 0.1674W） */
const G_ROW_H: number = 241;
/** 数字键字号（73.5 / 1440 = 0.051W） */
const G_KEY_SIZE: number = 73.5;
/** CE 字号（54 / 1440 = 0.0375W，实测墨迹高 39） */
const G_SMALL_SIZE: number = 54;
/** 退格图标墨迹 49 × 37，描边 4.5（实测水平/垂直笔画 4px、斜画 7px） */
const G_BS_W: number = 49;
const G_BS_H: number = 37;
const G_BS_STROKE: number = 4.5;
/** 图标外框留白，避免描边与尖角斜接被裁切 */
const G_BS_PAD: number = 4;
/** 三列字符中心 x：311 / 722.5 / 1133.5 */
const G_COL_CENTER: number[] = [311, 722.5, 1133.5];
/** 单列命中区宽（相邻列正好相接，无缝隙） */
const G_CELL_W: number = 411;
/** 下拉箭头 ⌄ 墨迹尺寸 36 × 19 */
const G_CHEV_W: number = 36;
const G_CHEV_H: number = 19;
/** 单位名到箭头的间隔 */
const G_CHEV_GAP: number = 22;
/**
 * Segoe UI 数字/拉丁墨迹中心比行盒中心低 0.064em：
 * (ascent 1.079 − descent 0.251) / 2 − capHeight 0.700 / 2 = 0.064。
 * 行内留白在上下居中时对称抵消，故该偏移只由字体度量决定，与行盒高度无关。
 */
const INK_DELTA: number = 0.064;
/** 文字盒高 = 1.6 × 字号，留足行盒（1.33em）避免裁切 */
const BOX_RATIO: number = 1.6;

@Component
export struct UnitsView {
  @Prop isDark: boolean = true;
  @Prop bodyW: number = 360;
  @Prop bodyH: number = 560;
  /** 外部（菜单）传入的单位类别索引，与 UnitConverter.categories() 顺序一致 */
  @Prop @Watch('onCatChanged') cat: number = 0;
  @State catIdx: number = 0;
  @State fromIdx: number = 0;
  @State toIdx: number = 1;
  @State inText: string = '0';
  @State outText: string = '';
  /** 当前按下的键（仅用于按下高亮） */
  @State pressId: string = '';
  private cats: UnitCategory[] = UnitConverter.categories();

  aboutToAppear(): void {
    this.initCategory(this.clampCat(this.cat));
  }

  /** 外部类别变化时切换到该类别 */
  onCatChanged(): void {
    this.initCategory(this.clampCat(this.cat));
  }

  // ---------- theme ----------

  private pageBg(): string {
    return this.isDark ? '#000000' : '#FFFFFF';
  }

  private panelBg(): string {
    return this.isDark ? '#1F1F1F' : '#F3F3F3';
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

  /** 按下高亮（仅按下瞬间出现，其余时间完全平铺） */
  private pressBg(): string {
    return this.isDark ? '#333333' : '#DCDCDC';
  }

  // ---------- state ----------

  private clampCat(c: number): number {
    const n: number = this.cats.length;
    if (n <= 0) {
      return 0;
    }
    let v: number = Math.floor(c);
    if (!isFinite(v) || v < 0) {
      v = 0;
    }
    if (v > n - 1) {
      v = n - 1;
    }
    return v;
  }

  /** 在类别里按 id 找单位下标，找不到时退回 fallback */
  private unitIndex(c: UnitCategory, id: string, fallback: number): number {
    for (let i = 0; i < c.units.length; i++) {
      if (c.units[i].id === id) {
        return i;
      }
    }
    return fallback;
  }

  /**
   * 默认单位对：WP10 温度默认「华氏度 -> 摄氏度」、重量和质量默认「磅 -> 公吨」
   * （真机截图 0009/0010 的初始状态），其余类别取基准单位 -> 列表中下一个单位。
   */
  private initCategory(ci: number): void {
    this.catIdx = ci;
    const c: UnitCategory = this.cats[ci];
    let f: number = 0;
    for (let i = 0; i < c.units.length; i++) {
      const u: UnitDef = c.units[i];
      if (u.factor === '1' && u.offset === '0') {
        f = i;
      }
    }
    let fi: number = f;
    let ti: number = f === 0 ? 1 : 0;
    if (c.id === 'temperature') {
      fi = this.unitIndex(c, 'f', f);
      ti = this.unitIndex(c, 'c', 0);
    } else if (c.id === 'mass') {
      fi = this.unitIndex(c, 'lb', f);
      ti = this.unitIndex(c, 't', 0);
    }
    if (ti >= c.units.length || ti === fi) {
      ti = fi === 0 ? 1 : 0;
    }
    this.fromIdx = fi;
    this.toIdx = ti;
    // 切换类别时回到 0，避免把上一个类别的负号/输入带过来
    this.inText = '0';
    this.pressId = '';
    this.recalc();
  }

  /** 是否显示 ±：只有温度允许负数输入（与 WP10 真机一致） */
  private negAllowed(): boolean {
    return this.curCat().id === 'temperature';
  }

  private curCat(): UnitCategory {
    return this.cats[this.clampCat(this.catIdx)];
  }

  /** 取单位时再夹一次下标：即使外部改 cat 的时机早于 @Watch 回调，也不会越界 */
  private fromUnit(): UnitDef {
    const u: UnitDef[] = this.curCat().units;
    return u[this.fromIdx >= 0 && this.fromIdx < u.length ? this.fromIdx : 0];
  }

  private toUnit(): UnitDef {
    const u: UnitDef[] = this.curCat().units;
    return u[this.toIdx >= 0 && this.toIdx < u.length ? this.toIdx : 0];
  }

  private unitName(which: number): string {
    return which === 0 ? this.fromUnit().name : this.toUnit().name;
  }

  /** 把十进制字符串四舍五入到 sig 位，解析失败原样返回 */
  private roundText(v: string, sig: number): string {
    if (v === '' || v === '-') {
      return v;
    }
    try {
      return decRound(Dec.parse(v), sig).toPlainString();
    } catch (e) {
      return v;
    }
  }

  /** 温度类别底部的「约等于 X K」提示；其他类别返回空串 */
  private hintText(): string {
    if (this.curCat().id !== 'temperature') {
      return '';
    }
    let v: string = this.inText;
    if (v.endsWith('.')) {
      v = v.substring(0, v.length - 1);
    }
    if (v === '' || v === '-' || v === '.') {
      return '';
    }
    const k: string = UnitConverter.convert(v, this.fromUnit().id, 'k', 'temperature');
    if (k === '') {
      return '';
    }
    return '约等于 ' + this.roundText(k, HINT_SIG) + ' K';
  }

  private recalc(): void {
    let v: string = this.inText;
    if (v.endsWith('.')) {
      v = v.substring(0, v.length - 1);
    }
    if (v === '' || v === '-' || v === '.') {
      this.outText = '';
      return;
    }
    const raw: string = UnitConverter.convert(v, this.fromUnit().id, this.toUnit().id, this.curCat().id);
    this.outText = raw === '' ? '' : this.roundText(raw, DISP_SIG);
  }

  private pick(which: number, i: number): void {
    if (which === 0) {
      this.fromIdx = i;
    } else {
      this.toIdx = i;
    }
    this.recalc();
  }

  private press(label: string): void {
    if (label === 'CE') {
      this.inText = '0';
    } else if (label === K_BS) {
      if (this.inText.length > 1) {
        this.inText = this.inText.substring(0, this.inText.length - 1);
      } else {
        this.inText = '0';
      }
      if (this.inText === '' || this.inText === '-') {
        this.inText = '0';
      }
    } else if (label === K_PM) {
      if (this.inText.startsWith('-')) {
        this.inText = this.inText.substring(1);
      } else if (this.inText !== '0' && this.inText !== '') {
        this.inText = '-' + this.inText;
      }
    } else if (label === '.') {
      if (this.inText.indexOf('.') < 0) {
        this.inText = this.inText + '.';
      }
    } else {
      if (this.inText === '0') {
        this.inText = label;
      } else if (this.inText.length < 16) {
        this.inText = this.inText + label;
      }
    }
    this.recalc();
  }

  private pressKey(label: string): void {
    if (label === '') {
      return;
    }
    if (label === K_PM && !this.negAllowed()) {
      return;
    }
    this.press(label);
  }

  // ---------- metrics（全部乘 k = bodyW / 1440） ----------

  private k(): number {
    return this.bodyW / 1440;
  }

  /**
   * 键盘面板顶边：按 WP10 参考比例固定（1010/1440 W），上方数值区位置因而与参考完全一致。
   * 手机屏幕比 WP10 长，剩余高度全部给键盘行——与标准模式键盘填满屏的做法一致。
   */
  private panelTop(): number {
    const t: number = G_PANEL_TOP * this.k();
    return t > 0 ? t : 0;
  }

  private rowH(): number {
    const ideal: number = G_ROW_H * this.k();
    const avail: number = (this.bodyH - this.panelTop()) / 5;
    return avail > ideal ? avail : ideal;
  }

  private panelH(): number {
    return this.rowH() * 5;
  }

  private valueBoxH(): number {
    return G_VALUE_SIZE * this.k() * BOX_RATIO;
  }

  private unitBoxH(): number {
    return G_UNIT_SIZE * this.k() * BOX_RATIO;
  }

  /** 数值：墨迹带中心对齐，行盒内垂直居中，故再减去 0.064em 的字体视觉偏移 */
  private valueTop(top1440: number, bot1440: number, size: number): number {
    const cy: number = (top1440 + bot1440) * 0.5 * this.k();
    return cy - INK_DELTA * size - this.valueBoxH() * 0.5;
  }

  /** 单位（CJK 墨迹基本居中于行盒） */
  private unitTop(top1440: number, bot1440: number): number {
    const cy: number = (top1440 + bot1440) * 0.5 * this.k();
    return cy - this.unitBoxH() * 0.5;
  }

  private valueText(which: number): string {
    if (which === 0) {
      return this.inText === '' ? '0' : this.inText;
    }
    return this.outText === '' ? '0' : this.outText;
  }

  /** 数值过长时等比缩小字号，仍放不下则单行省略（绝不换行） */
  private valueSize(which: number): number {
    const base: number = G_VALUE_SIZE * this.k();
    const t: string = this.valueText(which);
    const len: number = t.length < 1 ? 1 : t.length;
    const avail: number = this.bodyW - G_LEFT_VALUE * 2 * this.k();
    const fit: number = avail / (0.58 * len);
    let f: number = base < fit ? base : fit;
    const minF: number = 24 * this.k();
    if (f < minF) {
      f = minF;
    }
    return f;
  }

  private keySize(label: string): number {
    if (label === 'CE') {
      return G_SMALL_SIZE * this.k();
    }
    return G_KEY_SIZE * this.k();
  }

  private keyId(ri: number, ci: number): string {
    return 'k' + ri + '_' + ci;
  }

  private cellBg(ri: number, ci: number): string {
    if (ROWS[ri][ci] === '') {
      return '#00000000';
    }
    if (ROWS[ri][ci] === K_PM && !this.negAllowed()) {
      return '#00000000';
    }
    return this.pressId === this.keyId(ri, ci) ? this.pressBg() : '#00000000';
  }

  private bsBoxW(): number {
    return (G_BS_W + G_BS_PAD * 2) * this.k();
  }

  private bsBoxH(): number {
    return (G_BS_H + G_BS_PAD * 2) * this.k();
  }

  /** 退格图标坐标：以 49 × 37 墨迹网格为基准，加留白后乘 k */
  private bsPt(x: number, y: number): string {
    const s: number = this.k();
    const p: number = G_BS_PAD * s;
    return (x * s + p).toFixed(2) + ' ' + (y * s + p).toFixed(2);
  }

  /** 五边形外框：左尖(2.5,18.5) → 上左角(18.5,2) → 右上(46.5,2) → 右下(46.5,35) → 下左(18.5,35) */
  private bsOutline(): string {
    return 'M' + this.bsPt(2.5, 18.5) +
      ' L' + this.bsPt(18.5, 2) +
      ' L' + this.bsPt(46.5, 2) +
      ' L' + this.bsPt(46.5, 35) +
      ' L' + this.bsPt(18.5, 35) + ' Z';
  }

  /** 内部叉：两条对角斜线（实测端点 (23.8,11)-(36.2,26) 与镜像） */
  private bsCross(): string {
    return 'M' + this.bsPt(23.8, 11) + ' L' + this.bsPt(36.2, 26) +
      ' M' + this.bsPt(36.2, 11) + ' L' + this.bsPt(23.8, 26);
  }

  /** 下拉箭头 ⌄ 的 Path 指令（36 × 19，线宽 3，四周留 2vp 描边防裁切） */
  private chevCommands(): string {
    const s: number = this.k();
    const x0: number = 2 * s;
    const y0: number = 2 * s;
    const w: number = G_CHEV_W * s;
    const h: number = G_CHEV_H * s;
    return 'M' + x0.toFixed(2) + ' ' + y0.toFixed(2) +
      ' L' + (x0 + w * 0.5).toFixed(2) + ' ' + (y0 + h).toFixed(2) +
      ' L' + (x0 + w).toFixed(2) + ' ' + y0.toFixed(2);
  }

  // ---------- menus ----------

  @Builder
  FromMenu() {
    Menu() {
      ForEach(this.curCat().units, (u: UnitDef, i: number) => {
        MenuItem({ content: u.name })
          .onClick(() => {
            this.pick(0, i);
          })
      }, (u: UnitDef, i: number) => 'fm' + u.id)
    }
  }

  @Builder
  ToMenu() {
    Menu() {
      ForEach(this.curCat().units, (u: UnitDef, i: number) => {
        MenuItem({ content: u.name })
          .onClick(() => {
            this.pick(1, i);
          })
      }, (u: UnitDef, i: number) => 'tm' + u.id)
    }
  }

  // ---------- builders ----------

  /** 单位下拉的可见内容：蓝色单位名 + 蓝色 ⌄ */
  @Builder
  UnitLabel(which: number) {
    Row() {
      Text(this.unitName(which))
        .fontSize(G_UNIT_SIZE * this.k())
        .fontFamily(UI_FONT)
        .fontColor(this.accentColor())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: this.bodyW - (G_LEFT_UNIT + 130) * this.k() })
      Path()
        .width((G_CHEV_W + 4) * this.k())
        .height((G_CHEV_H + 7) * this.k())
        .commands(this.chevCommands())
        .stroke(this.accentColor())
        .strokeWidth(3 * this.k())
        .fill(Color.Transparent)
        .margin({ left: G_CHEV_GAP * this.k() })
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  FromDrop() {
    Row() {
      this.UnitLabel(0)
    }
    .alignItems(VerticalAlign.Center)
    .height(this.unitBoxH())
    .position({ x: G_LEFT_UNIT * this.k(), y: this.unitTop(G_U1_TOP, G_U1_BOT) })
    .bindMenu(this.FromMenu())
  }

  @Builder
  ToDrop() {
    Row() {
      this.UnitLabel(1)
    }
    .alignItems(VerticalAlign.Center)
    .height(this.unitBoxH())
    .position({ x: G_LEFT_UNIT * this.k(), y: this.unitTop(G_U2_TOP, G_U2_BOT) })
    .bindMenu(this.ToMenu())
  }

  /** 数值：左对齐、单行、白色（which=0 为输入值，1 为换算值） */
  @Builder
  ValueLine(which: number) {
    Row() {
      Text(this.valueText(which))
        .fontSize(this.valueSize(which))
        .fontFamily(UI_FONT)
        .fontColor(this.textColor())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Start)
        .width('100%')
    }
    .width(this.bodyW - G_LEFT_VALUE * this.k())
    .height(this.valueBoxH())
    .justifyContent(FlexAlign.Start)
    .alignItems(VerticalAlign.Center)
    .position({
      x: G_LEFT_VALUE * this.k(),
      y: which === 0
        ? this.valueTop(G_V1_TOP, G_V1_BOT, this.valueSize(0))
        : this.valueTop(G_V2_TOP, G_V2_BOT, this.valueSize(1))
    })
  }

  /** 退格图标：五边形外框 + 内部叉，纯 Path 绘制（不依赖字体字形） */
  @Builder
  BsIcon() {
    Stack() {
      Path()
        .width(this.bsBoxW())
        .height(this.bsBoxH())
        .commands(this.bsOutline())
        .stroke(this.textColor())
        .strokeWidth(G_BS_STROKE * this.k())
        .fill(Color.Transparent)
      Path()
        .width(this.bsBoxW())
        .height(this.bsBoxH())
        .commands(this.bsCross())
        .stroke(this.textColor())
        .strokeWidth(G_BS_STROKE * this.k())
        .strokeLineCap(LineCapStyle.Round)
        .fill(Color.Transparent)
    }
    .width(this.bsBoxW())
    .height(this.bsBoxH())
  }

  @Builder
  KeyCell(ri: number, ci: number) {
    Row() {
      if (ROWS[ri][ci] === K_PM && !this.negAllowed()) {
        // WP10 的非温度类别在这一格留空
      } else if (ROWS[ri][ci] === K_BS) {
        this.BsIcon()
      } else if (ROWS[ri][ci] !== '') {
        Text(ROWS[ri][ci])
          .fontSize(this.keySize(ROWS[ri][ci]))
          .fontFamily(UI_FONT)
          .fontColor(this.textColor())
          .maxLines(1)
          .offset({ x: 0, y: -INK_DELTA * this.keySize(ROWS[ri][ci]) })
      }
    }
    .width(G_CELL_W * this.k())
    .height(this.rowH())
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .position({ x: (G_COL_CENTER[ci] - G_CELL_W * 0.5) * this.k(), y: 0 })
    .backgroundColor(this.cellBg(ri, ci))
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        if (ROWS[ri][ci] !== '') {
          this.pressId = this.keyId(ri, ci);
        }
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        if (this.pressId === this.keyId(ri, ci)) {
          this.pressId = '';
        }
      }
    })
    .onClick(() => {
      this.pressKey(ROWS[ri][ci]);
    })
  }

  /** 键盘面板：整片 #1F1F1F，行高相等，列间无缝隙 */
  @Builder
  Keypad() {
    Column() {
      ForEach(ROW_IDX, (ri: number) => {
        Stack({ alignContent: Alignment.TopStart }) {
          ForEach(COL_IDX, (ci: number) => {
            this.KeyCell(ri, ci)
          }, (ci: number) => 'cell' + ri + '_' + ci)
        }
        .width('100%')
        .height(this.rowH())
      }, (ri: number) => 'krow' + ri)
    }
    .width('100%')
    .height(this.panelH())
    .position({ x: 0, y: this.panelTop() })
    .backgroundColor(this.panelBg())
  }

  /** 温度类别专用的「约等于 X K」提示行（WP10 温度页底部有这一行） */
  @Builder
  HintLine() {
    if (this.hintText() !== '') {
      Text(this.hintText())
        .fontSize(G_UNIT_SIZE * 0.72 * this.k())
        .fontFamily(UI_FONT)
        .fontColor(this.mutedColor())
        .position({ x: G_LEFT_UNIT * this.k(), y: (G_U2_BOT + 34) * this.k() })
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.Keypad()
      this.ValueLine(0)
      this.FromDrop()
      this.ValueLine(1)
      this.ToDrop()
      this.HintLine()
    }
    .width(this.bodyW)
    .height(this.bodyH)
    .backgroundColor(this.pageBg())
  }
}
