import { display, promptAction, router } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMIBOLD } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class PbParams {
  q: string = '';
}

class DirItem {
  name: string;
  num: string;
  tag: string;

  constructor(name: string, num: string, tag: string) {
    this.name = name;
    this.num = num;
    this.tag = tag;
  }
}

@Entry
@Component
struct PhoneBookPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State tab: number = 0;
  @State query: string = '';
  @State mine: DirItem[] = [];
  @State showAdd: boolean = false;
  @State addName: string = '';
  @State addNum: string = '';
  private tabs: string[] = ['紧急', '公共服务', '银行', '运营商', '快递', '我的'];
  private seed: DirItem[] = [
    new DirItem('报警', '110', '紧急'),
    new DirItem('火警', '119', '紧急'),
    new DirItem('急救中心', '120', '紧急'),
    new DirItem('交通事故报警', '122', '紧急'),
    new DirItem('水上搜救', '12395', '紧急'),
    new DirItem('114 查号台', '114', '公共服务'),
    new DirItem('12345 市民热线', '12345', '公共服务'),
    new DirItem('12315 消费者投诉', '12315', '公共服务'),
    new DirItem('12306 铁路客服', '12306', '公共服务'),
    new DirItem('12348 法律援助', '12348', '公共服务'),
    new DirItem('95588 工商银行', '95588', '银行'),
    new DirItem('95533 建设银行', '95533', '银行'),
    new DirItem('95599 农业银行', '95599', '银行'),
    new DirItem('95566 中国银行', '95566', '银行'),
    new DirItem('95555 招商银行', '95555', '银行'),
    new DirItem('10086 中国移动', '10086', '运营商'),
    new DirItem('10010 中国联通', '10010', '运营商'),
    new DirItem('10000 中国电信', '10000', '运营商'),
    new DirItem('10099 中国广电', '10099', '运营商'),
    new DirItem('95338 顺丰速运', '95338', '快递'),
    new DirItem('95543 申通快递', '95543', '快递'),
    new DirItem('95546 圆通速递', '95546', '快递'),
    new DirItem('95311 中通快递', '95311', '快递'),
    new DirItem('95554 韵达快递', '95554', '快递'),
    new DirItem('950616 京东物流', '950616', '快递')
  ];

  aboutToAppear(): void {
    registerCalcFonts();
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    Store.init(getContext(this) as common.Context);
    this.loadMine();
    const pr: PbParams | undefined = router.getParams() as PbParams | undefined;
    if (pr !== undefined && pr !== null && pr.q !== undefined && pr.q.length > 0) {
      this.query = pr.q;
    }
  }

  private loadMine(): void {
    const raw: string = Store.getStr('pb.mine', '');
    if (raw.length === 0) {
      this.mine = [];
      return;
    }
    try {
      const arr: DirItem[] = JSON.parse(raw) as DirItem[];
      const out: DirItem[] = [];
      for (let i = 0; i < arr.length; i++) {
        const it: DirItem = arr[i];
        if (typeof it === 'object' && typeof it.name === 'string' && typeof it.num === 'string') {
          out.push(new DirItem(it.name, it.num, '我的'));
        }
      }
      this.mine = out;
    } catch (err) {
      this.mine = [];
    }
  }

  private saveMine(): void {
    Store.setStr('pb.mine', JSON.stringify(this.mine));
  }

  private listOf(tabIdx: number): DirItem[] {
    if (tabIdx === 5) {
      return this.mine;
    }
    const tag: string = this.tabs[tabIdx];
    const out: DirItem[] = [];
    for (let i = 0; i < this.seed.length; i++) {
      if (this.seed[i].tag === tag) {
        out.push(this.seed[i]);
      }
    }
    return out;
  }

  private results(): DirItem[] {
    const q: string = this.query.trim().toLowerCase();
    if (q.length === 0) {
      return this.listOf(this.tab);
    }
    const all: DirItem[] = [];
    for (let i = 0; i < this.seed.length; i++) {
      all.push(this.seed[i]);
    }
    for (let i = 0; i < this.mine.length; i++) {
      all.push(this.mine[i]);
    }
    const out: DirItem[] = [];
    for (let i = 0; i < all.length; i++) {
      const it: DirItem = all[i];
      if (it.name.toLowerCase().includes(q) || it.num.includes(q)) {
        out.push(it);
      }
    }
    return out;
  }

  private confirmDial(it: DirItem): void {
    AlertDialog.show({
      title: '拨打电话',
      message: it.name + '\n' + it.num,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '拨打',
        fontColor: WP_ACCENT,
        action: () => {
          this.dial(it.num);
        }
      }
    });
  }

  private dial(num: string): void {
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const want: Want = { action: 'ohos.want.action.dial', uri: 'tel:' + num };
      ctx.startAbility(want).catch((err: BusinessError) => {
        promptAction.showToast({ message: '无法呼出：' + err.message });
      });
    } catch (err) {
      promptAction.showToast({ message: '无法呼出：' + (err as Error).message });
    }
  }

  private copyNum(num: string): void {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, num);
      pasteboard.getSystemPasteboard().setDataSync(data);
      promptAction.showToast({ message: '已复制 ' + num });
    } catch (err) {
      promptAction.showToast({ message: '复制失败' });
    }
  }

  private addEntry(): void {
    const name: string = this.addName.trim();
    const num: string = this.addNum.trim();
    if (name.length === 0 || num.length === 0) {
      promptAction.showToast({ message: '名称和号码都要填' });
      return;
    }
    const clean: string = num.replace(/[^0-9+\-]/g, '');
    if (clean.length < 3) {
      promptAction.showToast({ message: '号码格式不对' });
      return;
    }
    const next: DirItem[] = [];
    for (let i = 0; i < this.mine.length; i++) {
      next.push(this.mine[i]);
    }
    next.push(new DirItem(name, clean, '我的'));
    this.mine = next;
    this.saveMine();
    this.showAdd = false;
    this.addName = '';
    this.addNum = '';
    this.tab = 5;
    promptAction.showToast({ message: '已添加' });
  }

  private delEntry(it: DirItem): void {
    const next: DirItem[] = [];
    for (let i = 0; i < this.mine.length; i++) {
      if (this.mine[i].num !== it.num || this.mine[i].name !== it.name) {
        next.push(this.mine[i]);
      }
    }
    this.mine = next;
    this.saveMine();
    promptAction.showToast({ message: '已删除' });
  }

  @Builder TabBar() {
    Scroll() {
      Row({ space: this.winW * 0.0200 }) {
        ForEach(this.tabs, (t: string, i: number) => {
          Text(t)
            .fontSize(this.winW * 0.0280)
            .fontFamily(UI_FONT)
            .fontColor(i === this.tab ? '#FFFFFF' : WP_SUB)
            .backgroundColor(i === this.tab ? WP_ACCENT : '#1F1F1F')
            .padding({
              left: this.winW * 0.0320,
              right: this.winW * 0.0320,
              top: this.winW * 0.0170,
              bottom: this.winW * 0.0170
            })
            .onClick(() => {
              this.tab = i;
            })
        }, (t: string) => t)
      }
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
    .height(this.winW * 0.1300)
    .align(Alignment.Start)
  }

  @Builder RowItem(it: DirItem) {
    Row() {
      Column() {
        Text(it.name)
          .fontSize(this.winW * 0.0320)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: this.winW * 0.0200 }) {
          Text(it.num)
            .fontSize(this.winW * 0.0290)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor(WP_ACCENT)
          Text(it.tag)
            .fontSize(this.winW * 0.0230)
            .fontFamily(UI_FONT)
            .fontColor(WP_DIM)
        }
        .width('100%')
        .margin({ top: this.winW * 0.0060 })
        .alignItems(VerticalAlign.Center)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.tab === 5 && this.query.length === 0) {
        Text('删')
          .fontSize(this.winW * 0.0270)
          .fontFamily(UI_FONT)
          .fontColor('#FF6B6B')
          .width(this.winW * 0.0900)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.delEntry(it);
          })
      }

      Text('拨号')
        .fontSize(this.winW * 0.0270)
        .fontFamily(UI_FONT)
        .fontColor('#FFFFFF')
        .backgroundColor('#2E7D32')
        .padding({
          left: this.winW * 0.0300,
          right: this.winW * 0.0300,
          top: this.winW * 0.0120,
          bottom: this.winW * 0.0120
        })
        .onClick(() => {
          this.confirmDial(it);
        })
    }
    .width('100%')
    .height(this.winW * 0.1600)
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
    .alignItems(VerticalAlign.Center)
    .gesture(LongPressGesture({ repeat: false }).onAction(() => {
      this.copyNum(it.num);
    }))
  }

  @Builder AddSheet() {
    Stack({ alignContent: Alignment.Center }) {
      Column({ space: this.winW * 0.0200 }) {
        Text('添加号码')
          .fontSize(this.winW * 0.0400)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
          .width('100%')
        TextInput({ placeholder: '名称，如 物业', text: this.addName })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#2B2B2B')
          .height(this.winW * 0.1100)
          .onChange((v: string) => {
            this.addName = v;
          })
        TextInput({ placeholder: '号码', text: this.addNum })
          .type(InputType.PhoneNumber)
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#2B2B2B')
          .height(this.winW * 0.1100)
          .onChange((v: string) => {
            this.addNum = v;
          })
        Row() {
          Blank()
          Text('取消')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor('#CCCCCC')
            .padding({ left: this.winW * 0.0400, right: this.winW * 0.0400, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .onClick(() => {
              this.showAdd = false;
            })
          Text('添加')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT_SEMIBOLD)
            .fontColor('#FFFFFF')
            .backgroundColor(WP_ACCENT)
            .padding({ left: this.winW * 0.0550, right: this.winW * 0.0550, top: this.winW * 0.0200, bottom: this.winW * 0.0200 })
            .margin({ left: this.winW * 0.0200 })
            .onClick(() => {
              this.addEntry();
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

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        WpHeader({
          title: '114 查号',
          rightIcon: '＋',
          rightAction: () => {
            this.addName = '';
            this.addNum = '';
            this.showAdd = true;
          }
        })

        Row({ space: this.winW * 0.0200 }) {
          Text('⌕')
            .fontSize(this.winW * 0.0340)
            .fontColor(WP_DIM)
          TextInput({ placeholder: '搜索名称或号码', text: this.query })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0290)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#00000000')
            .layoutWeight(1)
            .height(this.winW * 0.1000)
            .onChange((v: string) => {
              this.query = v;
            })
          if (this.query.length > 0) {
            Text('✕')
              .fontSize(this.winW * 0.0280)
              .fontColor(WP_SUB)
              .padding(this.winW * 0.0150)
              .onClick(() => {
                this.query = '';
              })
          }
        }
        .width('100%')
        .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
        .alignItems(VerticalAlign.Center)

        if (this.query.length === 0) {
          this.TabBar()
        }

        if (this.results().length === 0) {
          Column() {
            Text(this.tab === 5 && this.query.length === 0 ? '还没有自定义号码' : '没有匹配的号码')
              .fontSize(this.winW * 0.0300)
              .fontFamily(UI_FONT)
              .fontColor(WP_SUB)
            if (this.tab === 5 && this.query.length === 0) {
              Text('点右上「＋」添加')
                .fontSize(this.winW * 0.0260)
                .fontFamily(UI_FONT)
                .fontColor(WP_DIM)
                .margin({ top: this.winW * 0.0150 })
            }
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.results(), (it: DirItem) => {
              ListItem() {
                Column() {
                  this.RowItem(it)
                  Column()
                    .width('100%')
                    .height(1)
                    .backgroundColor('#1A1A1A')
                    .margin({ left: this.winW * 0.0300 })
                }
              }
            }, (it: DirItem) => it.tag + it.name + it.num)
          }
          .layoutWeight(1)
          .width('100%')
          .scrollBar(BarState.Off)
        }

        Text('长按条目复制号码 · 拨号会打开系统电话应用')
          .fontSize(this.winW * 0.0240)
          .fontFamily(UI_FONT)
          .fontColor(WP_DIM)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: this.winW * 0.0150, bottom: this.winW * 0.0200 })
      }
      .width('100%')
      .height('100%')

      if (this.showAdd) {
        this.AddSheet()
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
