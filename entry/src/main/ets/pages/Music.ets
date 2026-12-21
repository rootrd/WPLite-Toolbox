import { display, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { media } from '@kit.MediaKit';
import { resourceManager } from '@kit.LocalizationKit';
import { WpHeader } from '../wp/components/WpHeader';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store } from '../core/Store';

class Track {
  name: string = '';
  path: string = '';
  builtIn: boolean = false;
  file: string = '';

  constructor(name: string, path: string, builtIn: boolean, file: string) {
    this.name = name;
    this.path = path;
    this.builtIn = builtIn;
    this.file = file;
  }
}

@Entry
@Component
struct MusicPage {
  @State winW: number = 360;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State tracks: Track[] = [];
  @State curIdx: number = -1;
  @State playing: boolean = false;
  @State posMs: number = 0;
  @State durMs: number = 0;
  private player: media.AVPlayer | undefined = undefined;

  aboutToAppear(): void {
    registerCalcFonts();
    Store.init(getContext(this) as common.Context);
    const d = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    this.tracks = [new Track('生日快乐（内置）', '', true, 'happy_birthday.wav'),
      new Track('小星星（内置）', '', true, 'twinkle.wav')];
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      this.scanAudio(ctx.filesDir, 0);
    } catch (e) {
    }
  }

  aboutToDisappear(): void {
    this.releasePlayer();
  }

  private scanAudio(dir: string, depth: number): void {
    if (depth > 5) {
      return;
    }
    try {
      const names: string[] = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        const p: string = dir + '/' + names[i];
        let isDir: boolean = false;
        try {
          isDir = fs.statSync(p).isDirectory();
        } catch (e) {
        }
        if (isDir) {
          this.scanAudio(p, depth + 1);
        } else {
          const l: string = names[i].toLowerCase();
          if (l.endsWith('.mp3') || l.endsWith('.wav') || l.endsWith('.m4a') || l.endsWith('.aac') || l.endsWith('.ogg')) {
            const next: Track[] = this.tracks.slice();
            next.push(new Track(names[i], p, false, ''));
            this.tracks = next;
          }
        }
      }
    } catch (e) {
    }
  }

  private fmt(ms: number): string {
    const s: number = Math.floor(ms / 1000);
    const m: number = Math.floor(s / 60);
    const ss: number = s % 60;
    return String(m) + ':' + (ss < 10 ? '0' + String(ss) : String(ss));
  }

  private releasePlayer(): void {
    const p: media.AVPlayer | undefined = this.player;
    this.player = undefined;
    if (p !== undefined) {
      try {
        p.stop();
      } catch (e) {
      }
      try {
        p.release();
      } catch (e) {
      }
    }
  }

  private async playTrack(i: number): Promise<void> {
    this.releasePlayer();
    const t: Track = this.tracks[i];
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const av: media.AVPlayer = await media.createAVPlayer();
      this.player = av;
      av.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          av.prepare();
        } else if (state === 'prepared') {
          this.durMs = av.duration;
          av.play();
        } else if (state === 'completed' || state === 'stopped') {
          this.playing = false;
          this.posMs = 0;
        }
      });
      av.on('timeUpdate', (time: number) => {
        this.posMs = time;
      });
      av.on('error', () => {
        this.playing = false;
      });
      if (t.builtIn) {
        const raw: resourceManager.RawFileDescriptor = await ctx.resourceManager.getRawFd('cortana/' + t.file);
        const fd: media.AVFileDescriptor = { fd: raw.fd, offset: raw.offset, length: raw.length };
        av.fdSrc = fd;
      } else {
        const st: fs.Stat = fs.statSync(t.path);
        const f = fs.openSync(t.path, fs.OpenMode.READ_ONLY);
        const fd: media.AVFileDescriptor = { fd: f.fd, offset: 0, length: st.size };
        av.fdSrc = fd;
      }
      this.curIdx = i;
      this.playing = true;
      this.posMs = 0;
    } catch (e) {
      promptAction.showToast({ message: '播放失败' });
    }
  }

  private togglePlay(): void {
    const p: media.AVPlayer | undefined = this.player;
    if (p === undefined) {
      if (this.tracks.length > 0) {
        this.playTrack(0);
      }
      return;
    }
    if (this.playing) {
      try {
        p.pause();
      } catch (e) {
      }
      this.playing = false;
    } else {
      try {
        p.play();
      } catch (e) {
      }
      this.playing = true;
    }
  }

  build() {
    Column() {
      WpStatusBar()
      WpHeader({ title: '音乐' })

      Column() {
        Text(this.curIdx >= 0 ? this.tracks[this.curIdx].name : '没有正在播放的曲目')
          .fontSize(this.winW * 0.0400)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Progress({ value: this.posMs, total: this.durMs > 0 ? this.durMs : 1, type: ProgressType.Linear })
          .width('100%')
          .color(WP_ACCENT)
          .margin({ top: this.winW * 0.0200 })
        Row() {
          Text(this.fmt(this.posMs))
            .fontSize(this.winW * 0.0240)
            .fontColor(WP_SUB)
          Blank()
          Text(this.fmt(this.durMs))
            .fontSize(this.winW * 0.0240)
            .fontColor(WP_SUB)
        }
        .width('100%')
        Row({ space: this.winW * 0.0200 }) {
          Text('\uE892')
            .fontFamily('SegoeMDL2')
            .fontSize(this.winW * 0.0400)
            .fontColor(WP_TEXT)
            .width(this.winW * 0.1600)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              if (this.tracks.length > 0) {
                const i: number = this.curIdx > 0 ? this.curIdx - 1 : this.tracks.length - 1;
                this.playTrack(i);
              }
            })
          Text(this.playing ? '\uE769' : '\uE768')
            .fontFamily('SegoeMDL2')
            .fontSize(this.winW * 0.0500)
            .fontColor(WP_TEXT)
            .width(this.winW * 0.2000)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.togglePlay();
            })
          Text('\uE893')
            .fontFamily('SegoeMDL2')
            .fontSize(this.winW * 0.0400)
            .fontColor(WP_TEXT)
            .width(this.winW * 0.1600)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              if (this.tracks.length > 0) {
                this.playTrack((this.curIdx + 1) % this.tracks.length);
              }
            })
        }
        .margin({ top: this.winW * 0.0200 })
      }
      .width('100%')
      .padding(this.winW * 0.0300)
      .backgroundColor(WP_TILE)

      Text('曲目（把 .mp3 / .wav 放进「文件」也能在这里播）')
        .fontSize(this.winW * 0.0240)
        .fontColor(WP_SUB)
        .width('100%')
        .padding({ left: this.winW * 0.0300, top: this.winW * 0.0250, bottom: this.winW * 0.0100 })

      List() {
        ForEach(this.tracks, (t: Track, i: number) => {
          ListItem() {
            Row() {
              Text(i === this.curIdx ? (this.playing ? '\uE768' : '\uE769') : '\uE8D6')
                .fontFamily('SegoeMDL2')
                .fontSize(this.winW * 0.0340)
                .fontColor(i === this.curIdx ? WP_ACCENT : WP_SUB)
                .width(this.winW * 0.0800)
              Text(t.name)
                .fontSize(this.winW * 0.0320)
                .fontColor(WP_TEXT)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
            .backgroundColor(i === this.curIdx ? '#14374F' : WP_TILE)
            .onClick(() => {
              this.playTrack(i);
            })
          }
        }, (t: Track, i: number) => String(i) + t.name + t.path)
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
