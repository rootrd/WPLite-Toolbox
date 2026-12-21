import { router } from '@kit.ArkUI';
import { WP_TEXT } from '../theme/Theme';

@Component
export struct WpHeader {
  @Prop title: string = '';
  @Prop showBack: boolean = true;
  @Prop rightIcon: string = '';
  backAction: () => void = () => {
    router.back();
  };
  rightAction: () => void = () => {
  };

  build() {
    Row() {
      if (this.showBack) {
        Text('\u2039')
          .fontSize(36)
          .fontColor(WP_TEXT)
          .width(44)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.backAction();
          })
      } else {
        Row() {
        }
        .width(44)
      }

      Text(this.title)
        .fontSize(26)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
        .layoutWeight(1)

      if (this.rightIcon.length > 0) {
        Text(this.rightIcon)
          .fontSize(22)
          .fontColor(WP_TEXT)
          .width(44)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.rightAction();
          })
      } else {
        Row() {
        }
        .width(44)
      }
    }
    .width('100%')
    .height(70)
    .padding({ left: 4, right: 4, top: 14 })
    .alignItems(VerticalAlign.Center)
  }
}
