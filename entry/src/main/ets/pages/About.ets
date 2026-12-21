import { display } from '@kit.ArkUI';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { WpIcon } from '../wp/components/WpIcon';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM, WP_PAD } from '../wp/theme/Theme';

@Entry
@Component
struct About {
  @State topInset: number = 0;
  @State botInset: number = 0;

  aboutToAppear(): void {
    registerCalcFonts();
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
  }

  @Builder InfoRow(k: string, v: string) {
    Row() {
      Text(k)
        .fontSize(13)
        .fontColor(WP_SUB)
        .width(72)
      Text(v)
        .fontSize(13)
        .fontColor('#E0E0E0')
        .layoutWeight(1)
    }
    .width('100%')
    .padding(14)
    .backgroundColor(WP_TILE)
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({ title: '关于' })

      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 10 }) {
            Stack({ alignContent: Alignment.Center }) {
              WpIcon({ kind: 'calc', iconSize: 48 })
            }
            .width(96)
            .height(96)
            .backgroundColor(WP_ACCENT)

            Text('工具箱')
              .fontSize(28)
              .fontWeight(FontWeight.Lighter)
              .fontColor(WP_TEXT)
            Text('0.2.0 · HarmonyOS 26')
              .fontSize(12)
              .fontColor(WP_SUB)
          }
          .width('100%')
          .padding(24)
          .backgroundColor(WP_TILE)

          Text('一个 Windows Phone / Windows 10 Mobile 风格的鸿蒙小工具箱：计算器、邮箱等系统级小应用，界面按 WP10 真机逐像素还原。')
            .fontSize(14)
            .fontColor('#D0D0D0')
            .width('100%')

          Text('计算器行为参考 microsoft/calculator（MIT）。界面字体为 Segoe UI，仅本机打包用于界面还原，不再分发。')
            .fontSize(12)
            .fontColor(WP_DIM)
            .width('100%')

          Column({ space: 1 }) {
            this.InfoRow('界面', 'ArkTS / ArkUI')
            this.InfoRow('计算内核', '自研 ArkTS 十进制引擎')
            this.InfoRow('字体', 'Segoe UI')
            this.InfoRow('目标设备', 'HarmonyOS 26 手机')
          }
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
