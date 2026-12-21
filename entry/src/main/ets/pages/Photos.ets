import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class PhotoItem {
  name: string = '';
  path: string = '';
  pm: image.PixelMap | undefined = undefined;

  constructor(name: string, path: string) {
    this.name = name;
    this.path = path;
  }
}

@Entry
@Component
struct PhotosPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State items: PhotoItem[] = [];
  @State pvIdx: number = -1;
  @State pvPm: image.PixelMap | undefined = undefined;
  private root: string = '';

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      this.root = ctx.filesDir;
      this.scan(this.root, 0);
    } catch (e) {
      promptAction.showToast({ message: '无法访问相册目录' });
    }
  }

  private isImg(name: string): boolean {
    const l: string = name.toLowerCase();
    return l.endsWith('.jpg') || l.endsWith('.jpeg') || l.endsWith('.png') || l.endsWith('.webp') ||
      l.endsWith('.bmp') || l.endsWith('.gif');
  }

  private scan(dir: string, depth: number): void {
    if (depth > 5) {
      return;
    }
    try {
      const names: string[] = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        const p: string = dir + '/' + names[i];
        let isDir: boolean = false;
        try {
          isDir = fs.statSync(p).isDirectory();
        } catch (e) {
        }
        if (isDir) {
          this.scan(p, depth + 1);
        } else if (this.isImg(names[i])) {
          const it: PhotoItem = new PhotoItem(names[i], p);
          try {
            const src: image.ImageSource = image.createImageSource(p);
            it.pm = src.createPixelMapSync();
          } catch (e) {
          }
          const next: PhotoItem[] = this.items.slice();
          next.push(it);
          this.items = next;
        }
      }
    } catch (e) {
    }
  }

  private setBg(it: PhotoItem): void {
    Store.setStr('start.bg', it.path);
    AppStorage.setOrCreate<string>('startBg', it.path);
    promptAction.showToast({ message: '已设为开始屏幕背景' });
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        WpHeader({ title: '照片' })
        if (this.items.length === 0) {
          Column() {
            Text('\uE722')
              .fontFamily('SegoeMDL2')
              .fontSize(this.winW * 0.1000)
              .fontColor(WP_DIM)
            Text('还没有照片')
              .fontSize(this.winW * 0.0360)
              .fontColor(WP_TEXT)
              .margin({ top: this.winW * 0.0200 })
            Text('把图片放到「文件」里（应用目录内的 .jpg / .png），这里就会显示。')
              .fontSize(this.winW * 0.0270)
              .fontColor(WP_SUB)
              .textAlign(TextAlign.Center)
              .margin({ top: this.winW * 0.0100 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Grid() {
            ForEach(this.items, (it: PhotoItem, i: number) => {
              GridItem() {
                if (it.pm !== undefined) {
                  Image(it.pm as image.PixelMap)
                    .width('100%')
                    .height('100%')
                    .objectFit(ImageFit.Cover)
                    .onClick(() => {
                      this.pvIdx = i;
                      this.pvPm = it.pm;
                    })
                } else {
                  Text('无法预览')
                    .fontSize(this.winW * 0.0240)
                    .fontColor(WP_DIM)
                }
              }
              .width('100%')
              .aspectRatio(1)
            }, (it: PhotoItem, i: number) => String(i) + it.path)
          }
          .columnsTemplate('1fr 1fr 1fr')
          .columnsGap(2)
          .rowsGap(2)
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')

      if (this.pvIdx >= 0 && this.pvPm !== undefined) {
        Column() {
          Row() {
            Text('‹ 返回')
              .fontSize(this.winW * 0.0340)
              .fontColor(WP_TEXT)
              .onClick(() => {
                this.pvIdx = -1;
              })
            Blank()
            Text('设为开始背景')
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_ACCENT)
              .onClick(() => {
                this.setBg(this.items[this.pvIdx]);
              })
          }
          .width('100%')
          .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0300 })
          Image(this.pvPm as image.PixelMap)
            .width('100%')
            .layoutWeight(1)
            .objectFit(ImageFit.Contain)
            .margin({ top: this.winW * 0.0200 })
          Text(this.items[this.pvIdx].name)
            .fontSize(this.winW * 0.0280)
            .fontColor(WP_SUB)
            .padding({ top: this.winW * 0.0100, bottom: this.winW * 0.0200 })
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#000000')
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
