import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { Store } from '../core/Store';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM, WP_PAD } from '../wp/theme/Theme';

@Entry
@Component
struct Settings {
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State winW: number = 360;
  @StorageLink('wpAccent') accent: string = WP_ACCENT;
  @State tileAlpha: number = 1;
  @State motion: string = 'flip';
  @State bgOpacity: number = 0.35;
  @State bgPath: string = '';
  @State bgChoices: string[] = [];
  private accents: string[] = ['#0078D7', '#00B7C3', '#E3008C', '#7A7574', '#FF8C00',
    '#0098DF', '#009C82', '#65A913', '#ED7111', '#DF1568', '#8351C8', '#D5362D',
    '#0071C5', '#00A6BA', '#AA00B9', '#A18B58', '#687A83'];

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    this.tileAlpha = Store.getNum('start.tilealpha', 1);
    this.motion = Store.getStr('start.motion', 'flip');
    this.bgOpacity = Store.getNum('start.bgopacity', 0.35);
    this.bgPath = Store.getStr('start.bg', '');
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      this.scanBg(ctx.filesDir, 0);
    } catch (e) {
    }
  }

  private scanBg(dir: string, depth: number): void {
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
          this.scanBg(p, depth + 1);
        } else {
          const l: string = names[i].toLowerCase();
          if (l.endsWith('.jpg') || l.endsWith('.jpeg') || l.endsWith('.png') || l.endsWith('.webp') || l.endsWith('.bmp')) {
            const next: string[] = this.bgChoices.slice();
            next.push(p);
            this.bgChoices = next;
          }
        }
      }
    } catch (e) {
    }
  }

  private setBg(p: string): void {
    this.bgPath = p;
    Store.setStr('start.bg', p);
    AppStorage.setOrCreate<string>('startBg', p);
  }

  private setAlpha(v: number): void {
    this.tileAlpha = v;
    Store.setNum('start.tilealpha', v);
    AppStorage.setOrCreate<number>('startTileAlpha', v);
  }

  private baseName(p: string): string {
    const i: number = p.lastIndexOf('/');
    return i >= 0 ? p.substring(i + 1) : p;
  }

  private setMotion(v: string): void {
    this.motion = v;
    Store.setStr('start.motion', v);
    AppStorage.setOrCreate<string>('tileMotion', v);
  }

  private setBgOpacity(v: number): void {
    this.bgOpacity = v;
    Store.setNum('start.bgopacity', v);
    AppStorage.setOrCreate<number>('startBgOpacity', v);
  }

  @Builder OpacityChip(label: string, v: number) {
    Text(label)
      .fontSize(13)
      .fontColor(this.bgOpacity === v ? '#FFFFFF' : WP_SUB)
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .margin({ right: 8 })
      .backgroundColor(this.bgOpacity === v ? WP_ACCENT : WP_TILE)
      .onClick(() => {
        this.setBgOpacity(v);
      })
  }

  @Builder MotionChip(label: string, v: string) {
    Text(label)
      .fontSize(13)
      .fontColor(this.motion === v ? '#FFFFFF' : WP_SUB)
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .margin({ right: 8, bottom: 8 })
      .backgroundColor(this.motion === v ? WP_ACCENT : WP_TILE)
      .onClick(() => {
        this.setMotion(v);
      })
  }

  @Builder AlphaChip(label: string, v: number) {
    Text(label)
      .fontSize(13)
      .fontColor(this.tileAlpha === v ? '#FFFFFF' : WP_SUB)
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor(this.tileAlpha === v ? WP_ACCENT : WP_TILE)
      .onClick(() => {
        this.setAlpha(v);
      })
  }

  @Builder SectionTitle(t: string) {
    Text(t)
      .fontSize(12)
      .fontColor(WP_SUB)
      .width('100%')
      .padding({ left: 4, top: 8 })
  }

  @Builder InfoLine(k: string, v: string) {
    Row() {
      Text(k)
        .fontSize(14)
        .fontColor(WP_TEXT)
      Blank()
      Text(v)
        .fontSize(12)
        .fontColor(WP_SUB)
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .backgroundColor(WP_TILE)
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({ title: '设置' })

      Scroll() {
        Column({ space: 12 }) {
          this.SectionTitle('外观')

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.accents, (c: string) => {
              Stack({ alignContent: Alignment.Center }) {
                if (c === this.accent) {
                  Text('✓')
                    .fontSize(18)
                    .fontColor('#FFFFFF')
                }
              }
              .width(40)
              .height(40)
              .borderRadius(20)
              .margin({ right: 12, bottom: 10 })
              .backgroundColor(c)
              .border({ width: c === this.accent ? 3 : 0, color: '#FFFFFF' })
              .onClick(() => {
                this.accent = c;
                Store.setStr('ui.accent', c);
              })
            }, (c: string) => c)
          }
          .width('100%')
          .padding({ left: 4 })

          Text('强调色作用于「开始」页磁贴；其余界面按 WP10 原生配色。')
            .fontSize(11)
            .fontColor(WP_DIM)
            .width('100%')
            .padding({ left: 4 })

          this.SectionTitle('开始屏幕')

          Column({ space: 1 }) {
            Row() {
              Text('恢复默认磁贴布局')
                .fontSize(16)
                .fontColor(WP_TEXT)
              Blank()
              Text('›')
                .fontSize(22)
                .fontColor(WP_DIM)
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 })
            .backgroundColor(WP_TILE)
            .onClick(() => {
              Store.setStr('start.sizes', '');
              Store.setStr('start.order', '');
              AppStorage.setOrCreate<number>('startEpoch', Date.now());
              promptAction.showToast({ message: '已恢复默认磁贴布局' });
            })

            Text('在开始屏幕长按磁贴，可调整为 小 / 中 / 宽 三种大小。')
              .fontSize(11)
              .fontColor(WP_DIM)
              .width('100%')
              .padding({ left: 4, top: 8 })
          }

          this.SectionTitle('磁贴透明度')

          Row({ space: 8 }) {
            this.AlphaChip('100%', 1)
            this.AlphaChip('80%', 0.8)
            this.AlphaChip('60%', 0.6)
            this.AlphaChip('40%', 0.4)
          }
          .width('100%')
          .padding({ left: 4 })

          this.SectionTitle('磁贴动画')

          Flex({ wrap: FlexWrap.Wrap }) {
            this.MotionChip('翻转', 'flip')
            this.MotionChip('水平翻转', 'flipH')
            this.MotionChip('淡变', 'fade')
            this.MotionChip('缩放', 'zoom')
            this.MotionChip('卡片滑动', 'card')
            this.MotionChip('无动画', 'none')
          }
          .width('100%')

          this.SectionTitle('壁纸透景')

          Row({ space: 8 }) {
            this.OpacityChip('20%', 0.2)
            this.OpacityChip('35%', 0.35)
            this.OpacityChip('50%', 0.5)
            this.OpacityChip('70%', 0.7)
          }
          .width('100%')
          .padding({ left: 4 })

          this.SectionTitle('开始屏幕背景')

          Column({ space: 1 }) {
            Row() {
              Text('不使用背景')
                .fontSize(16)
                .fontColor(WP_TEXT)
              Blank()
              if (this.bgPath.length === 0) {
                Text('✓')
                  .fontSize(16)
                  .fontColor(WP_ACCENT)
              }
            }
            .width('100%')
            .height(44)
            .padding({ left: 16, right: 16 })
            .backgroundColor(WP_TILE)
            .onClick(() => {
              this.setBg('');
            })

            ForEach(this.bgChoices, (p: string) => {
              Row() {
                Text(this.baseName(p))
                  .fontSize(15)
                  .fontColor(WP_TEXT)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (this.bgPath === p) {
                  Text('✓')
                    .fontSize(16)
                    .fontColor(WP_ACCENT)
                }
              }
              .width('100%')
              .height(44)
              .padding({ left: 16, right: 16 })
              .backgroundColor(WP_TILE)
              .onClick(() => {
                this.setBg(p);
              })
            }, (p: string) => p)

            if (this.bgChoices.length === 0) {
              Text('「文件」里放几张 .jpg / .png，这里就能选作开始屏幕背景。')
                .fontSize(11)
                .fontColor(WP_DIM)
                .width('100%')
                .padding({ left: 4, top: 8 })
            }
          }

          this.SectionTitle('计算器')

          Column({ space: 1 }) {
            this.InfoLine('默认布局', '标准')
            this.InfoLine('主题', '深色')
            this.InfoLine('历史记录', '本地保存')
          }

          this.SectionTitle('工具箱')

          Row() {
            Text('关于工具箱')
              .fontSize(16)
              .fontColor(WP_TEXT)
            Blank()
            Text('›')
              .fontSize(22)
              .fontColor(WP_DIM)
          }
          .width('100%')
          .padding(16)
          .backgroundColor(WP_TILE)
          .onClick(() => {
            router.pushUrl({ url: 'pages/About' });
          })

        }
        .padding(WP_PAD)
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.TopStart)
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
