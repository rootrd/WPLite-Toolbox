import { display } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class Person {
  name: string = '';
  num: string = '';
  constructor(name: string, num: string) {
    this.name = name;
    this.num = num;
  }
}

@Entry
@Component
struct PeoplePage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State people: Person[] = [];

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    const raw: string = Store.getStr('people.list', '');
    if (raw.length > 0) {
      try {
        this.people = JSON.parse(raw) as Person[];
      } catch (e) {
      }
    }
    if (this.people.length === 0) {
      this.people = [new Person('张伟', '13800001111'), new Person('李娜', '13800002222'),
        new Person('王芳', '13800003333'), new Person('刘强', '13800004444'),
        new Person('陈静', '13800005555'), new Person('杨洋', '13800006666'),
        new Person('赵敏', '13800007777'), new Person('周杰', '13800008888'),
        new Person('吴磊', '13800009999'), new Person('徐丽', '13800000000'),
        new Person('孙悦', '13800001212'), new Person('马超', '13800002323')];
      Store.setStr('people.list', JSON.stringify(this.people));
    }
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({ title: '人脉' })
      Grid() {
        ForEach(this.people, (p: Person) => {
          GridItem() {
            Column() {
              Stack({ alignContent: Alignment.Center }) {
                Circle().width(this.winW * 0.1500).height(this.winW * 0.1500).fill(WP_ACCENT)
                Text(p.name.substring(0, 1))
                  .fontSize(this.winW * 0.0600)
                  .fontColor('#FFFFFF')
              }
              Text(p.name)
                .fontSize(this.winW * 0.0300)
                .fontColor(WP_TEXT)
                .margin({ top: this.winW * 0.0100 })
              Text(p.num)
                .fontSize(this.winW * 0.0220)
                .fontColor(WP_SUB)
            }
            .width('100%')
            .height(this.winW * 0.2800)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(WP_TILE)
          }
        }, (p: Person) => p.num)
      }
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(2)
      .rowsGap(2)
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      Text('人脉是本机示例联系人（people.list）。头像用姓名首字补齐。')
        .fontSize(this.winW * 0.0220)
        .fontColor(WP_DIM)
        .width('100%')
        .padding(this.winW * 0.0200)
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
