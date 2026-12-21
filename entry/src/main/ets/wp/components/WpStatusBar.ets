import { router } from '@kit.ArkUI';
import { batteryInfo } from '@kit.BasicServicesKit';

/**
 * WP10 状态栏（照 WPLite 的实现搬过来）
 * 左侧：信号格 + 5G；右侧：电池 + 时间（WP10 的时间在右上角）。
 * 时间和电量是实时读的：每隔 10 秒刷新一次，电量取 batteryInfo.batterySOC。
 */
@Component
export struct WpStatusBar {
  @State time: string = '';
  @State level: number = 100;
  private timer: number = -1;

  aboutToAppear(): void {
    this.refresh();
    this.timer = setInterval(() => {
      this.refresh();
    }, 10000);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private refresh(): void {
    const d: Date = new Date();
    const h: number = d.getHours();
    const m: number = d.getMinutes();
    this.time = String(h) + ':' + (m < 10 ? '0' + String(m) : String(m));
    try {
      const v: number = batteryInfo.batterySOC;
      if (v >= 0 && v <= 100) {
        this.level = v;
      }
    } catch (e) {
      // 读不到就保持上一次的电量
    }
  }

  private fillW(): number {
    const w: number = (21 - 5) * this.level / 100;
    return w < 2 ? 2 : w;
  }

  @Builder Bars() {
    Row({ space: 2 }) {
      Row() {
      }
      .width(2.5)
      .height(4)
      .backgroundColor('#CFCFCF')

      Row() {
      }
      .width(2.5)
      .height(6)
      .backgroundColor('#CFCFCF')

      Row() {
      }
      .width(2.5)
      .height(8)
      .backgroundColor('#CFCFCF')

      Row() {
      }
      .width(2.5)
      .height(10)
      .backgroundColor('#CFCFCF')
    }
    .width(16)
    .height(10)
    .alignItems(VerticalAlign.Bottom)
  }

  @Builder Battery() {
    Row({ space: 1.5 }) {
      Stack({ alignContent: Alignment.Start }) {
        Row() {
        }
        .width(21)
        .height(11)
        .border({ width: 1.5, color: '#CFCFCF' })
        .borderRadius(2)

        Row() {
        }
        .width(this.fillW())
        .height(6)
        .backgroundColor('#CFCFCF')
        .borderRadius(1)
        .margin({ left: 2.5 })
      }
      .width(21)
      .height(11)

      Row() {
      }
      .width(2)
      .height(5)
      .backgroundColor('#CFCFCF')
      .borderRadius(1)
    }
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Row() {
      Row({ space: 5 }) {
        this.Bars()
        Text('5G')
          .fontSize(10)
          .fontColor('#CFCFCF')
      }
      .alignItems(VerticalAlign.Bottom)

      Blank()

      Row({ space: 5 }) {
        this.Battery()
        Text(this.time)
          .fontSize(13)
          .fontColor('#CFCFCF')
      }
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height(27)
    .padding({ left: 12, right: 12, top: 3 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      router.pushUrl({ url: 'pages/ActionCenter' });
    })
  }
}
