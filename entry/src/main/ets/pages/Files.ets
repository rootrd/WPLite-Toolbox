import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { WpIcon } from '../wp/components/WpIcon';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMIBOLD } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';

class FsEntry {
  name: string;
  path: string;
  isDir: boolean;
  size: number;
  mtime: number;

  constructor(name: string, path: string, isDir: boolean, size: number, mtime: number) {
    this.name = name;
    this.path = path;
    this.isDir = isDir;
    this.size = size;
    this.mtime = mtime;
  }
}

@Entry
@Component
struct FilesPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State root: string = '';
  @State dir: string = '';
  @State rel: string = '/';
  @State entries: FsEntry[] = [];
  @State usedText: string = '';
  @State editMode: boolean = false;
  @State showNew: boolean = false;
  @State newName: string = '';
  @State showPv: boolean = false;
  @State pvTitle: string = '';
  @State pvText: string = '';
  @State pvIsImage: boolean = false;
  @State pvInfo: string = '';
  @State pvPixel: image.PixelMap | undefined = undefined;

  aboutToAppear(): void {
    registerCalcFonts();
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      this.root = ctx.filesDir;
      this.dir = this.root;
      this.rel = '/';
      this.refresh();
    } catch (err) {
      promptAction.showToast({ message: '无法访问应用目录' });
    }
  }

  private human(n: number): string {
    if (n < 1024) {
      return n + ' B';
    }
    if (n < 1024 * 1024) {
      return (n / 1024).toFixed(1) + ' KB';
    }
    if (n < 1024 * 1024 * 1024) {
      return (n / 1024 / 1024).toFixed(1) + ' MB';
    }
    return (n / 1024 / 1024 / 1024).toFixed(2) + ' GB';
  }

  private dateOf(sec: number): string {
    if (sec <= 0) {
      return '';
    }
    const d: Date = new Date(sec * 1000);
    const m: string = d.getMonth() + 1 < 10 ? '0' + (d.getMonth() + 1) : String(d.getMonth() + 1);
    const day: string = d.getDate() < 10 ? '0' + d.getDate() : String(d.getDate());
    const hh: string = d.getHours() < 10 ? '0' + d.getHours() : String(d.getHours());
    const mm: string = d.getMinutes() < 10 ? '0' + d.getMinutes() : String(d.getMinutes());
    return m + '-' + day + ' ' + hh + ':' + mm;
  }

  private dirSize(path: string, depth: number): number {
    if (depth > 6) {
      return 0;
    }
    let total: number = 0;
    try {
      const names: string[] = fs.listFileSync(path);
      for (let i = 0; i < names.length; i++) {
        const p: string = path + '/' + names[i];
        try {
          const st: fs.Stat = fs.statSync(p);
          if (st.isDirectory()) {
            total = total + this.dirSize(p, depth + 1);
          } else {
            total = total + st.size;
          }
        } catch (e) {
        }
      }
    } catch (e) {
    }
    return total;
  }

  private refresh(): void {
    const out: FsEntry[] = [];
    try {
      const names: string[] = fs.listFileSync(this.dir);
      for (let i = 0; i < names.length; i++) {
        const p: string = this.dir + '/' + names[i];
        try {
          const st: fs.Stat = fs.statSync(p);
          out.push(new FsEntry(names[i], p, st.isDirectory(), st.isDirectory() ? 0 : st.size, st.mtime));
        } catch (e) {
        }
      }
    } catch (e) {
    }
    out.sort((a: FsEntry, b: FsEntry) => {
      if (a.isDir !== b.isDir) {
        return a.isDir ? -1 : 1;
      }
      return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1;
    });
    this.entries = out;
    this.usedText = this.entries.length + ' 项 · 共 ' + this.human(this.dirSize(this.root, 0));
  }

  private enter(e: FsEntry): void {
    if (e.isDir) {
      this.dir = e.path;
      this.rel = e.path === this.root ? '/' : e.path.substring(this.root.length + 1);
      this.refresh();
    } else {
      this.openPreview(e);
    }
  }

  private up(): void {
    if (this.dir === this.root) {
      return;
    }
    const idx: number = this.dir.lastIndexOf('/');
    const parent: string = idx > 0 ? this.dir.substring(0, idx) : this.root;
    this.dir = parent.length < this.root.length ? this.root : parent;
    this.rel = this.dir === this.root ? '/' : this.dir.substring(this.root.length + 1);
    this.refresh();
  }

  private openPreview(e: FsEntry): void {
    this.pvTitle = e.name;
    this.pvInfo = this.human(e.size) + ' · ' + this.dateOf(e.mtime);
    this.pvIsImage = false;
    this.pvText = '';
    this.pvPixel = undefined;
    const lower: string = e.name.toLowerCase();
    const isImg: boolean = lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg') ||
      lower.endsWith('.webp') || lower.endsWith('.bmp') || lower.endsWith('.gif');
    if (isImg) {
      try {
        const src: image.ImageSource = image.createImageSource(e.path);
        const pm: image.PixelMap = src.createPixelMapSync();
        this.pvPixel = pm;
        this.pvIsImage = true;
        this.pvInfo = this.pvInfo + ' · ' + pm.getImageInfoSync().size.width + 'x' + pm.getImageInfoSync().size.height;
      } catch (err) {
        this.pvText = '图片解码失败：' + (err as Error).message;
      }
    } else {
      const isText: boolean = lower.endsWith('.txt') || lower.endsWith('.md') || lower.endsWith('.json') ||
        lower.endsWith('.log') || lower.endsWith('.csv') || lower.endsWith('.xml') || lower.endsWith('.ini');
      if (isText) {
        try {
          this.pvText = this.readHead(e.path, e.size);
        } catch (err) {
          this.pvText = '读取失败：' + (err as Error).message;
        }
      } else {
        this.pvText = '此类型（' + this.extOf(e.name) + '）不支持内置预览。\n可长按列表项查看操作，或点右下「复制路径」。';
      }
    }
    this.showPv = true;
  }

  private readHead(path: string, size: number): string {
    const max: number = 96 * 1024;
    const want: number = size > max ? max : size;
    if (want <= 0) {
      return '（空文件）';
    }
    const f: fs.File = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      const buf: ArrayBuffer = new ArrayBuffer(want);
      const n: number = fs.readSync(f.fd, buf);
      const dec: util.TextDecoder = util.TextDecoder.create('utf-8');
      const txt: string = dec.decodeToString(new Uint8Array(buf.slice(0, n)));
      return size > max ? txt + '\n\n…（只显示前 96 KB，全文 ' + this.human(size) + '）' : txt;
    } finally {
      fs.closeSync(f);
    }
  }

  private extOf(name: string): string {
    const i: number = name.lastIndexOf('.');
    return i >= 0 ? name.substring(i).toLowerCase() : '无扩展名';
  }

  private copyPath(): void {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.dir);
      pasteboard.getSystemPasteboard().setDataSync(data);
      promptAction.showToast({ message: '路径已复制' });
    } catch (err) {
      promptAction.showToast({ message: '复制失败' });
    }
  }

  private mkdir(): void {
    const name: string = this.newName.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入文件夹名' });
      return;
    }
    const bad: string = name.replace(/[\\/:*?"<>|]/g, '');
    if (bad !== name) {
      promptAction.showToast({ message: '名称含非法字符' });
      return;
    }
    const p: string = this.dir + '/' + name;
    try {
      fs.mkdirSync(p);
      this.showNew = false;
      this.newName = '';
      this.refresh();
      promptAction.showToast({ message: '已创建' });
    } catch (err) {
      promptAction.showToast({ message: '创建失败：' + (err as Error).message });
    }
  }

  private removeAll(path: string): void {
    let st: fs.Stat | undefined = undefined;
    try {
      st = fs.statSync(path);
    } catch (e) {
      return;
    }
    if (st.isDirectory()) {
      const names: string[] = fs.listFileSync(path);
      for (let i = 0; i < names.length; i++) {
        this.removeAll(path + '/' + names[i]);
      }
      fs.rmdirSync(path);
    } else {
      fs.unlinkSync(path);
    }
  }

  private askDelete(e: FsEntry): void {
    AlertDialog.show({
      title: '删除',
      message: (e.isDir ? '文件夹「' : '文件「') + e.name + '」及其内容将被永久删除。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: '#FF6B6B',
        action: () => {
          try {
            this.removeAll(e.path);
            this.refresh();
            promptAction.showToast({ message: '已删除' });
          } catch (err) {
            promptAction.showToast({ message: '删除失败：' + (err as Error).message });
          }
        }
      }
    });
  }

  private async doImport(): Promise<void> {
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const p: picker.DocumentViewPicker = new picker.DocumentViewPicker(ctx);
      const opt: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      opt.maxSelectNumber = 3;
      const uris: string[] = await p.select(opt);
      let ok: number = 0;
      for (let i = 0; i < uris.length; i++) {
        const uri: string = uris[i];
        let name: string = uri.substring(uri.lastIndexOf('/') + 1);
        name = decodeURIComponent(name);
        if (name.length === 0) {
          name = 'import_' + Date.now();
        }
        let dest: string = this.dir + '/' + name;
        let n: number = 1;
        while (fs.accessSync(dest)) {
          dest = this.dir + '/' + this.baseNoExt(name) + '_' + n + this.extWithDot(name);
          n = n + 1;
        }
        const f: fs.File = fs.openSync(uri, fs.OpenMode.READ_ONLY);
        fs.copyFileSync(f.fd, dest);
        fs.closeSync(f);
        ok = ok + 1;
      }
      this.refresh();
      promptAction.showToast({ message: ok > 0 ? '已导入 ' + ok + ' 个文件' : '未选择文件' });
    } catch (err) {
      promptAction.showToast({ message: '导入失败：' + (err as Error).message });
    }
  }

  private baseNoExt(name: string): string {
    const i: number = name.lastIndexOf('.');
    return i > 0 ? name.substring(0, i) : name;
  }

  private extWithDot(name: string): string {
    const i: number = name.lastIndexOf('.');
    return i > 0 ? name.substring(i) : '';
  }

  @Builder Toolbar() {
    Row() {
      Text('＋ 新建文件夹')
        .fontSize(this.winW * 0.0290)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .padding({ left: this.winW * 0.0260, right: this.winW * 0.0260, top: this.winW * 0.0150, bottom: this.winW * 0.0150 })
        .border({ width: 1, color: '#3A3A3A' })
        .margin({ right: this.winW * 0.0200 })
        .onClick(() => {
          this.newName = '';
          this.showNew = true;
        })
      Text('⤓ 导入文件')
        .fontSize(this.winW * 0.0290)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .padding({ left: this.winW * 0.0260, right: this.winW * 0.0260, top: this.winW * 0.0150, bottom: this.winW * 0.0150 })
        .border({ width: 1, color: '#3A3A3A' })
        .onClick(() => {
          this.doImport();
        })
      Blank()
      Text(this.editMode ? '完成' : '编辑')
        .fontSize(this.winW * 0.0290)
        .fontFamily(UI_FONT)
        .fontColor(this.editMode ? WP_ACCENT : WP_SUB)
        .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0150, bottom: this.winW * 0.0150 })
        .onClick(() => {
          this.editMode = !this.editMode;
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, bottom: this.winW * 0.0220 })
  }

  @Builder Crumb() {
    Row() {
      Text(this.rel === '/' ? '应用目录' : this.rel)
        .fontSize(this.winW * 0.0300)
        .fontFamily(UI_FONT)
        .fontColor(WP_SUB)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.usedText)
        .fontSize(this.winW * 0.0260)
        .fontFamily(UI_FONT)
        .fontColor(WP_DIM)
    }
    .width('100%')
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, bottom: this.winW * 0.0120 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder Row_(e: FsEntry) {
    Row({ space: this.winW * 0.0300 }) {
      Stack({ alignContent: Alignment.Center }) {
        WpIcon({ kind: e.isDir ? 'files' : 'file', iconSize: this.winW * 0.0620 })
      }
      .width(this.winW * 0.0950)
      .height(this.winW * 0.0950)
      .backgroundColor(e.isDir ? '#243447' : '#242424')
      .borderRadius(2)

      Column() {
        Text(e.name)
          .fontSize(this.winW * 0.0310)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(e.isDir ? '文件夹 · ' + this.dateOf(e.mtime) : this.human(e.size) + ' · ' + this.dateOf(e.mtime))
          .fontSize(this.winW * 0.0250)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
          .width('100%')
          .margin({ top: this.winW * 0.0060 })
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.editMode) {
        Text('删除')
          .fontSize(this.winW * 0.0270)
          .fontFamily(UI_FONT)
          .fontColor('#FF6B6B')
          .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0120, bottom: this.winW * 0.0120 })
          .onClick(() => {
            this.askDelete(e);
          })
      } else {
        Text('\u203A')
          .fontSize(this.winW * 0.0400)
          .fontColor(WP_DIM)
      }
    }
    .width('100%')
    .height(this.winW * 0.1500)
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      if (!this.editMode) {
        this.enter(e);
      }
    })
  }

  @Builder NewSheet() {
    Stack({ alignContent: Alignment.Center }) {
      Column({ space: this.winW * 0.0200 }) {
        Text('新建文件夹')
          .fontSize(this.winW * 0.0400)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
          .width('100%')
        Text(this.rel === '/' ? '应用目录' : this.rel)
          .fontSize(this.winW * 0.0260)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
          .width('100%')
        TextInput({ placeholder: '文件夹名称', text: this.newName })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#2B2B2B')
          .height(this.winW * 0.1100)
          .onChange((v: string) => {
            this.newName = v;
          })
        Row() {
          Blank()
          Text('取消')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor('#CCCCCC')
            .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .onClick(() => {
              this.showNew = false;
            })
          Text('创建')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor('#FFFFFF')
            .backgroundColor(WP_ACCENT)
            .padding({ left: this.winW * 0.0550, right: this.winW * 0.0550, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .margin({ left: this.winW * 0.0200 })
            .onClick(() => {
              this.mkdir();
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

  @Builder Preview() {
    Column() {
      Row() {
        Column() {
          Text(this.pvTitle)
            .fontSize(this.winW * 0.0330)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor(WP_TEXT)
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.pvInfo)
            .fontSize(this.winW * 0.0250)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .width('100%')
            .margin({ top: this.winW * 0.0080 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text('关闭')
          .fontSize(this.winW * 0.0290)
          .fontFamily(UI_FONT)
          .fontColor(WP_ACCENT)
          .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0150, bottom: this.winW * 0.0150 })
          .onClick(() => {
            this.showPv = false;
          })
      }
      .width('100%')
      .padding(this.winW * 0.0400)
      .alignItems(VerticalAlign.Center)

      Scroll() {
        Column() {
          if (this.pvIsImage && this.pvPixel !== undefined) {
            Image(this.pvPixel as image.PixelMap)
              .objectFit(ImageFit.Contain)
              .width('100%')
          } else {
            Text(this.pvText)
              .fontSize(this.winW * 0.0270)
              .fontFamily('monospace')
              .fontColor(WP_TEXT)
              .width('100%')
              .copyOption(CopyOptions.LocalDevice)
          }
        }
        .width('100%')
        .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, bottom: this.winW * 0.0600 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FF000000')
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        WpHeader({
          title: '文件管理器',
          rightIcon: '⧉',
          rightAction: () => {
            this.copyPath();
          }
        })

        this.Toolbar()
        this.Crumb()

        if (this.entries.length === 0) {
          Column() {
            WpIcon({ kind: 'files', iconSize: this.winW * 0.16 })
              .margin({ bottom: this.winW * 0.0500 })
            Text('这个目录是空的')
              .fontSize(this.winW * 0.0330)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
            Text('点「导入文件」把手机里的文件复制进来')
              .fontSize(this.winW * 0.0270)
              .fontFamily(UI_FONT)
              .fontColor(WP_DIM)
              .margin({ top: this.winW * 0.0150 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.entries, (e: FsEntry) => {
              ListItem() {
                Column() {
                  this.Row_(e)
                  Column()
                    .width('100%')
                    .height(1)
                    .backgroundColor('#1A1A1A')
                    .margin({ left: this.winW * 0.1200 })
                }
              }
            }, (e: FsEntry) => e.path)
          }
          .layoutWeight(1)
          .width('100%')
          .scrollBar(BarState.Off)
        }

        Row() {
          if (this.dir !== this.root) {
            Text('\u2190 上一级')
              .fontSize(this.winW * 0.0280)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
              .padding({ top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
              .onClick(() => {
                this.up();
              })
          }
          Blank()
          Text('应用沙箱目录，卸载应用即清除')
            .fontSize(this.winW * 0.0240)
            .fontFamily(UI_FONT)
            .fontColor(WP_DIM)
        }
        .width('100%')
        .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, bottom: this.winW * 0.0200 })
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .height('100%')

      if (this.showNew) {
        this.NewSheet()
      }
      if (this.showPv) {
        this.Preview()
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
