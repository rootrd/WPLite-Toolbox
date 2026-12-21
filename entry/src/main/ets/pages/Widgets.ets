import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class WItem {
  id: string = '';
  name: string = '';
  desc: string = '';
  constructor(id: string, name: string, desc: string) {
    this.id = id;
    this.name = name;
    this.desc = desc;
  }
}

@Entry
@Component
struct WidgetsPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  private items: WItem[] = [new WItem('w:clock', '时钟小组件', '磁贴背面显示当前时间'),
    new WItem('w:weather', '天气小组件', '磁贴背面显示缓存天气'),
    new WItem('w:battery', '电池小组件', '磁贴背面显示当前电量')];
  private defaultOrder: string[] = ['calc', 'mail', 'settings', 'calendar', 'about', 'apps', 'files', 'video', 'phone', 'cortana'];

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
  }

  private pin(id: string, name: string): void {
    let order: string[] = this.defaultOrder.slice();
    let sizes: string[] = ['4x2', '2x2', '1x1', '1x1', '1x1', '1x1', '1x1', '1x1', '1x1', '1x1'];
    try {
      const ro: string = Store.getStr('start.order', '');
      if (ro.length > 0) {
        order = JSON.parse(ro) as string[];
        const rs: string = Store.getStr('start.sizes2', '[]');
        const a: string[] = JSON.parse(rs) as string[];
        if (a.length === order.length) {
          sizes = a;
        } else {
          sizes = [];
          for (let i = 0; i < order.length; i++) {
            sizes.push('1x1');
          }
        }
      }
    } catch (e) {
    }
    if (order.indexOf(id) >= 0) {
      promptAction.showToast({ message: '「' + name + '」已经在开始屏幕了' });
      return;
    }
    order.push(id);
    sizes.push('2x2');
    Store.setStr('start.order', JSON.stringify(order));
    Store.setStr('start.sizes2', JSON.stringify(sizes));
    AppStorage.setOrCreate<number>('startEpoch', Date.now());
    promptAction.showToast({ message: '已固定「' + name + '」到开始屏幕' });
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({ title: '小组件' })
      Text('和 Android 的桌面小组件不同，HarmonyOS 这边做成内置的「小组件磁贴」：固定后按磁贴大小显示，背面显示实时内容。')
        .fontSize(this.winW * 0.0240)
        .fontColor(WP_SUB)
        .width('100%')
        .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, bottom: this.winW * 0.0150 })
      List() {
        ForEach(this.items, (it: WItem) => {
          ListItem() {
            Row() {
              Column() {
                Text(it.name)
                  .fontSize(this.winW * 0.0330)
                  .fontColor(WP_TEXT)
                Text(it.desc)
                  .fontSize(this.winW * 0.0240)
                  .fontColor(WP_SUB)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Text('固定')
                .fontSize(this.winW * 0.0300)
                .fontColor(WP_ACCENT)
                .padding({ left: this.winW * 0.0200 })
                .onClick(() => {
                  this.pin(it.id, it.name);
                })
            }
            .width('100%')
            .padding(this.winW * 0.0250)
            .backgroundColor(WP_TILE)
            .margin({ bottom: 4 })
          }
        }, (it: WItem) => it.id)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
