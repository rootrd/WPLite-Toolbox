import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { WpIcon } from '../wp/components/WpIcon';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMIBOLD } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class VidItem {
  name: string;
  path: string;
  size: number;

  constructor(name: string, path: string, size: number) {
    this.name = name;
    this.path = path;
    this.size = size;
  }
}

@Entry
@Component
struct VideoPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State src: string = '';
  @State title: string = '';
  @State loop: boolean = false;
  @State recent: VidItem[] = [];
  @State status: string = '未选择文件';
  @State showUrl: boolean = false;
  @State urlText: string = '';
  private ctl: VideoController = new VideoController();

  aboutToAppear(): void {
    registerCalcFonts();
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    Store.init(getContext(this) as common.Context);
    this.loadRecent();
  }

  private loadRecent(): void {
    const raw: string = Store.getStr('video.recent', '');
    if (raw.length === 0) {
      this.recent = [];
      return;
    }
    try {
      const arr: VidItem[] = JSON.parse(raw) as VidItem[];
      const out: VidItem[] = [];
      for (let i = 0; i < arr.length; i++) {
        const it: VidItem = arr[i];
        if (typeof it === 'object' && typeof it.path === 'string') {
          out.push(new VidItem(typeof it.name === 'string' ? it.name : '视频', it.path, typeof it.size === 'number' ? it.size : 0));
        }
      }
      this.recent = out;
    } catch (err) {
      this.recent = [];
    }
  }

  private saveRecent(): void {
    Store.setStr('video.recent', JSON.stringify(this.recent));
  }

  private human(n: number): string {
    if (n < 0) {
      return '网络地址';
    }
    if (n < 1024) {
      return n + ' B';
    }
    if (n < 1024 * 1024) {
      return (n / 1024).toFixed(0) + ' KB';
    }
    if (n < 1024 * 1024 * 1024) {
      return (n / 1024 / 1024).toFixed(1) + ' MB';
    }
    return (n / 1024 / 1024 / 1024).toFixed(2) + ' GB';
  }

  private play(item: VidItem): void {
    this.title = item.name;
    this.src = item.path;
    this.status = '正在播放';
    const next: VidItem[] = [];
    next.push(item);
    for (let i = 0; i < this.recent.length; i++) {
      if (this.recent[i].path !== item.path && next.length < 8) {
        next.push(this.recent[i]);
      }
    }
    this.recent = next;
    this.saveRecent();
  }

  private async pick(): Promise<void> {
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const p: picker.DocumentViewPicker = new picker.DocumentViewPicker(ctx);
      const opt: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      opt.maxSelectNumber = 1;
      opt.fileSuffixFilters = ['视频|.mp4,.mkv,.webm,.mov,.m4v,.3gp,.ts'];
      const uris: string[] = await p.select(opt);
      if (uris.length === 0) {
        return;
      }
      const uri: string = uris[0];
      let name: string = decodeURIComponent(uri.substring(uri.lastIndexOf('/') + 1));
      if (name.length === 0) {
        name = '视频_' + Date.now();
      }
      const dir: string = ctx.filesDir + '/video';
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir);
      }
      const dest: string = dir + '/' + name;
      const f: fs.File = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      fs.copyFileSync(f.fd, dest);
      fs.closeSync(f);
      let size: number = 0;
      try {
        size = fs.statSync(dest).size;
      } catch (e) {
      }
      this.play(new VidItem(name, dest, size));
    } catch (err) {
      promptAction.showToast({ message: '选择失败：' + (err as Error).message });
    }
  }

  private playUrl(): void {
    const u: string = this.urlText.trim();
    if (u.indexOf('http://') !== 0 && u.indexOf('https://') !== 0) {
      promptAction.showToast({ message: '地址要以 http:// 或 https:// 开头' });
      return;
    }
    let name: string = u.substring(u.lastIndexOf('/') + 1);
    try {
      name = decodeURIComponent(name);
    } catch (err) {
    }
    if (name.length === 0) {
      name = u;
    }
    this.title = name;
    this.src = u;
    this.status = '正在播放';
    const next: VidItem[] = [];
    next.push(new VidItem(name, u, -1));
    for (let i = 0; i < this.recent.length; i++) {
      if (this.recent[i].path !== u && next.length < 8) {
        next.push(this.recent[i]);
      }
    }
    this.recent = next;
    this.saveRecent();
    this.showUrl = false;
  }

  @Builder UrlSheet() {
    Stack({ alignContent: Alignment.Center }) {
      Column({ space: this.winW * 0.0200 }) {
        Text('播放网络地址')
          .fontSize(this.winW * 0.0400)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
          .width('100%')
        Text('支持 http/https 直链，例如 .mp4 / .m3u8')
          .fontSize(this.winW * 0.0260)
          .fontFamily(UI_FONT)
          .fontColor(WP_SUB)
          .width('100%')
        TextInput({ placeholder: 'http://…/video.mp4', text: this.urlText })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0270)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#2B2B2B')
          .height(this.winW * 0.1100)
          .onChange((v: string) => {
            this.urlText = v;
          })
        Row() {
          Blank()
          Text('取消')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor('#CCCCCC')
            .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .onClick(() => {
              this.showUrl = false;
            })
          Text('播放')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor('#FFFFFF')
            .backgroundColor(WP_ACCENT)
            .padding({ left: this.winW * 0.0550, right: this.winW * 0.0550, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .margin({ left: this.winW * 0.0200 })
            .onClick(() => {
              this.playUrl();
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

  private toggle(): void {
    if (this.src.length === 0) {
      return;
    }
    if (this.status === '正在播放') {
      this.ctl.pause();
      this.status = '已暂停';
    } else {
      this.ctl.start();
      this.status = '正在播放';
    }
  }

  @Builder Empty() {
    Column() {
      WpIcon({ kind: 'video', iconSize: this.winW * 0.1600 })
        .margin({ bottom: this.winW * 0.0600 })
      Text('还没有视频')
        .fontSize(this.winW * 0.0330)
        .fontFamily(UI_FONT)
        .fontColor(WP_SUB)
      Text('点右上「＋」从手机里选一个视频')
        .fontSize(this.winW * 0.0260)
        .fontFamily(UI_FONT)
        .fontColor(WP_DIM)
        .margin({ top: this.winW * 0.0150 })
      Text('为兼容播放，选择后会复制一份到应用目录')
        .fontSize(this.winW * 0.0230)
        .fontFamily(UI_FONT)
        .fontColor(WP_DIM)
        .margin({ top: this.winW * 0.0080 })

      Text('选择视频文件')
        .fontSize(this.winW * 0.0300)
        .fontFamily(UI_FONT)
        .fontColor('#FFFFFF')
        .backgroundColor(WP_ACCENT)
        .padding({
          left: this.winW * 0.0600,
          right: this.winW * 0.0600,
          top: this.winW * 0.0220,
          bottom: this.winW * 0.0220
        })
        .margin({ top: this.winW * 0.0600 })
        .onClick(() => {
          this.pick();
        })

      Text('播放网络地址')
        .fontSize(this.winW * 0.0280)
        .fontFamily(UI_FONT)
        .fontColor(WP_SUB)
        .padding({
          left: this.winW * 0.0500,
          right: this.winW * 0.0500,
          top: this.winW * 0.0200,
          bottom: this.winW * 0.0200
        })
        .border({ width: 1, color: '#3A3A3A' })
        .margin({ top: this.winW * 0.0250 })
        .onClick(() => {
          this.showUrl = true;
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
      WpStatusBar()
      WpHeader({
        title: '视频',
        rightIcon: '＋',
        rightAction: () => {
          this.pick();
        }
      })

      if (this.src.length === 0) {
        this.Empty()
      } else {
        Stack({ alignContent: Alignment.Center }) {
          Video({ src: this.src, controller: this.ctl })
            .width('100%')
            .height(this.winW * 0.5625)
            .controls(true)
            .autoPlay(true)
            .loop(this.loop)
            .objectFit(ImageFit.Contain)
            .onStart(() => {
              this.status = '正在播放';
            })
            .onPause(() => {
              this.status = '已暂停';
            })
            .onFinish(() => {
              this.status = '播放结束';
            })
            .onError(() => {
              this.status = '无法播放';
              promptAction.showToast({ message: '这个文件解不了码' });
            })
        }
        .width('100%')
        .backgroundColor('#000000')

        Row({ space: this.winW * 0.0200 }) {
          Text(this.status)
            .fontSize(this.winW * 0.0260)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .layoutWeight(1)
          Text('网络')
            .fontSize(this.winW * 0.0260)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
            .padding({
              left: this.winW * 0.0250,
              right: this.winW * 0.0250,
              top: this.winW * 0.0120,
              bottom: this.winW * 0.0120
            })
            .border({ width: 1, color: '#3A3A3A' })
            .margin({ right: this.winW * 0.0200 })
            .onClick(() => {
              this.showUrl = true;
            })
          Text(this.loop ? '循环开' : '循环关')
            .fontSize(this.winW * 0.0260)
            .fontFamily(UI_FONT)
            .fontColor(this.loop ? WP_ACCENT : WP_SUB)
            .padding({
              left: this.winW * 0.0250,
              right: this.winW * 0.0250,
              top: this.winW * 0.0120,
              bottom: this.winW * 0.0120
            })
            .border({ width: 1, color: '#3A3A3A' })
            .onClick(() => {
              this.loop = !this.loop;
            })
        }
        .width('100%')
        .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200 })
        .alignItems(VerticalAlign.Center)

        Text(this.title)
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
          .width('100%')
          .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0150 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      Row() {
        Text('播放列表')
          .fontSize(this.winW * 0.0270)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_SUB)
          .layoutWeight(1)
        Text('清空')
          .fontSize(this.winW * 0.0250)
          .fontFamily(UI_FONT)
          .fontColor(WP_DIM)
          .onClick(() => {
            this.recent = [];
            this.saveRecent();
          })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0300, bottom: this.winW * 0.0120 })

      if (this.recent.length === 0) {
        Text('播放过的视频会出现在这里')
          .fontSize(this.winW * 0.0250)
          .fontFamily(UI_FONT)
          .fontColor(WP_DIM)
          .width('100%')
          .padding({ left: this.winW * 0.0300 })
      } else {
        List() {
          ForEach(this.recent, (it: VidItem) => {
            ListItem() {
              Row({ space: this.winW * 0.0250 }) {
                Text('\u25B6\uFE0E')
                  .fontSize(this.winW * 0.0300)
                  .fontColor(this.src === it.path ? WP_ACCENT : WP_SUB)
                  .width(this.winW * 0.0600)
                  .textAlign(TextAlign.Center)
                Column() {
                  Text(it.name)
                    .fontSize(this.winW * 0.0290)
                    .fontFamily(UI_FONT)
                    .fontColor(WP_TEXT)
                    .width('100%')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.human(it.size))
                    .fontSize(this.winW * 0.0230)
                    .fontFamily(UI_FONT)
                    .fontColor(WP_DIM)
                    .width('100%')
                    .margin({ top: this.winW * 0.0040 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .height(this.winW * 0.1300)
              .padding({ left: this.winW * 0.0200, right: this.winW * 0.0300 })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.play(it);
              })
            }
          }, (it: VidItem) => it.path)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)

      if (this.showUrl) {
        this.UrlSheet()
      }
    }
    .width('100%')
    .height('100%')
  }
}
