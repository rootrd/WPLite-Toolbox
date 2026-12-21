import { CompiledExpression, autoRange, compileExpression } from '../core/Plotter';
import { UI_FONT } from '../common/Fonts';

@Component
export struct GraphView {
  @Prop isDark: boolean = true;
  @Prop bodyW: number = 360;
  @Prop bodyH: number = 560;
  @State expr: string = 'sin(x)';
  @State errText: string = '';
  @State okText: string = '';
  @State span: number = 10;
  private compiled: CompiledExpression = compileExpression('sin(x)');
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private textColor(): string {
    return this.isDark ? '#FFFFFF' : '#1A1A1A';
  }

  private mutedColor(): string {
    return this.isDark ? '#8C8C8C' : '#999999';
  }

  private gridColor(): string {
    return this.isDark ? '#333333' : '#E2E2E2';
  }

  private accentColor(): string {
    return this.isDark ? '#4CC2FF' : '#0078D7';
  }

  private bgColor(): string {
    return this.isDark ? '#202020' : '#F3F3F3';
  }

  private recompile(): void {
    this.compiled = compileExpression(this.expr);
    this.errText = this.compiled.ok ? '' : this.compiled.error;
    this.okText = this.compiled.ok ? 'y = ' + this.expr : '';
    this.draw();
  }

  private fmt(v: number): string {
    if (!isFinite(v)) {
      return '--';
    }
    const a: number = v < 0 ? -v : v;
    if (a !== 0 && (a < 0.001 || a > 99999)) {
      return v.toExponential(1);
    }
    return String(Math.round(v * 100) / 100);
  }

  private draw(): void {
    const c: CanvasRenderingContext2D = this.ctx;
    const w: number = c.width;
    const h: number = c.height;
    if (w <= 1 || h <= 1) {
      return;
    }
    c.clearRect(0, 0, w, h);
    c.fillStyle = this.bgColor();
    c.fillRect(0, 0, w, h);
    const x0: number = -this.span;
    const x1: number = this.span;
    const n: number = 321;
    const xs: number[] = [];
    const ys: number[] = [];
    for (let i = 0; i < n; i++) {
      const x: number = x0 + (x1 - x0) * i / (n - 1);
      xs.push(x);
      ys.push(this.compiled.ok ? this.compiled.eval(x) : NaN);
    }
    let yMin: number = -10;
    let yMax: number = 10;
    if (this.compiled.ok) {
      const r: number[] = autoRange(ys);
      yMin = r[0];
      yMax = r[1];
    }
    if (!(yMax > yMin)) {
      yMin = -10;
      yMax = 10;
    }
    const padL: number = 34;
    const padB: number = 18;
    const plotW: number = w - padL - 6;
    const plotH: number = h - padB - 6;
    const mapX = (x: number): number => padL + (x - x0) / (x1 - x0) * plotW;
    const mapY = (y: number): number => 6 + plotH - (y - yMin) / (yMax - yMin) * plotH;

    c.lineWidth = 1;
    c.strokeStyle = this.gridColor();
    for (let i = 0; i <= 4; i++) {
      const gx: number = padL + plotW * i / 4;
      c.beginPath();
      c.moveTo(gx, 6);
      c.lineTo(gx, 6 + plotH);
      c.stroke();
      const gy: number = 6 + plotH * i / 4;
      c.beginPath();
      c.moveTo(padL, gy);
      c.lineTo(padL + plotW, gy);
      c.stroke();
    }

    c.strokeStyle = this.mutedColor();
    c.lineWidth = 1.4;
    if (yMin <= 0 && yMax >= 0) {
      const ay: number = mapY(0);
      c.beginPath();
      c.moveTo(padL, ay);
      c.lineTo(padL + plotW, ay);
      c.stroke();
    }
    const ax: number = mapX(0);
    c.beginPath();
    c.moveTo(ax, 6);
    c.lineTo(ax, 6 + plotH);
    c.stroke();

    if (this.compiled.ok) {
      c.strokeStyle = this.accentColor();
      c.lineWidth = Math.max(1.6, this.bodyW * 0.0045);
      let pen: boolean = false;
      for (let i = 0; i < n; i++) {
        const y: number = ys[i];
        if (!isFinite(y) || y > yMin + (yMax - yMin) * 20 || y < yMin - (yMax - yMin) * 20) {
          pen = false;
          continue;
        }
        const px: number = mapX(xs[i]);
        const py: number = mapY(y);
        if (!pen) {
          c.beginPath();
          c.moveTo(px, py);
          pen = true;
        } else {
          c.lineTo(px, py);
        }
      }
      c.stroke();
    }

    c.fillStyle = this.mutedColor();
    c.font = '10vp sans-serif';
    c.textAlign = 'right';
    c.textBaseline = 'middle';
    c.fillText(this.fmt(yMax), padL - 3, 10);
    c.fillText(this.fmt(yMin), padL - 3, 6 + plotH - 4);
    c.textAlign = 'left';
    c.textBaseline = 'top';
    c.fillText(this.fmt(x0), padL + 2, 6 + plotH + 3);
    c.textAlign = 'right';
    c.fillText(this.fmt(x1), padL + plotW, 6 + plotH + 3);
  }

  build() {
    Column() {
      Row() {
        Text('y =')
          .fontSize(Math.max(13, this.bodyW * 0.036)).fontFamily(UI_FONT)
          .fontColor(this.mutedColor())
          .margin({ right: 6 })
        TextInput({ text: this.expr, placeholder: 'sin(x)' })
          .fontSize(Math.max(14, this.bodyW * 0.038)).fontFamily(UI_FONT)
          .fontColor(this.textColor())
          .backgroundColor(this.bgColor())
          .layoutWeight(1)
          .height(Math.max(38, this.bodyW * 0.1))
          .borderRadius(9)
          .type(InputType.Normal)
          .onChange((v: string) => {
            this.expr = v;
            this.recompile();
          })
        Text('\u2713')
          .fontSize(Math.max(14, this.bodyW * 0.04)).fontFamily(UI_FONT)
          .fontColor(this.accentColor())
          .padding({ left: 10, right: 4 })
          .onClick(() => {
            this.recompile();
          })
      }
      .width('100%')
      .padding({ left: 8, right: 8, top: 6, bottom: 4 })
      .alignItems(VerticalAlign.Center)

      Stack() {
        Canvas(this.ctx)
          .width('100%')
          .height('100%')
          .onReady(() => {
            this.draw();
          })
        if (this.errText !== '') {
          Text(this.errText)
            .fontSize(Math.max(12, this.bodyW * 0.03)).fontFamily(UI_FONT)
            .fontColor('#FF99A4')
            .backgroundColor('#00000000')
            .padding(10)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .margin({ left: 8, right: 8 })
      .clip(true)

      Row() {
        Text('\u21BA')
          .fontSize(Math.max(15, this.bodyW * 0.04)).fontFamily(UI_FONT)
          .fontColor(this.mutedColor())
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .height('100%')
          .onClick(() => {
            this.span = 10;
            this.draw();
          })
        Text('\u2212')
          .fontSize(Math.max(15, this.bodyW * 0.045)).fontFamily(UI_FONT)
          .fontColor(this.textColor())
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .height('100%')
          .onClick(() => {
            this.span = Math.min(200, this.span * 1.25);
            this.draw();
          })
        Text('+')
          .fontSize(Math.max(15, this.bodyW * 0.045)).fontFamily(UI_FONT)
          .fontColor(this.textColor())
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .height('100%')
          .onClick(() => {
            this.span = Math.max(0.5, this.span / 1.25);
            this.draw();
          })
      }
      .width('100%')
      .height(Math.max(40, this.bodyW * 0.09))
      .backgroundColor(this.bgColor())
    }
    .width(this.bodyW)
    .height(this.bodyH)
  }
}