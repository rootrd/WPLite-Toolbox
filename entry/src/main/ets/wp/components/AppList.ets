import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WpIcon } from './WpIcon';
import { Store } from '../../core/Store';
import { WP_TEXT, WP_SUB, WP_DIM } from '../theme/Theme';

class AppEntry {
  name: string;
  page: string;
  kind: string;
  id: string;

  constructor(name: string, page: string, kind: string, id: string) {
    this.name = name;
    this.page = page;
    this.kind = kind;
    this.id = id;
  }
}

@Component
export struct AppListView {
  @State query: string = '';
  private scroller: Scroller = new Scroller();

  private letterOf(id: string): string {
    if (id === 'calc') return 'J';
    if (id === 'mail') return 'Y';
    if (id === 'calendar') return 'R';
    if (id === 'clock') return 'S';
    if (id === 'weather') return 'T';
    if (id === 'photos') return 'Z';
    if (id === 'music') return 'Y';
    if (id === 'sms') return 'D';
    if (id === 'dialer') return 'B';
    if (id === 'files') return 'W';
    if (id === 'video') return 'S';
    if (id === 'cortana') return 'X';
    if (id === 'phone') return '#';
    if (id === 'settings') return 'S';
    if (id === 'people') return 'R';
    if (id === 'widgets') return 'X';
    return 'G';
  }

  private sorted(): AppEntry[] {
    const a: AppEntry[] = this.filtered().slice();
    a.sort((x: AppEntry, y: AppEntry) => {
      const lx: string = this.letterOf(x.id);
      const ly: string = this.letterOf(y.id);
      if (lx === ly) {
        return x.name < y.name ? -1 : 1;
      }
      return lx < ly ? -1 : 1;
    });
    return a;
  }

  private indexLetters(): string[] {
    const out: string[] = [];
    const a: AppEntry[] = this.sorted();
    for (let i = 0; i < a.length; i++) {
      const l: string = this.letterOf(a[i].id);
      if (out.indexOf(l) < 0) {
        out.push(l);
      }
    }
    return out;
  }

  private letterIndex(l: string): number {
    const a: AppEntry[] = this.sorted();
    for (let i = 0; i < a.length; i++) {
      if (this.letterOf(a[i].id) === l) {
        return i;
      }
    }
    return 0;
  }
  private apps: AppEntry[] = [
    new AppEntry('计算器', 'pages/Calc', 'calc', 'calc'),
    new AppEntry('邮箱', 'pages/Mail', 'mail', 'mail'),
    new AppEntry('日历', 'pages/Calendar', 'calendar', 'calendar'),
    new AppEntry('时钟', 'pages/Clock', 'clock', 'clock'),
    new AppEntry('天气', 'pages/Weather', 'weather', 'weather'),
    new AppEntry('照片', 'pages/Photos', 'photo', 'photos'),
    new AppEntry('音乐', 'pages/Music', 'music', 'music'),
    new AppEntry('短信', 'pages/Messages', 'sms', 'sms'),
    new AppEntry('拨号', 'pages/Dialer', 'dial', 'dialer'),
    new AppEntry('文件管理器', 'pages/Files', 'files', 'files'),
    new AppEntry('视频', 'pages/VideoPlayer', 'video', 'video'),
    new AppEntry('小娜', 'pages/Cortana', 'cortana', 'cortana'),
    new AppEntry('114 查号', 'pages/PhoneBook', 'phone', 'phone'),
    new AppEntry('设置', 'pages/Settings', 'settings', 'settings'),
    new AppEntry('关于', 'pages/About', 'info', 'about'),
    new AppEntry('人脉', 'pages/People', 'people', 'people'),
    new AppEntry('小组件', 'pages/Widgets', 'apps', 'widgets')
  ];
  private defaultOrder: string[] = ['calc', 'mail', 'settings', 'calendar', 'about', 'apps', 'files', 'video', 'phone', 'cortana'];

  aboutToAppear(): void {
    Store.init(getContext(this) as common.Context);
  }

  private pinApp(app: AppEntry): void {
    let order: string[] = this.defaultOrder.slice();
    let sizes: number[] = [2, 1, 0, 0, 0, 0, 0, 0, 0, 0];
    try {
      const ro: string = Store.getStr('start.order', '');
      if (ro.length > 0) {
        order = JSON.parse(ro) as string[];
        const rs: string = Store.getStr('start.sizes', '[]');
        const a: number[] = JSON.parse(rs) as number[];
        if (a.length === order.length) {
          sizes = a;
        } else {
          sizes = [];
          for (let i = 0; i < order.length; i++) {
            sizes.push(0);
          }
        }
      } else {
        const rs: string = Store.getStr('start.sizes', '');
        if (rs.length > 0) {
          const a: number[] = JSON.parse(rs) as number[];
          if (a.length === 10) {
            sizes = a;
          }
        }
      }
    } catch (e) {
    }
    if (order.indexOf(app.id) >= 0) {
      promptAction.showToast({ message: '「' + app.name + '」已经在开始屏幕了' });
      return;
    }
    order.push(app.id);
    sizes.push(0);
    Store.setStr('start.order', JSON.stringify(order));
    Store.setStr('start.sizes', JSON.stringify(sizes));
    AppStorage.setOrCreate<number>('startEpoch', Date.now());
    promptAction.showToast({ message: '已固定「' + app.name + '」到开始屏幕' });
  }

  private filtered(): AppEntry[] {
    const q: string = this.query.trim().toLowerCase();
    if (q.length === 0) {
      return this.apps;
    }
    const out: AppEntry[] = [];
    for (let i = 0; i < this.apps.length; i++) {
      const a: AppEntry = this.apps[i];
      if (a.name.toLowerCase().indexOf(q) >= 0) {
        out.push(a);
      }
    }
    return out;
  }

  build() {
    Column() {
      Row() {
        Text('应用')
          .fontSize(32)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 8 })

      Row() {
        Text('\uE721')
          .fontSize(16)
          .fontFamily('SegoeMDL2')
          .fontColor(WP_DIM)
          .margin({ right: 8 })
        TextInput({ text: this.query, placeholder: '搜索应用' })
          .fontSize(14)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .placeholderFont({ size: 14 })
          .backgroundColor(Color.Transparent)
          .padding({ left: 0, right: 0 })
          .layoutWeight(1)
          .onChange((v: string) => {
            this.query = v;
          })
      }
      .width('100%')
      .height(38)
      .backgroundColor('#1A1A1A')
      .padding({ left: 12, right: 12 })
      .margin({ left: 16, right: 16, bottom: 8 })

      Stack({ alignContent: Alignment.End }) {
          List({ scroller: this.scroller }) {
            ForEach(this.sorted(), (app: AppEntry) => {
            ListItem() {
              Column() {
                Row({ space: 14 }) {
                  Stack() {
                    WpIcon({ kind: app.kind, iconSize: 24 })
                  }
                  .width(44)
                  .height(44)
                  .backgroundColor('#1F1F1F')
                  .borderRadius(3)

                  Text(app.name)
                    .fontSize(17)
                    .fontColor(WP_TEXT)
                    .layoutWeight(1)

                  Text('›')
                    .fontSize(22)
                    .fontColor(WP_DIM)
                }
                .width('100%')
                .height(56)
                .padding({ left: 16, right: 16 })
                .onClick(() => router.pushUrl({ url: app.page }))
                .gesture(
                  LongPressGesture({ repeat: false, duration: 500 })
                    .onAction(() => {
                      this.pinApp(app);
                    })
                )

                Divider()
                  .color('#151515')
                  .margin({ left: 74, right: 16 })
              }
            }
          }, (app: AppEntry) => app.name)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .onDidScroll(() => {
          try {
            this.getUIContext().getFocusController().clearFocus();
          } catch (e) {
          }
        })

        Column() {
          ForEach(this.indexLetters(), (l: string) => {
            Text(l)
              .fontSize(11)
              .fontColor(WP_DIM)
              .padding({ left: 4, right: 2, top: 2, bottom: 2 })
              .onClick(() => {
                try {
                  this.scroller.scrollToIndex(this.letterIndex(l), true);
                } catch (e) {
                }
              })
          }, (l: string) => l)
        }
        .justifyContent(FlexAlign.Center)
      }
      .layoutWeight(1)
      .width('100%')
}
    .width('100%')
    .height('100%')
    .backgroundColor('#000000')
  }
}
