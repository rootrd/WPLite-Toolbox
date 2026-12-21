import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { http } from '@kit.NetworkKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

interface WxGeo {
  name: string;
  latitude: number;
  longitude: number;
}

interface WxGeoResp {
  results?: WxGeo[];
}

interface WxCur {
  temperature_2m: number;
  apparent_temperature: number;
  relative_humidity_2m: number;
  weather_code: number;
  wind_speed_10m: number;
}

interface WxDaily {
  time: string[];
  temperature_2m_max: number[];
  temperature_2m_min: number[];
  weather_code: number[];
}

interface WxResp {
  current: WxCur;
  daily: WxDaily;
}

class WxDay {
  wk: string = '';
  code: number = 0;
  hi: number = 0;
  lo: number = 0;

  constructor(wk: string, code: number, hi: number, lo: number) {
    this.wk = wk;
    this.code = code;
    this.hi = hi;
    this.lo = lo;
  }
}

@Entry
@Component
struct WeatherPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State city: string = '北京';
  @State query: string = '';
  @State loading: boolean = false;
  @State errText: string = '';
  @State hasData: boolean = false;
  @State temp: number = 0;
  @State feels: number = 0;
  @State hum: number = 0;
  @State wind: number = 0;
  @State code: number = 0;
  @State hi: number = 0;
  @State lo: number = 0;
  @State days: WxDay[] = [];
  @State unitF: boolean = false;

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    this.unitF = Store.getNum('cortana.wxunit', 0) === 1;
    const c: string = Store.getStr('cortana.wxcity', '').trim();
    this.city = c.length > 0 ? c : '北京';
    this.query = this.city;
    const cache: string = Store.getStr('weather.cache', '');
    if (cache.length > 0) {
      try {
        const w: WxResp = JSON.parse(cache) as WxResp;
        this.applyResp(w);
        this.hasData = true;
      } catch (e) {
      }
    }
    this.fetch(this.city);
  }

  private weatherText(code: number): string {
    if (code === 0) {
      return '晴';
    }
    if (code === 1 || code === 2) {
      return '多云';
    }
    if (code === 3) {
      return '阴';
    }
    if (code === 45 || code === 48) {
      return '雾';
    }
    if (code >= 51 && code <= 57) {
      return '毛毛雨';
    }
    if (code >= 61 && code <= 67) {
      return '雨';
    }
    if (code >= 71 && code <= 77) {
      return '雪';
    }
    if (code >= 80 && code <= 82) {
      return '阵雨';
    }
    if (code === 85 || code === 86) {
      return '阵雪';
    }
    if (code >= 95) {
      return '雷暴';
    }
    return '—';
  }

  private async httpGetText(url: string): Promise<string> {
    const req: http.HttpRequest = http.createHttp();
    try {
      const resp: http.HttpResponse = await req.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: 8000,
        readTimeout: 12000
      });
      if (resp.responseCode === 200 && typeof resp.result === 'string') {
        return resp.result as string;
      }
      throw new Error('HTTP ' + resp.responseCode);
    } finally {
      req.destroy();
    }
  }

  private applyResp(w: WxResp): void {
    this.temp = Math.round(w.current.temperature_2m);
    this.feels = Math.round(w.current.apparent_temperature);
    this.hum = Math.round(w.current.relative_humidity_2m);
    this.wind = Math.round(w.current.wind_speed_10m * 10) / 10;
    this.code = w.current.weather_code;
    this.hi = Math.round(w.daily.temperature_2m_max[0]);
    this.lo = Math.round(w.daily.temperature_2m_min[0]);
    const wd: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    const arr: WxDay[] = [];
    for (let i = 0; i < w.daily.time.length; i++) {
      const dd: Date = new Date(w.daily.time[i] + 'T00:00:00');
      const name: string = i === 0 ? '今天' : (i === 1 ? '明天' : wd[dd.getDay()]);
      arr.push(new WxDay(name, w.daily.weather_code[i], Math.round(w.daily.temperature_2m_max[i]),
        Math.round(w.daily.temperature_2m_min[i])));
    }
    this.days = arr;
  }

  private async fetch(city: string): Promise<void> {
    const name: string = city.trim();
    if (name.length === 0 || this.loading) {
      return;
    }
    this.loading = true;
    this.errText = '';
    try {
      const gu: string = 'https://geocoding-api.open-meteo.com/v1/search?name=' + encodeURIComponent(name) +
        '&count=1&language=zh&format=json';
      const gt: string = await this.httpGetText(gu);
      const g: WxGeoResp = JSON.parse(gt) as WxGeoResp;
      if (g.results === undefined || g.results.length === 0) {
        this.errText = '没找到城市「' + name + '」，换个写法试试。';
        this.loading = false;
        return;
      }
      const geo: WxGeo = g.results[0];
      let fu: string = 'https://api.open-meteo.com/v1/forecast?latitude=' + geo.latitude + '&longitude=' + geo.longitude +
        '&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m' +
        '&daily=temperature_2m_max,temperature_2m_min,weather_code&timezone=auto&forecast_days=7';
      if (this.unitF) {
        fu += '&temperature_unit=fahrenheit&wind_speed_unit=mph';
      }
      const wt: string = await this.httpGetText(fu);
      const w: WxResp = JSON.parse(wt) as WxResp;
      this.applyResp(w);
      this.city = geo.name;
      this.hasData = true;
      Store.setStr('weather.cache', wt);
      Store.setStr('weather.brief', this.city + '|' + String(this.temp) + '|' + this.weatherText(this.code));
    } catch (e) {
      this.errText = '天气查询失败，请检查网络后再试。';
    }
    this.loading = false;
  }

  private submit(): void {
    const q: string = this.query.trim();
    if (q.length === 0) {
      promptAction.showToast({ message: '先输入城市名' });
      return;
    }
    this.city = q;
    this.fetch(q);
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        WpHeader({ title: '天气' })
        Row() {
          TextInput({ text: this.query, placeholder: '输入城市，如 北京' })
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#1A1A1A')
            .layoutWeight(1)
            .onChange((v: string) => {
              this.query = v;
            })
            .onSubmit(() => {
              this.submit();
            })
          Text('查询')
            .fontSize(this.winW * 0.0320)
            .fontColor(WP_ACCENT)
            .padding({ left: this.winW * 0.0250 })
            .onClick(() => {
              this.submit();
            })
        }
        .width('100%')
        .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, bottom: this.winW * 0.0150 })

        if (this.errText.length > 0) {
          Text(this.errText)
            .fontSize(this.winW * 0.0280)
            .fontColor('#FF8A8A')
            .width('100%')
            .padding({ left: this.winW * 0.0300, bottom: this.winW * 0.0100 })
        }

        if (this.loading && !this.hasData) {
          Text('正在获取天气…')
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_SUB)
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: this.winW * 0.1000 })
        } else if (this.hasData) {
          Scroll() {
            Column() {
              Text(this.city)
                .fontSize(this.winW * 0.0600)
                .fontWeight(FontWeight.Lighter)
                .fontColor(WP_TEXT)
              Text(String(this.temp) + (this.unitF ? '°F' : '°C'))
                .fontSize(this.winW * 0.2000)
                .fontWeight(FontWeight.Lighter)
                .fontColor(WP_TEXT)
              Text(this.weatherText(this.code) + '　最高 ' + String(this.hi) + '°　最低 ' + String(this.lo) + '°')
                .fontSize(this.winW * 0.0320)
                .fontColor(WP_SUB)

              Row() {
                Column() {
                  Text('体感')
                    .fontSize(this.winW * 0.0240)
                    .fontColor(WP_SUB)
                  Text(String(this.feels) + '°')
                    .fontSize(this.winW * 0.0420)
                    .fontColor(WP_TEXT)
                }
                .layoutWeight(1)
                Column() {
                  Text('湿度')
                    .fontSize(this.winW * 0.0240)
                    .fontColor(WP_SUB)
                  Text(String(this.hum) + '%')
                    .fontSize(this.winW * 0.0420)
                    .fontColor(WP_TEXT)
                }
                .layoutWeight(1)
                Column() {
                  Text('风速')
                    .fontSize(this.winW * 0.0240)
                    .fontColor(WP_SUB)
                  Text(String(this.wind) + (this.unitF ? ' mph' : ' km/h'))
                    .fontSize(this.winW * 0.0420)
                    .fontColor(WP_TEXT)
                }
                .layoutWeight(1)
              }
              .width('100%')
              .padding({ top: this.winW * 0.0200, bottom: this.winW * 0.0200 })

              Text('未来 7 天')
                .fontSize(this.winW * 0.0300)
                .fontColor(WP_SUB)
                .width('100%')
                .margin({ top: this.winW * 0.0150, bottom: this.winW * 0.0080 })

              ForEach(this.days, (d: WxDay, i: number) => {
                Row() {
                  Text(d.wk)
                    .fontSize(this.winW * 0.0300)
                    .fontColor(WP_TEXT)
                    .width(this.winW * 0.1400)
                  Text(this.weatherText(d.code))
                    .fontSize(this.winW * 0.0300)
                    .fontColor(WP_SUB)
                    .layoutWeight(1)
                  Text(String(d.lo) + '°  ~  ' + String(d.hi) + '°')
                    .fontSize(this.winW * 0.0300)
                    .fontColor(WP_TEXT)
                }
                .width('100%')
                .padding({ top: this.winW * 0.0120, bottom: this.winW * 0.0120 })
                .border({ width: { bottom: 1 }, color: '#222222' })
              }, (d: WxDay, i: number) => String(i) + d.wk + String(d.hi))

              Text('天气数据来自 Open-Meteo · 更新于设置里的天气单位（摄氏/华氏）')
                .fontSize(this.winW * 0.0220)
                .fontColor(WP_DIM)
                .width('100%')
                .padding({ top: this.winW * 0.0250, bottom: this.winW * 0.0200 })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
          }
          .layoutWeight(1)
          .width('100%')
          .scrollBar(BarState.Off)
          .align(Alignment.TopStart)
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.botInset })
    .backgroundColor(WP_BG)
  }
}
