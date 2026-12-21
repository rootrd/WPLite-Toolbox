import { router } from '@kit.ArkUI';
import { WpIcon } from './WpIcon';
import { WP_TILE, WP_TEXT, WP_SUB } from '../theme/Theme';

/**
 * WP10 磁贴。正面：图标 + 标题（小磁贴只有居中图标，与 WP10 一致）。
 * 带 backBig / backTitle 的磁贴是动态磁贴（Live Tile）：按 flipTick 的节拍上下翻转，
 * 翻到背面显示实时数据（日期、未读数、上次结果……）。
 */
@Component
export struct WpTile {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop accent: string = WP_TILE;
  @Prop kind: string = 'apps';
  @Prop tileWidth: number = 196;
  @Prop tileHeight: number = 196;
  @Prop tileFill: boolean = false;
  @Prop large: boolean = false;
  @Prop small: boolean = false;
  @Prop iconSize: number = 0;
  @Prop target: string = '';
  onTap: () => void = () => {
  };
  onLong: () => void = () => {
  };
  // ---- 背面（动态磁贴）----
  @Prop backBig: string = '';
  @Prop backTitle: string = '';
  @Prop backSub: string = '';
  @Prop bigSize: number = 0;
  @Prop @Watch('onFlipTick') flipTick: number = 0;
  @Prop flipPeriod: number = 0;
  @Prop flipPhase: number = 0;
  @StorageProp('tileMotion') motion: string = 'flip';
  @Prop stackMode: boolean = false;
  onStackFlip: (dir: number) => void = (dir: number) => {
  };
  @State stackArmed: boolean = false;
  private stackTimer: number = -1;
  private stackPX: number = 0;
  private stackPY: number = 0;
  private stackMoved: boolean = false;
  @State alpha: number = 1;
  @State zoom: number = 1;
  @State slide: number = 0;
  @State pressed: boolean = false;
  @State backOn: boolean = false;
  @State angle: number = 0;
  private flipping: boolean = false;
  private longFired: boolean = false;

  private hasBack(): boolean {
    return this.flipPeriod > 0 && this.backBig.length > 0;
  }

  onFlipTick(): void {
    if (!this.hasBack() || this.flipTick <= 0) {
      return;
    }
    if (this.flipTick % this.flipPeriod === this.flipPhase) {
      this.flip();
    }
  }

  private flip(): void {
    if (this.flipping) {
      return;
    }
    this.flipping = true;
    const m: string = this.motion;
    if (m === 'none') {
      this.backOn = !this.backOn;
      this.flipping = false;
      return;
    }
    if (m === 'fade' || m === 'zoom' || m === 'card') {
      animateTo({
        duration: 150,
        curve: Curve.EaseIn,
        onFinish: () => {
          this.backOn = !this.backOn;
          if (m === 'zoom') {
            this.zoom = 0.72;
          } else if (m === 'card') {
            this.slide = 40;
          }
          animateTo({
            duration: 210,
            curve: Curve.EaseOut,
            onFinish: () => {
              this.flipping = false;
            }
          }, () => {
            this.alpha = 1;
            this.zoom = 1;
            this.slide = 0;
          });
        }
      }, () => {
        if (m === 'fade') {
          this.alpha = 0;
        } else if (m === 'zoom') {
          this.zoom = 0.72;
        } else {
          this.slide = -40;
        }
      });
      return;
    }
    animateTo({
      duration: 150,
      curve: Curve.EaseIn,
      onFinish: () => {
        this.backOn = !this.backOn;
        this.angle = -90;
        animateTo({
          duration: 210,
          curve: Curve.EaseOut,
          onFinish: () => {
            this.flipping = false;
          }
        }, () => {
          this.angle = 0;
        });
      }
    }, () => {
      this.angle = 90;
    });
  }

  private press(on: boolean): void {
    animateTo({ duration: on ? 70 : 130, curve: Curve.EaseOut }, () => {
      this.pressed = on;
    });
  }

  @Builder FrontFace() {
    if (this.small) {
      Stack({ alignContent: Alignment.Center }) {
        WpIcon({ kind: this.kind, iconSize: this.iconSize, bgColor: this.accent })
      }
      .width('100%')
      .height('100%')
    } else {
      Stack({ alignContent: Alignment.TopStart }) {
        WpIcon({
          kind: this.kind,
          iconSize: this.iconSize > 0 ? this.iconSize : (this.tileHeight > 120 ? 46 : 28),
          bgColor: this.accent
        })
          .margin({ left: 12, top: 12 })

        Column() {
          Blank()
          Text(this.title)
            .fontSize(this.large ? 20 : 14)
            .fontWeight(FontWeight.Medium)
            .fontColor(WP_TEXT)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.subtitle.length > 0) {
            Text(this.subtitle)
              .fontSize(11)
              .fontColor(WP_SUB)
              .margin({ top: 2 })
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(12)
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
    }
  }

  @Builder BackFace() {
    Column() {
      if (!this.small) {
        WpIcon({ kind: this.kind, iconSize: this.iconSize * 0.78, bgColor: this.accent })
          .margin({ left: 12, top: 12 })
      }
      Blank()
      if (this.backBig.length > 0) {
        Text(this.backBig)
          .fontSize(this.bigSize > 0 ? this.bigSize : 24)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      if (this.backTitle.length > 0) {
        Text(this.backTitle)
          .fontSize(this.small ? 11 : 14)
          .fontColor(WP_TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: this.small ? 1 : 3 })
      }
      if (this.backSub.length > 0) {
        Text(this.backSub)
          .fontSize(this.small ? 10 : 12)
          .fontColor(WP_SUB)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 1 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .padding(this.small ? 6 : 12)
    .width('100%')
    .height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.backOn) {
        this.BackFace()
      } else {
        this.FrontFace()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.accent)
    .rotate({
      x: this.motion === 'flipH' ? 0 : 1,
      y: this.motion === 'flipH' ? 1 : 0,
      z: 0,
      angle: this.angle,
      centerX: '50%',
      centerY: '50%',
      perspective: 700
    })
    .opacity(this.alpha)
    .translate({ y: this.slide })
    .scale({ x: this.pressed ? 0.97 : this.zoom, y: this.pressed ? 0.97 : this.zoom })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.longFired = false;
        this.press(true);
        if (this.stackMode) {
          this.stackArmed = false;
          this.stackMoved = false;
          if (event.touches.length > 0) {
            this.stackPX = event.touches[0].windowX;
            this.stackPY = event.touches[0].windowY;
          }
          this.stackTimer = setTimeout(() => {
            this.stackArmed = true;
          }, 150);
        }
      } else if (event.type === TouchType.Move) {
        if (this.stackMode && this.stackArmed && event.touches.length > 0) {
          const dx: number = event.touches[0].windowX - this.stackPX;
          const dy: number = event.touches[0].windowY - this.stackPY;
          if (Math.abs(dx) > 45 || Math.abs(dy) > 45) {
            this.stackMoved = true;
            this.onStackFlip(Math.abs(dx) >= Math.abs(dy) ? (dx > 0 ? 1 : -1) : (dy > 0 ? 1 : -1));
            this.stackPX = event.touches[0].windowX;
            this.stackPY = event.touches[0].windowY;
          }
        }
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.press(false);
        if (this.stackTimer >= 0) {
          clearTimeout(this.stackTimer);
          this.stackTimer = -1;
        }
        this.stackArmed = false;
      }
    })
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction((event: GestureEvent) => {
          this.longFired = true;
          this.onLong();
        })
    )
    .onClick(() => {
      if (this.stackMode && this.stackMoved) {
        this.stackMoved = false;
        return;
      }
      if (this.longFired) {
        this.longFired = false;
        return;
      }
      if (AppStorage.get<boolean>('startEditing') === true) {
        return;
      }
      if (this.target.length > 0) {
        AppStorage.setOrCreate<number>('waveTime', Date.now());
        setTimeout(() => {
          router.pushUrl({ url: this.target });
        }, 240);
      } else {
        this.onTap();
      }
    })
  }
}
