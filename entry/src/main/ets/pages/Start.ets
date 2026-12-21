import { display, router } from '@kit.ArkUI';
import { batteryInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { Store } from '../core/Store';
import { WpTile } from '../wp/components/WpTile';
import { WpIcon } from '../wp/components/WpIcon';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { AppListView } from '../wp/components/AppList';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';

const LIVE_PERIOD: number = 12;

class GroupTile {
  id: string = '';
  name: string = '';
  members: string[] = [];
  stack: boolean = false;
  face: number = 0;
}

class TileTint {
  id: string = '';
  color: string = '';

  constructor(id: string, color: string) {
    this.id = id;
    this.color = color;
  }
}

@Component
struct StartView {
  @State winW: number = 360;
  @StorageLink('wpAccent') accent: string = WP_ACCENT;
  @StorageLink('mailUnread') unread: number = -1;
  @StorageProp('calcLastVal') calcLastVal: string = '';
  @StorageProp('calcLastExpr') calcLastExpr: string = '';
  @StorageProp('startEpoch') @Watch('onEpoch') epoch: number = 0;
  @StorageProp('startActive') @Watch('onActive') active: boolean = false;
  @State tick: number = 0;
  @State dayNum: string = '';
  @State weekday: string = '';
  @State monthStr: string = '';
  @State greet: string = '';
  @State videoCount: number = 0;
  @State sizes: string[] = ['4x2', '2x2', '1x1', '1x1', '1x1', '1x1', '1x1', '1x1', '1x1', '1x1'];
  @State editOpen: boolean = false;
  @State editId: string = '';
  @State order: string[] = ['calc', 'mail', 'settings', 'calendar', 'about', 'apps', 'files', 'video', 'phone', 'cortana'];
  @StorageProp('startTileAlpha') tileAlpha: number = 1;
  @StorageProp('startBg') bgPath: string = '';
  @StorageProp('startBgOpacity') bgOpacity: number = 0.35;
  @State groups: GroupTile[] = [];
  @State folderOpenId: string = '';
  @StorageProp('waveTime') @Watch('onWave') waveTime: number = 0;
  @State waveCut: number = -1;
  @State canUndo: boolean = false;
  @State canRedo: boolean = false;
  @State resizing: boolean = false;
  private undoStack: string[] = [];
  private redoStack: string[] = [];
  private resBaseW: number = 1;
  private resBaseH: number = 1;
  private resStartX: number = 0;
  private resStartY: number = 0;
  private resChanged: boolean = false;
  @State tints: TileTint[] = [];
  private pal: string[] = ['#0098DF', '#009C82', '#65A913', '#ED7111', '#DF1568', '#8351C8', '#D5362D', '#0071C5', '#00A6BA', '#AA00B9', '#A18B58', '#687A83'];
  @State dragId: string = '';
  @State dragX: number = 0;
  @State dragY: number = 0;
  private dragIndex: number = -1;
  private dragCX: number = 0;
  private dragCY: number = 0;
  private dragStartWX: number = 0;
  private dragStartWY: number = 0;
  private timer: number = -1;
  onOpenApps: () => void = () => {
  };

  aboutToAppear(): void {
    Store.init(getContext(this) as common.Context);
    AppStorage.setOrCreate<string>('wpAccent', Store.getStr('ui.accent', WP_ACCENT));
    AppStorage.setOrCreate<number>('startTileAlpha', Store.getNum('start.tilealpha', 1));
    AppStorage.setOrCreate<string>('startBg', Store.getStr('start.bg', ''));
    AppStorage.setOrCreate<number>('startBgOpacity', Store.getNum('start.bgopacity', 0.35));
    AppStorage.setOrCreate<string>('tileMotion', Store.getStr('start.motion', 'flip'));
    try {
      const rt: string = Store.getStr('start.tint', '');
      if (rt.length > 0) {
        this.tints = JSON.parse(rt) as TileTint[];
      }
    } catch (e) {
    }
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.refreshFaces();
    this.loadLayout();
    if (this.active) {
      this.startTick();
    }
  }

  aboutToDisappear(): void {
    this.stopTick();
  }

  onEpoch(): void {
    this.refreshFaces();
    this.loadLayout();
    this.waveCut = -1;
  }

  onWave(): void {
    if (this.waveTime <= 0) {
      return;
    }
    this.waveCut = -1;
    for (let i = 0; i < this.order.length; i++) {
      setTimeout(() => {
        this.waveCut = i;
      }, i * 22);
    }
  }

  onActive(): void {
    if (this.active) {
      this.refreshFaces();
      this.startTick();
    } else {
      this.stopTick();
    }
  }

  private startTick(): void {
    if (this.timer >= 0) {
      return;
    }
    this.tick = 0;
    this.timer = setInterval(() => {
      this.tick = this.tick + 1;
    }, 2500);
  }

  private stopTick(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  /** 动态磁贴背面用到的实时数据：日期 / 问候 / 最近视频数 / 上次计算结果 */
  private refreshFaces(): void {
    const now: Date = new Date();
    this.dayNum = String(now.getDate());
    const wd: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    this.weekday = wd[now.getDay()];
    this.monthStr = String(now.getMonth() + 1) + '月';
    const h: number = now.getHours();
    if (h < 6) {
      this.greet = '凌晨好';
    } else if (h < 12) {
      this.greet = '上午好';
    } else if (h < 14) {
      this.greet = '中午好';
    } else if (h < 18) {
      this.greet = '下午好';
    } else {
      this.greet = '晚上好';
    }
    const raw: string = Store.getStr('video.recent', '');
    let n: number = 0;
    if (raw.length > 0) {
      try {
        const arr: Object[] = JSON.parse(raw) as Object[];
        n = arr.length;
      } catch (e) {
        n = 0;
      }
    }
    this.videoCount = n;
    const val: string = Store.getStr('calc.last.val', '');
    const ex: string = Store.getStr('calc.last.expr', '');
    AppStorage.setOrCreate<string>('calcLastVal', val);
    AppStorage.setOrCreate<string>('calcLastExpr', ex);
  }

  private pad(): number {
    return this.winW * 0.0085;
  }

  private gap(): number {
    return this.winW * 0.0085;
  }

  private unit(): number {
    return (this.winW - this.pad() * 2 - this.gap() * 3) / 4;
  }

  private wide(): number {
    return this.unit() * 4 + this.gap() * 3;
  }

  private medium(): number {
    return this.unit() * 2 + this.gap();
  }

  private double(): number {
    return this.unit() * 2 + this.gap();
  }

  // ---------- 磁贴尺寸（小 / 中 / 宽）与自动排布 ----------

  private tileIds(): string[] {
    return ['calc', 'mail', 'settings', 'calendar', 'about', 'apps', 'files', 'video', 'phone', 'cortana'];
  }

  private loadLayout(): void {
    const defOrder: string[] = ['calc', 'mail', 'settings', 'calendar', 'about', 'apps', 'files', 'video', 'phone', 'cortana'];
    try {
      const rg: string = Store.getStr('start.groups', '');
      if (rg.length > 0) {
        this.groups = JSON.parse(rg) as GroupTile[];
      }
    } catch (e) {
    }
    let ord: string[] = defOrder.slice();
    try {
      const ro: string = Store.getStr('start.order', '');
      if (ro.length > 0) {
        const a: string[] = JSON.parse(ro) as string[];
        if (a.length > 0 && a.length <= 20) {
          let good: boolean = true;
          for (let i = 0; i < a.length; i++) {
            if (defOrder.indexOf(a[i]) < 0 && !a[i].startsWith('g') && !a[i].startsWith('w:')) {
              good = false;
            }
            for (let j = 0; j < i; j++) {
              if (a[j] === a[i]) {
                good = false;
              }
            }
          }
          if (good) {
            ord = a;
          }
        }
      }
    } catch (e) {
    }
    const sz: string[] = [];
    for (let i = 0; i < ord.length; i++) {
      const id: string = ord[i];
      sz.push(id === 'calc' ? '4x2' : (id === 'mail' ? '2x2' : '1x1'));
    }
    try {
      const raw: string = Store.getStr('start.sizes2', '');
      if (raw.length > 0) {
        const a: string[] = JSON.parse(raw) as string[];
        if (a.length === ord.length) {
          for (let i = 0; i < a.length; i++) {
            sz[i] = a[i].length >= 3 && a[i].indexOf('x') > 0 ? a[i] : '1x1';
          }
        }
      } else {
        const old: string = Store.getStr('start.sizes', '');
        if (old.length > 0) {
          const a: number[] = JSON.parse(old) as number[];
          if (a.length === ord.length) {
            for (let i = 0; i < a.length; i++) {
              sz[i] = a[i] === 1 ? '2x2' : (a[i] === 2 ? '4x2' : '1x1');
            }
          }
        }
      }
    } catch (e) {
    }
    this.order = ord;
    this.sizes = sz;
  }

  private saveLayout(): void {
    Store.setStr('start.order', JSON.stringify(this.order));
    Store.setStr('start.sizes2', JSON.stringify(this.sizes));
  }

  private sw(i: number): number {
    const c: string = this.sizes[i];
    const x: number = c.indexOf('x');
    if (x < 0) {
      return 1;
    }
    const v: number = parseInt(c.substring(0, x));
    return v >= 1 ? v : 1;
  }

  private sh(i: number): number {
    const c: string = this.sizes[i];
    const x: number = c.indexOf('x');
    if (x < 0) {
      return 1;
    }
    const v: number = parseInt(c.substring(x + 1));
    return v >= 1 ? v : 1;
  }

  private isSmall(i: number): boolean {
    return this.sw(i) === 1 && this.sh(i) === 1;
  }

  private isWide(i: number): boolean {
    return this.sw(i) >= 4;
  }

  private spanCode(w: number, h: number): string {
    return String(w) + 'x' + String(h);
  }

  private resizeSpan(i: number, w: number, h: number): void {
    const nw: number = w < 1 ? 1 : (w > 4 ? 4 : w);
    const nh: number = h < 1 ? 1 : (h > 6 ? 6 : h);
    const next: string[] = this.sizes.slice();
    next[i] = this.spanCode(nw, nh);
    this.sizes = next;
  }

  private wOf(i: number): number {
    return this.sw(i);
  }

  private hOf(i: number): number {
    return this.sh(i);
  }

  /** 4 列网格的贪心排布：每项返回 [列, 行] */
  private tilePos(): number[] {
    const occ: boolean[] = [];
    const out: number[] = [];
    for (let i = 0; i < this.order.length; i++) {
      const w: number = this.wOf(i);
      const h: number = this.hOf(i);
      let placed: boolean = false;
      for (let r = 0; r < 200 && !placed; r++) {
        for (let c = 0; c + w <= 4 && !placed; c++) {
          let ok: boolean = true;
          for (let rr = r; rr < r + h && ok; rr++) {
            for (let cc = c; cc < c + w; cc++) {
              if (occ[rr * 4 + cc] === true) {
                ok = false;
                break;
              }
            }
          }
          if (ok) {
            for (let rr = r; rr < r + h; rr++) {
              for (let cc = c; cc < c + w; cc++) {
                occ[rr * 4 + cc] = true;
              }
            }
            out.push(c);
            out.push(r);
            placed = true;
          }
        }
      }
    }
    return out;
  }

  private tx(i: number): number {
    return this.pad() + this.tilePos()[i * 2] * (this.unit() + this.gap());
  }

  private ty(i: number): number {
    return this.gap() + this.tilePos()[i * 2 + 1] * (this.unit() + this.gap());
  }

  private tileW(i: number): number {
    return this.wOf(i) * this.unit() + (this.wOf(i) - 1) * this.gap();
  }

  private tileH(i: number): number {
    return this.hOf(i) * this.unit() + (this.hOf(i) - 1) * this.gap();
  }

  private gridH(): number {
    const p: number[] = this.tilePos();
    let rows: number = 0;
    for (let i = 0; i < this.order.length; i++) {
      const e: number = p[i * 2 + 1] + this.hOf(i);
      if (e > rows) {
        rows = e;
      }
    }
    return rows * (this.unit() + this.gap()) + this.gap();
  }

  private iconK(id: string, sz: string): number {
    const w: number = parseInt(sz.substring(0, sz.indexOf('x')));
    if (id === 'calc') {
      return w >= 4 ? 0.44 : (w >= 2 ? 0.36 : 0.34);
    }
    if (id === 'mail') {
      return w >= 4 ? 0.38 : (w >= 2 ? 0.36 : 0.34);
    }
    if (w === 1) {
      return 0.38;
    }
    if (w >= 4) {
      return 0.30;
    }
    return 0.34;
  }

  private bigK(id: string): number {
    if (id === 'mail') {
      return 0.52;
    }
    if (id === 'about') {
      return 0.28;
    }
    if (id === 'cortana') {
      return 0.26;
    }
    if (id === 'calc') {
      return 0.40;
    }
    return 0.42;
  }

  private bigFont(id: string, sz: string): number {
    const w: number = parseInt(sz.substring(0, sz.indexOf('x')));
    const mul: number = w === 1 ? 1 : (w === 2 ? 1.3 : 1.2);
    return this.unit() * this.bigK(id) * mul;
  }

  private newKind(id: string): string {
    if (id === 'clock') {
      return 'clock';
    }
    if (id === 'weather') {
      return 'weather';
    }
    if (id === 'photos') {
      return 'photo';
    }
    if (id === 'music') {
      return 'music';
    }
    if (id === 'sms') {
      return 'sms';
    }
    if (id === 'people') {
      return 'people';
    }
    return 'dial';
  }

  private newTarget(id: string): string {
    if (id === 'clock') {
      return 'pages/Clock';
    }
    if (id === 'weather') {
      return 'pages/Weather';
    }
    if (id === 'photos') {
      return 'pages/Photos';
    }
    if (id === 'music') {
      return 'pages/Music';
    }
    if (id === 'sms') {
      return 'pages/Messages';
    }
    if (id === 'people') {
      return 'pages/People';
    }
    return 'pages/Dialer';
  }

  private tintOf(id: string): string {
    for (let i = 0; i < this.tints.length; i++) {
      if (this.tints[i].id === id) {
        return this.tints[i].color;
      }
    }
    return '';
  }

  private tileAccent(id: string): string {
    const t: string = this.tintOf(id);
    const base: string = t.length === 7 ? t : this.accent;
    const a: number = this.tileAlpha;
    if (a >= 0.999) {
      return base;
    }
    let h: string = Math.round(a * 255).toString(16);
    if (h.length < 2) {
      h = '0' + h;
    }
    if (base.length === 7) {
      return '#' + h.toUpperCase() + base.substring(1);
    }
    return base;
  }

  private setTint(c: string): void {
    const next: TileTint[] = [];
    for (let i = 0; i < this.tints.length; i++) {
      if (this.tints[i].id !== this.editId) {
        next.push(this.tints[i]);
      }
    }
    if (c.length > 0) {
      next.push(new TileTint(this.editId, c));
    }
    this.tints = next;
    Store.setStr('start.tint', JSON.stringify(next));
  }

  private snapshot(): string {
    return JSON.stringify({ o: this.order, s: this.sizes });
  }

  private pushUndo(): void {
    this.undoStack.push(this.snapshot());
    if (this.undoStack.length > 50) {
      this.undoStack.shift();
    }
    this.redoStack = [];
    this.canUndo = true;
    this.canRedo = false;
  }

  private applySnap(snap: string): void {
    try {
      const p = JSON.parse(snap) as Record<string, string>;
      this.order = JSON.parse(p['o']) as string[];
      this.sizes = JSON.parse(p['s']) as string[];
      this.saveLayout();
    } catch (e) {
    }
  }

  private undo(): void {
    if (this.undoStack.length === 0) {
      return;
    }
    this.redoStack.push(this.snapshot());
    const s: string = this.undoStack.pop() as string;
    this.applySnap(s);
    this.canUndo = this.undoStack.length > 0;
    this.canRedo = true;
  }

  private redo(): void {
    if (this.redoStack.length === 0) {
      return;
    }
    this.undoStack.push(this.snapshot());
    const s: string = this.redoStack.pop() as string;
    this.applySnap(s);
    this.canRedo = this.redoStack.length > 0;
    this.canUndo = true;
  }

  private beginResize(i: number, wx: number, wy: number): void {
    this.resizing = true;
    this.resBaseW = this.sw(i);
    this.resBaseH = this.sh(i);
    this.resStartX = wx;
    this.resStartY = wy;
    this.resChanged = false;
  }

  private updateResize(wx: number, wy: number): void {
    if (!this.resizing) {
      return;
    }
    const step: number = this.unit() + this.gap();
    const w: number = this.resBaseW + Math.round((wx - this.resStartX) / step);
    const h: number = this.resBaseH + Math.round((wy - this.resStartY) / step);
    const i: number = this.editIndex();
    if (i < 0) {
      return;
    }
    const cw: number = w < 1 ? 1 : (w > 4 ? 4 : w);
    const ch: number = h < 1 ? 1 : (h > 6 ? 6 : h);
    if (this.sw(i) !== cw || this.sh(i) !== ch) {
      this.resChanged = true;
      const next: string[] = this.sizes.slice();
      next[i] = this.spanCode(cw, ch);
      this.sizes = next;
    }
  }

  private endResize(): void {
    if (!this.resizing) {
      return;
    }
    this.resizing = false;
    if (this.resChanged) {
      this.saveLayout();
      this.pushUndo();
    }
    this.resChanged = false;
  }

  private isCenterHit(px: number, py: number, to: number): boolean {
    const cx: number = this.tx(to) + this.tileW(to) / 2;
    const cy: number = this.ty(to) + this.tileH(to) / 2;
    return Math.abs(px - cx) < this.tileW(to) * 0.30 && Math.abs(py - cy) < this.tileH(to) * 0.30;
  }

  private canGroupId(id: string): boolean {
    if (id.startsWith('g')) {
      return false;
    }
    if (id === 'apps' || id === 'settings') {
      return false;
    }
    return this.targetOf(id).length > 0;
  }

  private createFolder(from: number, to: number): void {
    const idA: string = this.order[from];
    const idB: string = this.order[to];
    if (!this.canGroupId(idA) || !this.canGroupId(idB)) {
      return;
    }
    this.pushUndo();
    const gid: string = 'g' + String(Date.now());
    const g: GroupTile = new GroupTile();
    g.id = gid;
    g.name = '文件夹';
    g.members = [idB, idA];
    g.stack = false;
    g.face = 0;
    const ng: GroupTile[] = this.groups.slice();
    ng.push(g);
    this.groups = ng;
    const ord: string[] = this.order.slice();
    const sz: string[] = this.sizes.slice();
    const lo: number = from < to ? from : to;
    const hi: number = from < to ? to : from;
    ord.splice(hi, 1);
    sz.splice(hi, 1);
    ord.splice(lo, 1);
    sz.splice(lo, 1);
    ord.splice(lo, 0, gid);
    sz.splice(lo, 0, '2x2');
    this.order = ord;
    this.sizes = sz;
    this.saveLayout();
    this.saveGroups();
    this.editId = gid;
  }

  private toggleStack(): void {
    const g: GroupTile | undefined = this.groupOf(this.folderOpenId);
    if (g === undefined) {
      return;
    }
    const ng: GroupTile[] = this.groups.slice();
    for (let i = 0; i < ng.length; i++) {
      if (ng[i].id === g.id) {
        const c: GroupTile = new GroupTile();
        c.id = g.id;
        c.name = g.name;
        c.members = g.members;
        c.stack = !g.stack;
        c.face = 0;
        ng[i] = c;
      }
    }
    this.groups = ng;
    this.saveGroups();
  }

  private dissolveGroup(): void {
    const gid: string = this.folderOpenId;
    const g: GroupTile | undefined = this.groupOf(gid);
    if (g === undefined) {
      return;
    }
    this.pushUndo();
    const ord: string[] = this.order.slice();
    const sz: string[] = this.sizes.slice();
    const i: number = ord.indexOf(gid);
    if (i < 0) {
      this.folderOpenId = '';
      return;
    }
    ord.splice(i, 1);
    sz.splice(i, 1);
    for (let k = 0; k < g.members.length; k++) {
      ord.splice(i + k, 0, g.members[k]);
      sz.splice(i + k, 0, '1x1');
    }
    this.order = ord;
    this.sizes = sz;
    const ng: GroupTile[] = [];
    for (let j = 0; j < this.groups.length; j++) {
      if (this.groups[j].id !== gid) {
        ng.push(this.groups[j]);
      }
    }
    this.groups = ng;
    this.folderOpenId = '';
    this.saveLayout();
    this.saveGroups();
  }

  private saveGroups(): void {
    Store.setStr('start.groups', JSON.stringify(this.groups));
  }

  private groupOf(id: string): GroupTile | undefined {
    for (let i = 0; i < this.groups.length; i++) {
      if (this.groups[i].id === id) {
        return this.groups[i];
      }
    }
    return undefined;
  }

  private kindOf(id: string): string {
    if (id === 'about') {
      return 'info';
    }
    if (id === 'photos') {
      return 'photo';
    }
    if (id === 'dialer') {
      return 'dial';
    }
    if (id === 'clock' || id === 'weather' || id === 'music' || id === 'sms' || id === 'calc' || id === 'mail' ||
      id === 'settings' || id === 'calendar' || id === 'apps' || id === 'files' || id === 'video' || id === 'phone' || id === 'cortana') {
      return id === 'phone' ? 'phone' : id;
    }
    return 'apps';
  }

  private targetOf(id: string): string {
    if (id === 'calc') return 'pages/Calc';
    if (id === 'mail') return 'pages/Mail';
    if (id === 'settings') return 'pages/Settings';
    if (id === 'calendar') return 'pages/Calendar';
    if (id === 'about') return 'pages/About';
    if (id === 'files') return 'pages/Files';
    if (id === 'video') return 'pages/VideoPlayer';
    if (id === 'phone') return 'pages/PhoneBook';
    if (id === 'cortana') return 'pages/Cortana';
    if (id === 'clock') return 'pages/Clock';
    if (id === 'weather') return 'pages/Weather';
    if (id === 'photos') return 'pages/Photos';
    if (id === 'music') return 'pages/Music';
    if (id === 'sms') return 'pages/Messages';
    if (id === 'dialer') return 'pages/Dialer';
    return '';
  }

  private faceMember(id: string): string {
    const g: GroupTile | undefined = this.groupOf(id);
    if (g === undefined || g.members.length === 0) {
      return '';
    }
    const f: number = g.face % g.members.length;
    return g.members[f < 0 ? f + g.members.length : f];
  }

  private flipGroupFace(id: string, dir: number): void {
    const g: GroupTile | undefined = this.groupOf(id);
    if (g === undefined || g.members.length === 0) {
      return;
    }
    const next: number = (g.face + (dir >= 0 ? 1 : g.members.length - 1)) % g.members.length;
    const ng: GroupTile[] = this.groups.slice();
    for (let i = 0; i < ng.length; i++) {
      if (ng[i].id === id) {
        const c: GroupTile = new GroupTile();
        c.id = ng[i].id;
        c.name = ng[i].name;
        c.members = ng[i].members;
        c.stack = ng[i].stack;
        c.face = next;
        ng[i] = c;
      }
    }
    this.groups = ng;
    this.saveGroups();
  }

  private widgetBack(id: string): string {
    if (id === 'w:clock') {
      return this.clockBack();
    }
    if (id === 'w:weather') {
      return this.wxBig();
    }
    try {
      const v: number = batteryInfo.batterySOC;
      if (v >= 0 && v <= 100) {
        return String(v) + '%';
      }
    } catch (e) {
    }
    return '—';
  }

  private tileTitle(id: string): string {
    if (id === 'calc') {
      return '计算器';
    }
    if (id === 'mail') {
      return '邮箱';
    }
    if (id === 'settings') {
      return '设置';
    }
    if (id === 'calendar') {
      return '日历';
    }
    if (id === 'about') {
      return '关于';
    }
    if (id === 'apps') {
      return '应用';
    }
    if (id === 'files') {
      return '文件';
    }
    if (id === 'video') {
      return '视频';
    }
    if (id === 'phone') {
      return '114';
    }
    if (id === 'cortana') {
      return '小娜';
    }
    if (id === 'clock') {
      return '时钟';
    }
    if (id === 'weather') {
      return '天气';
    }
    if (id === 'photos') {
      return '照片';
    }
    if (id === 'music') {
      return '音乐';
    }
    if (id === 'people') {
      return '人脉';
    }
    const g: GroupTile | undefined = this.groupOf(id);
    if (g !== undefined) {
      return g.name;
    }
    if (id.startsWith('w:')) {
      return id === 'w:clock' ? '时钟' : (id === 'w:weather' ? '天气' : '电池');
    }
    return '';
  }

  private editIndex(): number {
    return this.order.indexOf(this.editId);
  }

  private openEdit(id: string): void {
    hilog.info(0x5202, 'WpStart', 'openEdit %{public}s', id);
    this.editId = id;
    this.editOpen = true;
    AppStorage.setOrCreate<boolean>('startEditing', true);
  }

  private closeEdit(): void {
    this.editOpen = false;
    this.editId = '';
    this.dragId = '';
    this.dragX = 0;
    this.dragY = 0;
    this.dragIndex = -1;
    AppStorage.setOrCreate<boolean>('startEditing', false);
  }

  private resizeTile(sz: string): void {
    const i: number = this.editIndex();
    if (i < 0) {
      return;
    }
    this.pushUndo();
    const next: string[] = this.sizes.slice();
    next[i] = sz;
    animateTo({ duration: 260, curve: Curve.EaseInOut }, () => {
      this.sizes = next;
    });
    this.saveLayout();
  }

  private unpinTile(): void {
    const i: number = this.order.indexOf(this.editId);
    if (i < 0) {
      this.closeEdit();
      return;
    }
    this.pushUndo();
    const ord: string[] = this.order.slice();
    const sz: string[] = this.sizes.slice();
    ord.splice(i, 1);
    sz.splice(i, 1);
    animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.order = ord;
      this.sizes = sz;
    });
    this.saveLayout();
    this.closeEdit();
  }

  private beginDrag(id: string, i: number, wx: number, wy: number): void {
    hilog.info(0x5202, 'WpStart', 'beginDrag %{public}s %{public}d', id, i);
    this.dragStartWX = wx;
    this.dragStartWY = wy;
    this.editId = id;
    this.dragId = id;
    this.dragIndex = i;
    this.dragX = 0;
    this.dragY = 0;
    this.dragCX = this.tx(i) + this.tileW(i) / 2;
    this.dragCY = this.ty(i) + this.tileH(i) / 2;
  }

  private dragUpdate(dx: number, dy: number): void {
    this.dragX = dx;
    this.dragY = dy;
  }

  private endDrag(): void {
    hilog.info(0x5202, 'WpStart', 'endDrag %{public}s %{public}f %{public}f', this.dragId, this.dragX, this.dragY);
    if (this.dragId.length === 0) {
      return;
    }
    if (Math.abs(this.dragX) + Math.abs(this.dragY) < 12) {
      this.dragId = '';
      this.dragX = 0;
      this.dragY = 0;
      this.dragIndex = -1;
      return;
    }
    const px: number = this.dragCX + this.dragX;
    const py: number = this.dragCY + this.dragY;
    const to: number = this.dropTarget(px, py);
    const from: number = this.dragIndex;
    this.dragId = '';
    this.dragX = 0;
    this.dragY = 0;
    this.dragIndex = -1;
    if (to >= 0 && to !== from) {
      if (this.isCenterHit(px, py, to) && this.canGroupId(this.order[from]) && this.canGroupId(this.order[to])) {
        this.createFolder(from, to);
      } else {
        this.moveTile(from, to);
      }
    }
  }

  private dropTarget(px: number, py: number): number {
    for (let i = 0; i < this.order.length; i++) {
      if (i === this.dragIndex) {
        continue;
      }
      const x: number = this.tx(i);
      const y: number = this.ty(i);
      if (px >= x && px <= x + this.tileW(i) && py >= y && py <= y + this.tileH(i)) {
        return i;
      }
    }
    let best: number = -1;
    let bestD: number = 1e9;
    for (let i = 0; i < this.order.length; i++) {
      if (i === this.dragIndex) {
        continue;
      }
      const cx: number = this.tx(i) + this.tileW(i) / 2;
      const cy: number = this.ty(i) + this.tileH(i) / 2;
      const d: number = (cx - px) * (cx - px) + (cy - py) * (cy - py);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  private moveTile(from: number, to: number): void {
    hilog.info(0x5202, 'WpStart', 'moveTile %{public}d %{public}d', from, to);
    if (from < 0 || to < 0 || from === to || from >= this.order.length || to >= this.order.length) {
      return;
    }
    this.pushUndo();
    const ord: string[] = this.order.slice();
    const sz: string[] = this.sizes.slice();
    const id: string = ord[from];
    const s: string = sz[from];
    ord.splice(from, 1);
    sz.splice(from, 1);
    ord.splice(to, 0, id);
    sz.splice(to, 0, s);
    animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.order = ord;
      this.sizes = sz;
    });
    this.saveLayout();
    this.editId = id;
  }

  private isStackGroup(id: string): boolean {
    const g: GroupTile | undefined = this.groupOf(id);
    return g !== undefined && g.stack;
  }

  private folderMembers(): string[] {
    const g: GroupTile | undefined = this.groupOf(this.folderOpenId);
    return g === undefined ? [] : g.members;
  }

  @Builder GroupFace(id: string, i: number) {
    if (this.isStackGroup(id)) {
      WpTile({
        title: this.tileTitle(this.faceMember(id)),
        accent: this.tileAccent(id),
        kind: this.kindOf(this.faceMember(id)),
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: this.targetOf(this.faceMember(id)),
        flipTick: this.tick,
        stackMode: true,
        onStackFlip: (dir: number) => {
          this.flipGroupFace(id, dir);
        },
        onLong: () => {
          this.openEdit(id);
        }
      })
    } else {
      WpTile({
        title: this.tileTitle(id),
        subtitle: String(this.folderMembersOf(id).length) + ' 个应用',
        accent: this.tileAccent(id),
        kind: 'folder',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        flipTick: this.tick,
        onTap: () => {
          this.folderOpenId = id;
        },
        onLong: () => {
          this.openEdit(id);
        }
      })
    }
  }

  private folderMembersOf(id: string): string[] {
    const g: GroupTile | undefined = this.groupOf(id);
    return g === undefined ? [] : g.members;
  }

  @Builder TileFace(id: string, i: number) {
    if (id.startsWith('g')) {
      this.GroupFace(id, i)
    } else if (id === 'calc') {
      WpTile({
        title: '计算器',
        subtitle: '标准 · 科学 · 程序员 · 单位 · 日期',
        accent: this.tileAccent(id),
        kind: 'calc',
        tileFill: true,
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/Calc',
        backBig: this.calcLastVal,
        backTitle: '上次结果',
        backSub: this.calcLastExpr,
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: this.calcLastVal.length > 0 ? LIVE_PERIOD : 0,
        flipPhase: 0,
        onLong: () => {
          this.openEdit('calc');
        }
      })
    } else if (id === 'mail') {
      WpTile({
        title: '邮箱',
        subtitle: this.unread >= 0 ? '收件箱 · ' + this.unread + ' 封未读' : 'IMAP · SMTP',
        accent: this.tileAccent(id),
        kind: 'mail',
        tileFill: true,
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/Mail',
        backBig: String(this.unread),
        backTitle: '封未读',
        backSub: '收件箱',
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: this.unread >= 0 ? LIVE_PERIOD : 0,
        flipPhase: 4,
        onLong: () => {
          this.openEdit('mail');
        }
      })
    } else if (id === 'settings') {
      WpTile({
        title: '设置',
        accent: this.tileAccent(id),
        kind: 'settings',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/Settings',
        flipTick: this.tick,
        onLong: () => {
          this.openEdit('settings');
        }
      })
    } else if (id === 'calendar') {
      WpTile({
        title: '日历',
        accent: this.tileAccent(id),
        kind: 'calendar',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/Calendar',
        backBig: this.dayNum,
        backTitle: this.weekday,
        backSub: this.monthStr,
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: LIVE_PERIOD,
        flipPhase: 1,
        onLong: () => {
          this.openEdit('calendar');
        }
      })
    } else if (id === 'about') {
      WpTile({
        title: '关于',
        accent: this.tileAccent(id),
        kind: 'info',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/About',
        backBig: '0.2.0',
        backTitle: '当前版本',
        backSub: '',
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: LIVE_PERIOD,
        flipPhase: 9,
        onLong: () => {
          this.openEdit('about');
        }
      })
    } else if (id === 'apps') {
      WpTile({
        title: '应用',
        accent: this.tileAccent(id),
        kind: 'apps',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        flipTick: this.tick,
        onTap: () => {
          this.onOpenApps();
        },
        onLong: () => {
          this.openEdit('apps');
        }
      })
    } else if (id === 'files') {
      WpTile({
        title: '文件',
        accent: this.tileAccent(id),
        kind: 'files',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/Files',
        flipTick: this.tick,
        onLong: () => {
          this.openEdit('files');
        }
      })
    } else if (id === 'video') {
      WpTile({
        title: '视频',
        accent: this.tileAccent(id),
        kind: 'video',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/VideoPlayer',
        backBig: String(this.videoCount),
        backTitle: '最近视频',
        backSub: '',
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: this.videoCount > 0 ? LIVE_PERIOD : 0,
        flipPhase: 3,
        onLong: () => {
          this.openEdit('video');
        }
      })
    } else if (id === 'phone') {
      WpTile({
        title: '114',
        accent: this.tileAccent(id),
        kind: 'phone',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/PhoneBook',
        flipTick: this.tick,
        onLong: () => {
          this.openEdit('phone');
        }
      })
    } else if (id === 'w:clock' || id === 'w:weather' || id === 'w:battery') {
      WpTile({
        title: this.tileTitle(id),
        accent: this.tileAccent(id),
        kind: id === 'w:clock' ? 'clock' : (id === 'w:weather' ? 'weather' : 'info'),
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        flipTick: this.tick,
        backBig: this.widgetBack(id),
        backTitle: '小组件',
        backSub: '',
        bigSize: this.bigFont(id, this.sizes[i]),
        flipPeriod: LIVE_PERIOD,
        flipPhase: 2,
        onLong: () => {
          this.openEdit(id);
        }
      })
    } else if (id === 'clock' || id === 'weather' || id === 'photos' || id === 'music' || id === 'sms' || id === 'dialer' || id === 'people') {
      WpTile({
        title: this.tileTitle(id),
        accent: this.tileAccent(id),
        kind: this.newKind(id),
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: this.newTarget(id),
        backBig: id === 'clock' ? this.clockBack() : (id === 'weather' ? this.wxBig() : ''),
        backTitle: id === 'clock' ? '现在时间' : (id === 'weather' ? this.wxTitle() : ''),
        backSub: '',
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: (id === 'clock' || (id === 'weather' && this.wxBig().length > 0)) ? LIVE_PERIOD : 0,
        flipPhase: id === 'clock' ? 5 : 8,
        onLong: () => {
          this.openEdit(id);
        }
      })
    } else {
      WpTile({
        title: '小娜',
        accent: this.tileAccent(id),
        kind: 'cortana',
        large: this.isWide(i),
        small: this.isSmall(i),
        iconSize: this.unit() * this.iconK(id, this.sizes[i]),
        target: 'pages/Cortana',
        backBig: this.greet,
        backTitle: '小娜',
        backSub: '',
        bigSize: this.bigFont(id, this.sizes[i]),
        flipTick: this.tick,
        flipPeriod: LIVE_PERIOD,
        flipPhase: 7,
        onLong: () => {
          this.openEdit('cortana');
        }
      })
    }
  }

  @Builder SizeOption(label: string, sz: string) {
    Column() {
      Row() {
      }
      .width(this.unit() * (sz === '1x1' ? 0.30 : (sz === '2x2' ? 0.50 : 0.80)))
      .height(this.unit() * (sz === '1x1' ? 0.30 : (sz === '2x2' ? 0.50 : 0.40)))
      .backgroundColor(this.sizes[this.editIndex()] === sz ? this.accent : '#333333')
      .border({ width: 2, color: this.sizes[this.editIndex()] === sz ? '#FFFFFF' : '#555555' })

      Text(label)
        .fontSize(this.winW * 0.0300)
        .fontColor(this.sizes[this.editIndex()] === sz ? WP_TEXT : WP_SUB)
        .margin({ top: this.winW * 0.0120 })
    }
    .width(this.unit() * 1.12)
    .height(this.unit() * 1.05)
    .justifyContent(FlexAlign.Center)
    .border({ width: 1, color: this.sizes[this.editIndex()] === sz ? WP_ACCENT : '#333333' })
    .backgroundColor('#202020')
    .onClick(() => {
      this.resizeTile(sz);
    })
  }

  @Builder TintChip(c: string) {
    Stack({ alignContent: Alignment.Center }) {
      if (this.tintOf(this.editId) === c) {
        Text('✓')
          .fontSize(this.winW * 0.0240)
          .fontColor('#FFFFFF')
      }
    }
    .width(this.winW * 0.0560)
    .height(this.winW * 0.0560)
    .borderRadius(this.winW * 0.0280)
    .backgroundColor(c)
    .border({ width: this.tintOf(this.editId) === c ? 2 : 0, color: '#FFFFFF' })
    .margin({ right: this.winW * 0.0120, top: this.winW * 0.0100 })
    .onClick(() => {
      this.setTint(c);
    })
  }

  private clockBack(): string {
    const d: Date = new Date();
    const h: number = d.getHours();
    const m: number = d.getMinutes();
    return (h < 10 ? '0' + h : String(h)) + ':' + (m < 10 ? '0' + m : String(m));
  }

  private wxBig(): string {
    const b: string = Store.getStr('weather.brief', '');
    const p: string[] = b.split('|');
    if (p.length < 3) {
      return '';
    }
    return p[1] + '°';
  }

  private wxTitle(): string {
    const b: string = Store.getStr('weather.brief', '');
    const p: string[] = b.split('|');
    if (p.length < 3) {
      return '';
    }
    return p[0] + ' ' + p[2];
  }

  @Builder EditSheet() {
    Column() {
      Row() {
        Text(this.tileTitle(this.editId))
          .fontSize(this.winW * 0.0420)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
        Blank()
        Text('完成')
          .fontSize(this.winW * 0.0320)
          .fontColor(WP_ACCENT)
          .padding({ left: this.winW * 0.0200 })
          .onClick(() => {
            this.closeEdit();
          })
      }
      .width('100%')

      Row({ space: this.winW * 0.0300 }) {
        Text('撤销')
          .fontSize(this.winW * 0.0260)
          .fontColor(this.canUndo ? WP_ACCENT : WP_DIM)
          .onClick(() => {
            this.undo();
          })
        Text('重做')
          .fontSize(this.winW * 0.0260)
          .fontColor(this.canRedo ? WP_ACCENT : WP_DIM)
          .onClick(() => {
            this.redo();
          })
        Text('拖右下角改大小')
          .fontSize(this.winW * 0.0240)
          .fontColor(WP_DIM)
      }
      .width('100%')
      .margin({ top: this.winW * 0.0060 })

      Text('点大小调整 · 按住磁贴拖到别处换位置')
        .fontSize(this.winW * 0.0250)
        .fontColor(WP_SUB)
        .margin({ top: this.winW * 0.0040 })

      Row({ space: this.winW * 0.0200 }) {
        this.SizeOption('小', '1x1')
        this.SizeOption('中', '2x2')
        this.SizeOption('宽', '4x2')
      }
      .margin({ top: this.winW * 0.0180 })

      Row({ space: this.winW * 0.0120 }) {
        Text('磁贴颜色')
          .fontSize(this.winW * 0.0260)
          .fontColor(WP_SUB)
        Text('跟随全局')
          .fontSize(this.winW * 0.0260)
          .fontColor(this.tintOf(this.editId).length === 0 ? WP_ACCENT : WP_SUB)
          .onClick(() => {
            this.setTint('');
          })
      }
      .margin({ top: this.winW * 0.0140 })

      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.pal, (c: string) => {
          this.TintChip(c)
        }, (c: string) => c)
      }
      .width('100%')

      Text('取消固定')
        .fontSize(this.winW * 0.0300)
        .fontColor('#FF8A8A')
        .padding({ top: this.winW * 0.0100 })
        .onClick(() => {
          this.unpinTile();
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: this.winW * 0.0300,
      right: this.winW * 0.0300,
      top: this.winW * 0.0240,
      bottom: this.winW * 0.0200
    })
    .backgroundColor('#1C1C1C')
  }

  @Builder ResizeHandle(i: number) {
    Stack({ alignContent: Alignment.Center }) {
      Row() {
      }
      .width(this.winW * 0.0350)
      .height(this.winW * 0.0350)
      .backgroundColor('#FFFFFF')
    }
    .width(this.winW * 0.0750)
    .height(this.winW * 0.0750)
    .backgroundColor(this.accent)
    .border({ width: 1, color: '#FFFFFF' })
    .position({ x: this.tileW(i) - this.winW * 0.0750, y: this.tileH(i) - this.winW * 0.0750 })
    .onTouch((event: TouchEvent) => {
      if (event.touches.length === 0) {
        return;
      }
      const wx: number = event.touches[0].windowX;
      const wy: number = event.touches[0].windowY;
      if (event.type === TouchType.Down) {
        this.beginResize(i, wx, wy);
      } else if (event.type === TouchType.Move) {
        this.updateResize(wx, wy);
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.endResize();
      }
    })
  }

  @Builder FolderPanel() {
    Column() {
      Row() {
        Text(this.tileTitle(this.folderOpenId))
          .fontSize(this.winW * 0.0400)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
        Blank()
        Text('完成')
          .fontSize(this.winW * 0.0320)
          .fontColor(WP_ACCENT)
          .onClick(() => {
            this.folderOpenId = '';
          })
      }
      .width('100%')

      Row({ space: this.winW * 0.0300 }) {
        Text(this.isStackGroup(this.folderOpenId) ? '改为文件夹' : '改为聚合磁贴')
          .fontSize(this.winW * 0.0280)
          .fontColor(WP_ACCENT)
          .onClick(() => {
            this.toggleStack();
          })
        Text('解散')
          .fontSize(this.winW * 0.0280)
          .fontColor('#FF8A8A')
          .onClick(() => {
            this.dissolveGroup();
          })
      }
      .width('100%')
      .margin({ top: this.winW * 0.0150 })

      Grid() {
        ForEach(this.folderMembers(), (m: string) => {
          GridItem() {
            Column() {
              WpIcon({ kind: this.kindOf(m), iconSize: 34 })
              Text(this.tileTitle(m))
                .fontSize(this.winW * 0.0260)
                .fontColor(WP_TEXT)
                .margin({ top: 6 })
            }
            .width('100%')
            .height(this.winW * 0.2400)
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#1F1F1F')
            .onClick(() => {
              this.folderOpenId = '';
              router.pushUrl({ url: this.targetOf(m) });
            })
          }
        }, (m: string) => m)
      }
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(2)
      .rowsGap(2)
      .width('100%')
      .layoutWeight(1)
      .margin({ top: this.winW * 0.0200 })
    }
    .width('100%')
    .height('100%')
    .padding(this.winW * 0.0300)
    .backgroundColor('#0F0F0F')
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.bgPath.length > 0) {
        Image('file://' + this.bgPath)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .opacity(this.bgOpacity)
      }
      Scroll() {
        Stack({ alignContent: Alignment.TopStart }) {
          ForEach(this.order, (id: string, i: number) => {
            Stack({ alignContent: Alignment.TopStart }) {
              this.TileFace(id, i)
              if (this.editOpen && this.editId === id) {
                this.ResizeHandle(i)
              }
            }
            .width(this.tileW(i))
            .height(this.tileH(i))
            .position({ x: this.tx(i), y: this.ty(i) })
            .translate({ x: this.dragId === id ? this.dragX : 0, y: this.dragId === id ? this.dragY : 0 })
            .scale({ x: i <= this.waveCut ? 0.82 : (this.dragId === id ? 1.05 : 1), y: i <= this.waveCut ? 0.82 : (this.dragId === id ? 1.05 : 1) })
            .opacity(i <= this.waveCut ? 0.08 : (this.dragId === id ? 0.92 : 1))
            .zIndex(this.dragId === id ? 30 : 1)
            .animation({ duration: this.dragId === id ? 0 : 260, curve: Curve.EaseInOut })
            .onTouch((event: TouchEvent) => {
              if (!this.editOpen || this.resizing || event.touches.length === 0) {
                return;
              }
              const wx: number = event.touches[0].windowX;
              const wy: number = event.touches[0].windowY;
              if (event.type === TouchType.Down) {
                this.beginDrag(id, i, wx, wy);
              } else if (event.type === TouchType.Move) {
                if (this.dragId === id) {
                  this.dragUpdate(wx - this.dragStartWX, wy - this.dragStartWY);
                }
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.endDrag();
              }
            })
          }, (id: string, i: number) => id + '#' + String(i) + '#' + String(this.sizes[i]))
        }
        .width('100%')
        .height(this.gridH())
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .enableScrollInteraction(!this.editOpen)

      if (this.editOpen) {
        this.EditSheet()
      }

      if (this.folderOpenId.length > 0) {
        this.FolderPanel()
      }
    }
    .width('100%')
    .height('100%')
  }
}

@Entry
@Component
struct Start {
  @State index: number = 0;
  @State botInset: number = 0;

  aboutToAppear(): void {
    registerCalcFonts();
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
  }

  onPageShow(): void {
    AppStorage.setOrCreate<boolean>('startActive', true);
    AppStorage.setOrCreate<number>('startEpoch', Date.now());
  }

  onPageHide(): void {
    AppStorage.setOrCreate<boolean>('startActive', false);
  }

  onBackPress(): boolean {
    if (this.index === 1) {
      this.index = 0;
      return true;
    }
    return false;
  }

  build() {
    Column() {
      WpStatusBar()
      Swiper() {
        StartView({
          onOpenApps: () => {
            this.index = 1;
          }
        })
        AppListView()
      }
      .index(this.index)
      .loop(false)
      .indicator(false)
      .duration(220)
      .onChange((i: number) => {
        this.index = i;
      })
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
