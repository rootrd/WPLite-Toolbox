import { display, promptAction, router } from '@kit.ArkUI';
import { common, Want, abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { speechRecognizer, textToSpeech } from '@kit.CoreSpeechKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { http } from '@kit.NetworkKit';
import { media } from '@kit.MediaKit';
import { resourceManager } from '@kit.LocalizationKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { WpStatusBar } from '../wp/components/WpStatusBar';
import { registerCalcFonts, UI_FONT, UI_FONT_SEMIBOLD } from '../common/Fonts';
import { WP_ACCENT, WP_BG, WP_TILE, WP_TEXT, WP_SUB, WP_DIM } from '../wp/theme/Theme';
import { Store, pad2 } from '../core/Store';

class Msg {
  me: boolean;
  text: string;

  constructor(me: boolean, text: string) {
    this.me = me;
    this.text = text;
  }
}

class CdEvent {
  day: string = '';
  start: string = '';
  end: string = '';
  title: string = '';
  note: string = '';
}

class PbParams {
  q: string = '';
}

class RouteHit {
  page: string;
  label: string;

  constructor(page: string, label: string) {
    this.page = page;
    this.label = label;
  }
}

class CdTask {
  text: string = '';
  done: boolean = false;

  constructor(text: string, done: boolean) {
    this.text = text;
    this.done = done;
  }
}

class CdCollection {
  name: string = '';
  items: string[] = [];

  constructor(name: string) {
    this.name = name;
  }
}

class CdAction {
  trigger: string = '';
  reply: string = '';

  constructor(trigger: string, reply: string) {
    this.trigger = trigger;
    this.reply = reply;
  }
}

interface WxGeo {
  name: string;
  latitude: number;
  longitude: number;
  country?: string;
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
  temperature_2m_max: number[];
  temperature_2m_min: number[];
  weather_code: number[];
}

interface WxResp {
  current: WxCur;
  daily: WxDaily;
}

interface AiMessage {
  role: string;
  content: string;
}

interface AiReqBody {
  model: string;
  messages: AiMessage[];
}

interface AiChoice {
  message: AiMessage;
}

interface AiResp {
  choices?: AiChoice[];
}


const CORTANA_TIPS: string[] = ['现在几点？', '今天有什么日程？', '讲个笑话', '唱生日歌', '北京天气', '计算 (1+2)*3^2', '打开日历', '查 12306', '你好'];

const CORTANA_JOKES: string[] = [
  '为什么数学书总是很忧郁？因为它有太多问题。',
  '为什么鸡蛋从不讲笑话？因为它们会把壳笑破。',
  '什么东西越洗越脏？水。',
  '什么人一年只工作一天？圣诞老人。',
  '为什么自行车自己站不稳？因为它只有两个轮子，太累了。',
  '什么东西天气越热，它爬得越高？温度计。',
  '小明爸爸有三个儿子：大毛、二毛，三儿子叫什么？小明。',
  '为什么企鹅不怕冷？因为它穿着燕尾服。',
  '什么水果最爱说话？话梅。',
  '什么东西有头有尾，却没有身体？硬币。',
  '为什么蘑菇总被邀请去派对？因为它们是很棒的“真菌（真君）”。',
  '为什么番茄红了？因为它看见了沙拉酱。',
  '老师问：一加一等于几？小明说：等于二。老师说：不错，奖励你两分。' 
];
const UNKNOWN_REPLY: string = '这个我还不会。试试：现在几点 / 今天有什么日程 / 计算 12*8 / 打开日历。';

const V_HOME: number = 0;
const V_RESULTS: number = 1;
const V_NOTEBOOK: number = 2;
const V_SETTINGS: number = 3;
const V_NOTES: number = 4;
const V_TASKS: number = 5;
const V_MYDAY: number = 6;
const V_ABOUTME: number = 7;
const V_COLLECTIONS: number = 8;

const CT_TAG: string = 'Cortana';

@Entry
@Component
struct CortanaPage {
  @State winW: number = 360;
  @State winH: number = 800;
  @State topInset: number = 0;
  @State botInset: number = 0;
  @State msgs: Msg[] = [];
  @State draft: string = '';
  @State thinking: boolean = false;
  @State view: number = 0;
  @State tipsOpen: boolean = false;
  @State menuOpen: boolean = false;
  @State scope: number = 2;
  @State orbSrc: string = 'cortana/circle_idle_start.gif';
  @State heard: string = '';
  @State listening: boolean = false;
  @State stSpeak: boolean = true;
  @State stSuggest: boolean = true;
  @State stLetters: boolean = false;
  @State stVoice: boolean = true;
  @State stSounds: boolean = true;
  @State stEngine: number = 0;
  @State stSideAccent: boolean = false;
  @State stGreet: number = 0;
  @State stSkin: number = 0;
  @State stAi: boolean = false;
  @State aiUrl: string = '';
  @State aiKey: string = '';
  @State aiModel: string = '';
  @State aiSys: string = '';
  @State wxCity: string = '';
  @State wxUnit: number = 0;
  @State customActs: CdAction[] = [];
  @State caTrigger: string = '';
  @State caReply: string = '';
  @State specialOn: boolean = false;
  @State specialSrc: string = '';
  @State myName: string = '';
  @State nbTab: number = 0;
  @State notes: string = '';
  @State tasks: CdTask[] = [];
  @State taskInput: string = '';
  @State collections: CdCollection[] = [];
  @State colInput: string = '';
  @State colItemInput: string = '';
  @State colOpen: string = '';
  private asr: speechRecognizer.SpeechRecognitionEngine | undefined = undefined;
  private tts: textToSpeech.TextToSpeechEngine | undefined = undefined;
  private sid: string = '';
  private songPlayer: media.AVPlayer | undefined = undefined;
  private jokeIdx: number = -1;
  private noSpeakOnce: boolean = false;
  private scroller: Scroller = new Scroller();
  private inputCtl: TextInputController = new TextInputController();
  private exprSrc: string = '';
  private exprPos: number = 0;
  private orbAlive: boolean = false;
  private orbTimer: number = -1;

  aboutToAppear(): void {
    registerCalcFonts();
    const d: display.Display = display.getDefaultDisplaySync();
    this.winW = px2vp(d.width);
    this.winH = px2vp(d.height);
    this.topInset = px2vp(AppStorage.get<number>('topInsetPx') ?? 0);
    this.botInset = px2vp(AppStorage.get<number>('botInsetPx') ?? 0);
    Store.init(getContext(this) as common.Context);
    this.loadSettings();
    this.msgs = [];
    this.orbAlive = true;
    this.startIdleOrb();
  }

  aboutToDisappear(): void {
    this.orbAlive = false;
    this.clearOrbTimer();
    try {
      if (this.asr !== undefined) {
        this.asr.shutdown();
      }
    } catch (e) {
    }
    this.asr = undefined;
    try {
      if (this.tts !== undefined) {
        this.tts.shutdown();
      }
    } catch (e) {
    }
    this.tts = undefined;
  }

  onBackPress(): boolean {
    if (this.view !== V_HOME) {
      this.goBack();
      return true;
    }
    return false;
  }

  // ---------- 设置 / 笔记 / 任务 / 收藏（preferences） ----------

  private loadSettings(): void {
    this.stSpeak = Store.getBool('cortana.speak', true);
    this.stSuggest = Store.getBool('cortana.suggest', true);
    this.stLetters = Store.getBool('cortana.letters', false);
    this.stVoice = Store.getBool('cortana.voice', true);
    this.stSounds = Store.getBool('cortana.sounds', true);
    this.stEngine = Store.getNum('cortana.engine', 0);
    this.stSideAccent = Store.getBool('cortana.sideaccent', false);
    this.stGreet = Store.getNum('cortana.greet', 0);
    this.myName = Store.getStr('cortana.name', '');
    this.notes = Store.getStr('cortana.notes', '');
    this.stSkin = Store.getNum('cortana.skin', 0);
    this.stAi = Store.getBool('cortana.ai', false);
    this.aiUrl = Store.getStr('cortana.aiurl', '');
    this.aiKey = Store.getStr('cortana.aikey', '');
    this.aiModel = Store.getStr('cortana.aimodel', '');
    this.aiSys = Store.getStr('cortana.aisys', '');
    this.wxCity = Store.getStr('cortana.wxcity', '');
    this.wxUnit = Store.getNum('cortana.wxunit', 0);
    try {
      const raw3: string = Store.getStr('cortana.actions', '');
      if (raw3.length > 0) {
        this.customActs = JSON.parse(raw3) as CdAction[];
      }
    } catch (e) {
    }
    try {
      const raw: string = Store.getStr('cortana.tasks', '');
      if (raw.length > 0) {
        this.tasks = JSON.parse(raw) as CdTask[];
      }
    } catch (e) {
    }
    try {
      const raw2: string = Store.getStr('cortana.collections', '');
      if (raw2.length > 0) {
        this.collections = JSON.parse(raw2) as CdCollection[];
      }
    } catch (e) {
    }
  }

  private saveTasks(): void {
    Store.setStr('cortana.tasks', JSON.stringify(this.tasks));
  }

  private saveCollections(): void {
    Store.setStr('cortana.collections', JSON.stringify(this.collections));
  }

  private addTask(): void {
    const t: string = this.taskInput.trim();
    if (t.length === 0) {
      return;
    }
    const next: CdTask[] = this.tasks.slice();
    next.unshift(new CdTask(t, false));
    this.tasks = next;
    this.taskInput = '';
    this.saveTasks();
  }

  private toggleTask(i: number): void {
    if (i < 0 || i >= this.tasks.length) {
      return;
    }
    const next: CdTask[] = this.tasks.slice();
    next[i] = new CdTask(this.tasks[i].text, !this.tasks[i].done);
    this.tasks = next;
    this.saveTasks();
  }

  private removeTask(i: number): void {
    if (i < 0 || i >= this.tasks.length) {
      return;
    }
    const next: CdTask[] = this.tasks.slice();
    next.splice(i, 1);
    this.tasks = next;
    this.saveTasks();
  }

  private addCustomAction(): void {
    const tr: string = this.caTrigger.trim();
    const rp: string = this.caReply.trim();
    if (tr.length === 0 || rp.length === 0) {
      return;
    }
    const next: CdAction[] = this.customActs.slice();
    next.push(new CdAction(tr, rp));
    this.customActs = next;
    this.caTrigger = '';
    this.caReply = '';
    Store.setStr('cortana.actions', JSON.stringify(this.customActs));
  }

  private removeCustomAction(i: number): void {
    if (i < 0 || i >= this.customActs.length) {
      return;
    }
    const next: CdAction[] = this.customActs.slice();
    next.splice(i, 1);
    this.customActs = next;
    Store.setStr('cortana.actions', JSON.stringify(this.customActs));
  }

  private createCollection(): void {
    const nm: string = this.colInput.trim();
    if (nm.length === 0) {
      return;
    }
    for (let i = 0; i < this.collections.length; i++) {
      if (this.collections[i].name === nm) {
        this.colInput = '';
        return;
      }
    }
    const next: CdCollection[] = this.collections.slice();
    next.push(new CdCollection(nm));
    this.collections = next;
    this.colInput = '';
    this.saveCollections();
  }

  private addColItem(): void {
    const text: string = this.colItemInput.trim();
    if (text.length === 0) {
      return;
    }
    for (let i = 0; i < this.collections.length; i++) {
      if (this.collections[i].name === this.colOpen) {
        const nc: CdCollection = new CdCollection(this.collections[i].name);
        nc.items = this.collections[i].items.slice();
        nc.items.push(text);
        const arr: CdCollection[] = this.collections.slice();
        arr[i] = nc;
        this.collections = arr;
        this.colItemInput = '';
        this.saveCollections();
        return;
      }
    }
  }

  // ---------- 语音：鸿蒙 Core Speech Kit（识别 + 朗读） ----------

  private async askMic(): Promise<boolean> {
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const am: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const perms: Permissions[] = ['ohos.permission.MICROPHONE'];
      const res = await am.requestPermissionsFromUser(ctx, perms);
      return res.authResults.length > 0 && res.authResults[0] === 0;
    } catch (e) {
      return false;
    }
  }

  private makeListener(): speechRecognizer.RecognitionListener {
    const listener: speechRecognizer.RecognitionListener = {
      onStart: (sessionId: string, eventMessage: string): void => {
        hilog.info(0x5202, CT_TAG, 'asr onStart');
      },
      onEvent: (sessionId: string, eventCode: number, eventMessage: string): void => {
      },
      onResult: (sessionId: string, result: speechRecognizer.SpeechRecognitionResult): void => {
        if (result.result.length > 0) {
          this.heard = result.result;
          this.draft = result.result;
        }
      },
      onComplete: (sessionId: string, eventMessage: string): void => {
        this.listening = false;
        if (this.stSounds) {
          this.playCue('off.wav');
        }
        const text: string = this.heard.trim();
        hilog.info(0x5202, CT_TAG, 'asr complete len=%{public}d', text.length);
        if (text.length > 0) {
          this.send(text);
        } else {
          this.orbSrc = 'cortana/circle_idle_start.gif';
          this.startIdleOrb();
        }
      },
      onError: (sessionId: string, errorCode: number, errorMessage: string): void => {
        this.listening = false;
        if (this.stSounds) {
          this.playCue('off.wav');
        }
        hilog.info(0x5202, CT_TAG, 'asr error code=%{public}d msg=%{public}s', errorCode, errorMessage);
        this.orbSrc = 'cortana/circle_idle_start.gif';
        this.startIdleOrb();
        promptAction.showToast({ message: '没听清（' + errorCode + '）' });
      }
    };
    return listener;
  }

  private async playCue(name: string): Promise<void> {
    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const raw: resourceManager.RawFileDescriptor = await ctx.resourceManager.getRawFd('cortana/' + name);
      const av: media.AVPlayer = await media.createAVPlayer();
      av.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          av.prepare();
        } else if (state === 'prepared') {
          av.play();
        } else if (state === 'completed' || state === 'stopped') {
          av.release();
        }
      });
      av.on('error', (err: BusinessError) => {
        av.release();
      });
      const fd: media.AVFileDescriptor = { fd: raw.fd, offset: raw.offset, length: raw.length };
      av.fdSrc = fd;
    } catch (e) {
      hilog.info(0x5202, CT_TAG, 'cue failed %{public}s', name);
    }
  }

  private stopSong(): void {
    const p: media.AVPlayer | undefined = this.songPlayer;
    this.songPlayer = undefined;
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

  private async playSong(name: string): Promise<void> {
    try {
      this.stopSong();
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const raw: resourceManager.RawFileDescriptor = await ctx.resourceManager.getRawFd('cortana/' + name);
      const av: media.AVPlayer = await media.createAVPlayer();
      this.songPlayer = av;
      av.on('stateChange', (state: media.AVPlayerState) => {
        if (state === 'initialized') {
          av.prepare();
        } else if (state === 'prepared') {
          av.play();
        } else if (state === 'completed' || state === 'stopped') {
          if (this.songPlayer === av) {
            this.songPlayer = undefined;
          }
          av.release();
        }
      });
      av.on('error', (err: BusinessError) => {
        if (this.songPlayer === av) {
          this.songPlayer = undefined;
        }
        av.release();
      });
      const fd: media.AVFileDescriptor = { fd: raw.fd, offset: raw.offset, length: raw.length };
      av.fdSrc = fd;
    } catch (e) {
      hilog.info(0x5202, CT_TAG, 'song failed %{public}s', name);
    }
  }

  private async startVoice(): Promise<void> {
    if (!this.stVoice) {
      return;
    }
    if (this.listening) {
      return;
    }
    const ok: boolean = await this.askMic();
    if (!ok) {
      promptAction.showToast({ message: '需要麦克风权限' });
      return;
    }
    try {
      if (this.asr === undefined) {
        const p: speechRecognizer.CreateEngineParams = {
          language: 'zh-CN',
          online: 1,
          extraParams: { 'locate': 'CN', 'recognizerMode': 'short' }
        };
        this.asr = await speechRecognizer.createEngine(p);
        this.asr.setListener(this.makeListener());
      }
      this.heard = '';
      this.listening = true;
      if (this.stSounds) {
        this.playCue('on.wav');
      }
      this.clearOrbTimer();
      this.orbSrc = 'cortana/circle_listening.gif';
      const ai: speechRecognizer.AudioInfo = {
        audioType: 'pcm',
        sampleRate: 16000,
        soundChannel: 1,
        sampleBit: 16
      };
      const extra: Record<string, Object> = {
        'recognitionMode': 0,
        'vadBegin': 5000,
        'vadEnd': 3000,
        'maxDuration': 20000
      };
      this.sid = 'ct' + String(Date.now());
      const sp: speechRecognizer.StartParams = { sessionId: this.sid, audioInfo: ai, extraParams: extra };
      this.asr.startListening(sp);
      hilog.info(0x5202, CT_TAG, 'asr startListening');
    } catch (e) {
      this.listening = false;
      this.orbSrc = 'cortana/circle_idle_start.gif';
      this.startIdleOrb();
      promptAction.showToast({ message: '语音识别启动失败' });
      hilog.info(0x5202, CT_TAG, 'asr start exception');
    }
  }

  private stopVoice(): void {
    try {
      if (this.asr !== undefined && this.listening) {
        this.asr.finish(this.sid);
      }
    } catch (e) {
    }
  }

  private toggleVoice(): void {
    hilog.info(0x5202, CT_TAG, 'toggleVoice listening=%{public}d', this.listening ? 1 : 0);
    if (this.listening) {
      this.stopVoice();
    } else {
      this.startVoice();
    }
  }

  private makeTtsListener(): textToSpeech.SpeakListener {
    const l: textToSpeech.SpeakListener = {
      onStart: (requestId: string, response: textToSpeech.StartResponse): void => {
      },
      onComplete: (requestId: string, response: textToSpeech.CompleteResponse): void => {
        this.orbSrc = 'cortana/circle_idle_start.gif';
        this.startIdleOrb();
      },
      onStop: (requestId: string, response: textToSpeech.StopResponse): void => {
      },
      onError: (requestId: string, errorCode: number, errorMessage: string): void => {
        this.orbSrc = 'cortana/circle_idle_start.gif';
        this.startIdleOrb();
      }
    };
    return l;
  }

  private async speakReply(text: string): Promise<void> {
    try {
      if (this.tts === undefined) {
        const cp: textToSpeech.CreateEngineParams = {
          language: 'zh-CN',
          person: 13,
          online: 1,
          extraParams: { 'style': 'interaction-broadcast', 'locate': 'CN' }
        };
        this.tts = await textToSpeech.createEngine(cp);
        this.tts.setListener(this.makeTtsListener());
      }
      this.orbSrc = 'cortana/circle_speaking.gif';
      const sp: textToSpeech.SpeakParams = { requestId: 'ct' + String(Date.now()) };
      this.tts.speak(text, sp);
      hilog.info(0x5202, CT_TAG, 'tts speak');
    } catch (e) {
      this.orbSrc = 'cortana/circle_idle_start.gif';
      this.startIdleOrb();
      hilog.info(0x5202, CT_TAG, 'tts failed');
    }
  }

  private startTwinkle(): void {
    this.clearOrbTimer();
    this.specialOn = true;
    this.specialSrc = 'cortana/circle_speaking.gif';
    this.playSong('twinkle.wav');
    setTimeout(() => {
      this.specialOn = false;
      this.startIdleOrb();
    }, 16500);
  }


  // ---------- 计算 ----------
  private evalExpr(input: string): number {
    this.exprSrc = input.replace(/\s/g, '').replace(/×/g, '*').replace(/÷/g, '/');
    this.exprPos = 0;
    const v: number = this.pExpr();
    if (this.exprPos < this.exprSrc.length) {
      throw new Error('表达式没看懂');
    }
    if (!Number.isFinite(v)) {
      throw new Error('结果无效');
    }
    return v;
  }

  private peek(): string {
    return this.exprPos < this.exprSrc.length ? this.exprSrc.charAt(this.exprPos) : '';
  }

  private pExpr(): number {
    let v: number = this.pTerm();
    while (this.peek() === '+' || this.peek() === '-') {
      const op: string = this.peek();
      this.exprPos = this.exprPos + 1;
      const r: number = this.pTerm();
      v = op === '+' ? v + r : v - r;
    }
    return v;
  }

  private pTerm(): number {
    let v: number = this.pUnary();
    while (this.peek() === '*' || this.peek() === '/') {
      const op: string = this.peek();
      this.exprPos = this.exprPos + 1;
      const r: number = this.pUnary();
      if (op === '/') {
        if (r === 0) {
          throw new Error('不能除以零');
        }
        v = v / r;
      } else {
        v = v * r;
      }
    }
    return v;
  }

  private pUnary(): number {
    if (this.peek() === '-') {
      this.exprPos = this.exprPos + 1;
      return -this.pUnary();
    }
    if (this.peek() === '+') {
      this.exprPos = this.exprPos + 1;
      return this.pUnary();
    }
    return this.pPow();
  }

  private pPow(): number {
    const base: number = this.pAtom();
    if (this.peek() === '^') {
      this.exprPos = this.exprPos + 1;
      const e: number = this.pUnary();
      return Math.pow(base, e);
    }
    return base;
  }

  private pAtom(): number {
    if (this.peek() === '(') {
      this.exprPos = this.exprPos + 1;
      const v: number = this.pExpr();
      if (this.peek() === ')') {
        this.exprPos = this.exprPos + 1;
      }
      return v;
    }
    const start: number = this.exprPos;
    while (this.exprPos < this.exprSrc.length && '0123456789.'.includes(this.exprSrc.charAt(this.exprPos))) {
      this.exprPos = this.exprPos + 1;
    }
    if (start === this.exprPos) {
      throw new Error('表达式没看懂');
    }
    const v: number = Number(this.exprSrc.substring(start, this.exprPos));
    if (Number.isNaN(v)) {
      throw new Error('表达式没看懂');
    }
    return v;
  }

  private fmt(n: number): string {
    if (Math.abs(n) >= 1e15 || (Math.abs(n) < 1e-9 && n !== 0)) {
      return n.toExponential(6);
    }
    const rounded: number = Math.round(n * 1e10) / 1e10;
    return String(rounded);
  }

  // ---------- 数据 ----------
  private todayKey(): string {
    const d: Date = new Date();
    return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate());
  }

  private todayEvents(): CdEvent[] {
    const raw: string = Store.getStr('cal.events', '');
    const out: CdEvent[] = [];
    if (raw.length === 0) {
      return out;
    }
    try {
      const arr: CdEvent[] = JSON.parse(raw) as CdEvent[];
      const key: string = this.todayKey();
      for (let i = 0; i < arr.length; i++) {
        const e: CdEvent = arr[i];
        if (typeof e === 'object' && e.day === key) {
          out.push(e);
        }
      }
    } catch (err) {
    }
    return out;
  }

  private weekName(): string {
    const names: string[] = ['日', '一', '二', '三', '四', '五', '六'];
    return '星期' + names[new Date().getDay()];
  }

  private routeOf(q: string): RouteHit | undefined {
    if (q.includes('计算器')) {
      return new RouteHit('pages/Calc', '计算器');
    }
    if (q.includes('邮箱') || q.includes('邮件')) {
      return new RouteHit('pages/Mail', '邮箱');
    }
    if (q.includes('日历') || q.includes('日程表')) {
      return new RouteHit('pages/Calendar', '日历');
    }
    if (q.includes('文件')) {
      return new RouteHit('pages/Files', '文件管理器');
    }
    if (q.includes('视频')) {
      return new RouteHit('pages/VideoPlayer', '视频');
    }
    if (q.includes('114') || q.includes('查号') || q.includes('电话')) {
      return new RouteHit('pages/PhoneBook', '114 查号');
    }
    if (q.includes('设置')) {
      return new RouteHit('pages/Settings', '设置');
    }
    if (q.includes('关于')) {
      return new RouteHit('pages/About', '关于');
    }
    return undefined;
  }

  // ---------- 对话 ----------
  private answer(qRaw: string): string {
    const q: string = qRaw.trim();
    if (q.length === 0) {
      return '你说什么？我没听清。';
    }
    for (let i = 0; i < this.customActs.length; i++) {
      if (this.customActs[i].trigger.length > 0 && q.includes(this.customActs[i].trigger)) {
        return this.customActs[i].reply;
      }
    }
    if (q === '帮助' || q.includes('能做什么') || q.includes('会什么')) {
      return '现在能做这些：\n· 报时、报日期、报星期\n· 念今天的日程（读日历里的真实数据）\n· 算四则运算和乘方，如「计算 (1+2)*3^2」\n· 打开应用，如「打开日历」\n· 查常用号码，如「查 12306」\n· 讲个笑话、唱生日歌、陪我聊天\n· 查天气，如「北京天气」\n· 说「搜索 关键词」会上网搜';
    }
    if (q.includes('笑话') || q.includes('逗我笑') || q.includes('再来一个') || q.includes('再讲一个')) {
      return this.getJoke();
    }
    if (q.includes('小星星')) {
      this.noSpeakOnce = true;
      this.startTwinkle();
      return '一闪一闪亮晶晶，满天都是小星星，\n挂在天上放光明，好像许多小眼睛，\n一闪一闪亮晶晶，满天都是小星星。';
    }
    if (q.includes('生日歌') || q.includes('生日快乐') || q.includes('唱首歌') || q.includes('唱个歌') || q.includes('唱歌')) {
      this.noSpeakOnce = true;
      this.startBirthday();
      const nm: string = this.myName.length > 0 ? this.myName : '朋友';
      return '祝你生日快乐！\nHappy birthday to you,\nHappy birthday to you,\nHappy birthday dear ' + nm + ',\nHappy birthday to you!';
    }
    if (q.includes('drumroll') || q.includes('敲鼓') || q.includes('鼓声') || q.includes('鼓点')) {
      this.playCue('drumroll.mp3');
      return '来，献丑了！';
    }
    if (q.includes('你好吗') || q.includes('怎么样') || q.includes('在干嘛')) {
      return '挺好的。找我什么事？';
    }
    if (q.includes('再见') || q.includes('拜拜')) {
      return '再见，回头见。';
    }
    if (q.includes('嫁给我') || q.includes('marry me')) {
      return '我很荣幸，不过我们大概不太合适。';
    }
    if (q.includes('hello world')) {
      return 'Hello world.';
    }
    if (q.includes('你是谁') || q.includes('你叫什么')) {
      return '我是小娜（Cortana），这个工具箱里的小助手。很高兴认识你！';
    }
    if (q.includes('谢谢')) {
      return '不客气，随时叫我。';
    }
    if (q.includes('晚安')) {
      return '晚安，做个好梦。';
    }
    if (q.includes('早上好') || q.includes('早安')) {
      return '早上好！今天也加油。';
    }
    if (q.includes('我爱你')) {
      return '谢谢，我也很喜欢和你聊天。';
    }
    if (q.includes('累')) {
      return '累了就歇一会儿吧，喝口水，我在这里陪你。';
    }
    if (q.includes('无聊')) {
      return '无聊的话，听个笑话？说「讲个笑话」就行。';
    }
    if (q.includes('几点') || q.includes('什么时间') || q.includes('现在时间')) {
      const d: Date = new Date();
      return '现在是 ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + '。';
    }
    if (q.includes('几号') || q.includes('日期') || q.includes('今天')) {
      const d: Date = new Date();
      if (q.includes('日程') || q.includes('安排') || q.includes('会议')) {
        const evs: CdEvent[] = this.todayEvents();
        if (evs.length === 0) {
          return '今天（' + (d.getMonth() + 1) + ' 月 ' + d.getDate() + ' 日）没有日程。';
        }
        let s: string = '今天有 ' + evs.length + ' 个日程：';
        for (let i = 0; i < evs.length && i < 6; i++) {
          s = s + '\n· ' + (evs[i].start.length > 0 ? evs[i].start + ' ' : '') + evs[i].title;
        }
        return s;
      }
      return '今天是 ' + d.getFullYear() + ' 年 ' + (d.getMonth() + 1) + ' 月 ' + d.getDate() + ' 日，' + this.weekName() + '。';
    }
    if (q.includes('星期') || q.includes('周几')) {
      return '今天是' + this.weekName() + '。';
    }
    if (q.includes('日程') || q.includes('安排')) {
      const evs: CdEvent[] = this.todayEvents();
      if (evs.length === 0) {
        return '今天的日程是空的。要加一条的话，去「日历」里点日期右边的「＋」。';
      }
      let s: string = '今天的日程：';
      for (let i = 0; i < evs.length && i < 6; i++) {
        s = s + '\n· ' + (evs[i].start.length > 0 ? evs[i].start + ' ' : '') + evs[i].title;
      }
      return s;
    }
    if (q.startsWith('搜索') || q.startsWith('搜一下') || q.startsWith('百度一下') || q.startsWith('上网查') || q.startsWith('谷歌一下')) {
      const term: string = q.replace(/^(搜索|搜一下|百度一下|上网查|谷歌一下)/, '').trim();
      if (term.length > 0) {
        this.openWeb(term);
        return '正在网上搜索「' + term + '」…';
      }
    }
    if (q.includes('打开')) {
      const hit: RouteHit | undefined = this.routeOf(q);
      if (hit !== undefined) {
        const page: string = hit.page;
        setTimeout(() => {
          router.pushUrl({ url: page });
        }, 550);
        return '好，正在打开「' + hit.label + '」。';
      }
      return '不确定你要打开哪个。可以说：计算器、邮箱、日历、文件、视频、114 查号、设置。';
    }
    if (q.startsWith('计算') || q.startsWith('算') || q.startsWith('=') || /^[0-9(\-+*/^ ×÷.]+$/.test(q)) {
      const body: string = q.replace(/^计算/, '').replace(/^算/, '').replace(/^=/, '').replace(/等于.*$/, '');
      try {
        const v: number = this.evalExpr(body);
        return body.trim() + ' = ' + this.fmt(v);
      } catch (err) {
        return '这个算式我算不了：' + (err as Error).message;
      }
    }
    if (q.includes('查') || /^[0-9]{3,6}$/.test(q)) {
      const num: string = q.replace(/[^0-9]/g, '');
      if (num.length > 0) {
        const pr: PbParams = new PbParams();
        pr.q = num;
        setTimeout(() => {
          router.pushUrl({ url: 'pages/PhoneBook', params: pr });
        }, 550);
        return '已经打开「114 查号」并在搜索 ' + num + '。';
      }
      return '要查号码的话，直接说「查 12306」这类关键词。';
    }
    if (q.includes('你好') || q.includes('嗨') || q.includes('在吗')) {
      return '你好呀！有什么可以帮你？';
    }
    return UNKNOWN_REPLY;
  }


  // ---------- 小娜圆环（Cortana-Electron 的 circle_*.gif，染成强调色） ----------

  private clearOrbTimer(): void {
    if (this.orbTimer >= 0) {
      clearTimeout(this.orbTimer);
      this.orbTimer = -1;
    }
  }

  private startIdleOrb(): void {
    this.clearOrbTimer();
    if (!this.orbAlive) {
      return;
    }
    this.orbSrc = 'cortana/circle_idle_start.gif';
    this.orbTimer = setTimeout(() => {
      this.orbSrc = 'cortana/circle_idle_mid.gif';
      this.orbTimer = setTimeout(() => {
        this.orbSrc = 'cortana/circle_idle_end.gif';
        this.orbTimer = setTimeout(() => {
          this.startIdleOrb();
        }, 1050);
      }, 1050);
    }, 1380);
  }

  // ---------- 搜索范围（Apps / Documents / Web） ----------

  private appNames(): string[] {
    return ['计算器', '邮箱', '日历', '文件管理器', '视频', 'Cortana', '114 查号', '设置', '关于'];
  }

  private searchDocs(q: string): string {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const names: string[] = fs.listFileSync(ctx.filesDir);
      const hits: string[] = [];
      for (let i = 0; i < names.length; i++) {
        if (names[i].toLowerCase().includes(q.toLowerCase())) {
          hits.push(names[i]);
        }
      }
      if (hits.length === 0) {
        return '文档里没有找到「' + q + '」。';
      }
      let s: string = '文档里找到 ' + hits.length + ' 个：';
      for (let i = 0; i < hits.length && i < 5; i++) {
        s = s + '\n· ' + hits[i];
      }
      return s;
    } catch (e) {
      return '读不到文档目录。';
    }
  }

  private openWeb(q: string): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      let base: string = 'https://www.bing.com/search?q=';
      if (this.stEngine === 1) {
        base = 'https://duckduckgo.com/?q=';
      } else if (this.stEngine === 2) {
        base = 'https://www.baidu.com/s?wd=';
      }
      const want: Want = {
        action: 'ohos.want.action.viewData',
        uri: base + encodeURIComponent(q)
      };
      ctx.startAbility(want).catch((err: BusinessError) => {
        promptAction.showToast({ message: '打不开浏览器：' + err.message });
      });
    } catch (e) {
      promptAction.showToast({ message: '打不开浏览器' });
    }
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
    return '天';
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

  private cityFromQuery(q: string): string {
    let s: string = q;
    const junk: string[] = ['查一下', '查一查', '帮我查', '查询', '今天', '明天', '现在', '当前', '的天气'];
    for (let i = 0; i < junk.length; i++) {
      s = s.split(junk[i]).join('');
    }
    const suf: string[] = ['天气怎么样', '天气如何', '天气怎样', '天气呢', '天气', '气温', '温度', '怎么样', '如何', '怎样', '？', '?', '！', '!', '的'];
    for (let i = 0; i < suf.length; i++) {
      s = s.split(suf[i]).join('');
    }
    s = s.trim();
    const sp: number = s.lastIndexOf(' ');
    if (sp >= 0) {
      s = s.substring(sp + 1).trim();
    }
    return s;
  }

  private async answerWeather(qRaw: string): Promise<void> {
    let city: string = this.cityFromQuery(qRaw);
    if (city.length === 0) {
      city = this.wxCity.trim();
    }
    if (city.length === 0) {
      this.finishReply('你想查哪个城市的天气？可以先在「设置 → 天气城市」里填好，或者直接说「北京天气」。');
      return;
    }
    try {
      const geoUrl: string = 'https://geocoding-api.open-meteo.com/v1/search?name=' + encodeURIComponent(city) + '&count=1&language=zh&format=json';
      const gt: string = await this.httpGetText(geoUrl);
      const g: WxGeoResp = JSON.parse(gt) as WxGeoResp;
      if (g.results === undefined || g.results.length === 0) {
        this.finishReply('没找到城市「' + city + '」。换个写法试试，比如「北京天气」。');
        return;
      }
      const geo: WxGeo = g.results[0];
      let fu: string = 'https://api.open-meteo.com/v1/forecast?latitude=' + geo.latitude + '&longitude=' + geo.longitude +
        '&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m' +
        '&daily=temperature_2m_max,temperature_2m_min,weather_code&timezone=auto&forecast_days=2';
      if (this.wxUnit === 1) {
        fu += '&temperature_unit=fahrenheit&wind_speed_unit=mph';
      }
      const wt: string = await this.httpGetText(fu);
      const w: WxResp = JSON.parse(wt) as WxResp;
      const tUnit: string = this.wxUnit === 1 ? '°F' : '°C';
      const wUnit: string = this.wxUnit === 1 ? 'mph' : 'km/h';
      if (qRaw.includes('明天')) {
        const hi: number = w.daily.temperature_2m_max[1];
        const lo: number = w.daily.temperature_2m_min[1];
        const wc: number = w.daily.weather_code[1];
        this.finishReply(geo.name + ' 明天' + this.weatherText(wc) + '，' + lo + tUnit + ' ~ ' + hi + tUnit + '。');
        return;
      }
      const cur: WxCur = w.current;
      const hi2: number = w.daily.temperature_2m_max[0];
      const lo2: number = w.daily.temperature_2m_min[0];
      const s: string = geo.name + '：' + this.weatherText(cur.weather_code) + '，现在 ' + cur.temperature_2m + tUnit +
        '（体感 ' + cur.apparent_temperature + tUnit + '），湿度 ' + cur.relative_humidity_2m + '%，风 ' + cur.wind_speed_10m + ' ' + wUnit +
        '。今天 ' + lo2 + ' ~ ' + hi2 + tUnit + '。';
      this.finishReply(s);
    } catch (e) {
      this.finishReply('天气没查到：网络或天气服务出错了。');
    }
  }

  private async askAi(q: string): Promise<string> {
    const url: string = this.aiUrl.trim();
    if (url.length === 0) {
      throw new Error('no endpoint');
    }
    const sys: string = this.aiSys.trim().length > 0 ? this.aiSys.trim() : '你是小娜（Cortana），用简短的中文回答。';
    const model: string = this.aiModel.trim().length > 0 ? this.aiModel.trim() : 'gpt-4o-mini';
    const msgs: AiMessage[] = [{ role: 'system', content: sys }, { role: 'user', content: q }];
    const body: AiReqBody = { model: model, messages: msgs };
    const req: http.HttpRequest = http.createHttp();
    try {
      const h: Record<string, string> = { 'Content-Type': 'application/json' };
      if (this.aiKey.trim().length > 0) {
        h['Authorization'] = 'Bearer ' + this.aiKey.trim();
      }
      const resp: http.HttpResponse = await req.request(url, {
        method: http.RequestMethod.POST,
        header: h,
        extraData: JSON.stringify(body),
        connectTimeout: 10000,
        readTimeout: 60000
      });
      if (resp.responseCode !== 200) {
        throw new Error('HTTP ' + resp.responseCode);
      }
      const j: AiResp = JSON.parse(resp.result as string) as AiResp;
      if (j.choices === undefined || j.choices.length === 0) {
        throw new Error('no choices');
      }
      const c: string = j.choices[0].message.content;
      if (c.length === 0) {
        throw new Error('empty');
      }
      return c.trim();
    } finally {
      req.destroy();
    }
  }

  private orbFile(): string {
    if (this.specialOn) {
      return this.specialSrc;
    }
    if (this.stSkin === 0) {
      return this.orbSrc;
    }
    if (this.orbSrc.includes('listening')) {
      return 'cortana/miantuan_listening.gif';
    }
    if (this.orbSrc.includes('spin')) {
      return 'cortana/miantuan_thinking.gif';
    }
    if (this.orbSrc.includes('speaking')) {
      return 'cortana/miantuan_speaking.gif';
    }
    if (this.orbSrc.includes('error')) {
      return 'cortana/miantuan_error_start.gif';
    }
    return 'cortana/miantuan_idle.gif';
  }

  private afterUnknown(q: string): string {
    if (this.scope === 0) {
      const names: string[] = this.appNames();
      const hits: string[] = [];
      for (let i = 0; i < names.length; i++) {
        if (names[i].toLowerCase().includes(q.toLowerCase())) {
          hits.push(names[i]);
        }
      }
      if (hits.length > 0) {
        return '应用里找到：' + hits.join('、') + '。说「打开' + hits[0] + '」试试。';
      }
      return '应用里没有找到「' + q + '」。';
    }
    if (this.scope === 1) {
      return this.searchDocs(q);
    }
    return '这个我还没学会。可以问我「你能做什么」，或者让我「讲个笑话」「唱生日歌」。\n真要上网搜的话，说「搜索 ' + q + '」。';
  }

  private goHome(): void {
    this.view = V_HOME;
    this.menuOpen = false;
    this.msgs = [];
    this.thinking = false;
    this.startIdleOrb();
  }

  private goBack(): void {
    this.menuOpen = false;
    if (this.view === V_RESULTS) {
      this.goHome();
      return;
    }
    if (this.view === V_NOTES || this.view === V_TASKS || this.view === V_MYDAY ||
      this.view === V_ABOUTME || this.view === V_COLLECTIONS) {
      this.view = V_NOTEBOOK;
      return;
    }
    this.view = V_HOME;
    this.msgs = [];
    this.startIdleOrb();
  }

  private topTitle(): string {
    if (this.view === V_NOTEBOOK) {
      return '笔记本';
    }
    if (this.view === V_SETTINGS) {
      return '设置';
    }
    if (this.view === V_NOTES) {
      return '笔记';
    }
    if (this.view === V_TASKS) {
      return '列表与任务';
    }
    if (this.view === V_MYDAY) {
      return '我的一天';
    }
    if (this.view === V_ABOUTME) {
      return '关于我';
    }
    if (this.view === V_COLLECTIONS) {
      return '收藏';
    }
    return 'Cortana';
  }

  private send(text: string): void {
    const t: string = text.trim();
    if (t.length === 0 || this.thinking) {
      return;
    }
    const arr: Msg[] = this.msgs.slice();
    arr.push(new Msg(true, t));
    this.msgs = arr;
    this.draft = '';
    try {
      this.inputCtl.stopEditing();
    } catch (e) {
    }
    this.thinking = true;
    this.view = 1;
    this.tipsOpen = false;
    this.stopSong();
    this.playCue('request.wav');
    this.clearOrbTimer();
    this.orbSrc = 'cortana/circle_spin.gif';
    setTimeout(() => {
      if (t.includes('天气') || t.includes('气温')) {
        this.answerWeather(t);
        return;
      }
      let reply: string = this.answer(t);
      if (reply === UNKNOWN_REPLY) {
        if (this.stAi && this.scope === 2) {
          this.askAi(t).then((aiReply: string) => {
            this.finishReply(aiReply);
          }).catch(() => {
            this.finishReply(this.afterUnknown(t));
          });
          return;
        }
        reply = this.afterUnknown(t);
      }
      this.finishReply(reply);
    }, 650);
  }

  private finishReply(reply: string): void {
    const arr2: Msg[] = this.msgs.slice();
    arr2.push(new Msg(false, reply));
    this.msgs = arr2;
    this.thinking = false;
    this.orbSrc = 'cortana/circle_idle_start.gif';
    if (this.stSpeak && !this.noSpeakOnce) {
      this.speakReply(reply);
    } else {
      this.noSpeakOnce = false;
      this.startIdleOrb();
    }
    this.pinBottom(120);
    this.pinBottom(420);
  }

  private getJoke(): string {
    let i: number = Math.floor(Math.random() * CORTANA_JOKES.length);
    if (CORTANA_JOKES.length > 1 && i === this.jokeIdx) {
      i = (i + 1) % CORTANA_JOKES.length;
    }
    this.jokeIdx = i;
    const j: string = CORTANA_JOKES[i];
    const leads: string[] = ['好，听好了——', '来一个：', '咳咳——', '说个笑话：'];
    const lead: string = leads[Math.floor(Math.random() * leads.length)];
    if (j.includes('？')) {
      return lead + '\n' + j.replace('？', '？\n');
    }
    return lead + '\n' + j;
  }

  private startBirthday(): void {
    this.clearOrbTimer();
    this.specialOn = true;
    this.specialSrc = 'cortana/bday_start.gif';
    this.playSong('happy_birthday.wav');
    setTimeout(() => {
      if (!this.specialOn) {
        return;
      }
      this.specialSrc = 'cortana/bday_static.gif';
    }, 1500);
    setTimeout(() => {
      this.specialOn = false;
      this.startIdleOrb();
    }, 14000);
  }

  private pinBottom(delay: number): void {
    setTimeout(() => {
      try {
        const last: number = this.msgs.length - 1;
        if (last > 0) {
          this.scroller.scrollToIndex(last, false);
        }
      } catch (err) {
      }
    }, delay);
  }

  // ---------- UI ----------

  @Builder TopBar() {
    Row() {
      if (this.view === V_HOME) {
        Text('\u2630')
          .fontSize(this.winW * 0.0520)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .width(this.winW * 0.1300)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.menuOpen = true;
          })
      } else {
        Text('\u2039')
          .fontSize(this.winW * 0.0800)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .width(this.winW * 0.1300)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.goBack();
          })
      }
      Text(this.topTitle())
        .fontSize(this.winW * 0.0600)
        .fontWeight(FontWeight.Lighter)
        .fontColor(WP_TEXT)
      Blank()
    }
    .width('100%')
    .height(this.winW * 0.1300)
    .alignItems(VerticalAlign.Center)
    .padding({ left: this.winW * 0.0100, right: this.winW * 0.0100 })
  }

  @Builder ScopeBtn(label: string, idx: number) {
    Text(label)
      .fontSize(this.winW * 0.0290)
      .fontFamily(UI_FONT)
      .fontColor(this.scope === idx ? WP_TEXT : WP_SUB)
      .textAlign(TextAlign.Center)
      .width('33.33%')
      .padding({ top: this.winW * 0.0160, bottom: this.winW * 0.0160 })
      .backgroundColor(this.scope === idx ? '#1E1E1E' : '#101010')
      .border({ width: 0.5, color: '#2E2E2E' })
      .onClick(() => {
        this.scope = idx;
      })
  }

  @Builder ScopeRow() {
    Column() {
      Text('搜索范围')
        .fontSize(this.winW * 0.0260)
        .fontFamily(UI_FONT)
        .fontColor(WP_DIM)
        .width('100%')
        .padding({ left: this.winW * 0.0300, bottom: this.winW * 0.0100 })
      Row() {
        this.ScopeBtn('应用', 0)
        this.ScopeBtn('文档', 1)
        this.ScopeBtn('网页', 2)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
  }

  @Builder HomeBody() {
    Scroll() {
      Column() {
        Image($rawfile(this.orbFile()))
          .width(this.winW * 0.6600)
          .height(this.winW * 0.7700)
          .objectFit(ImageFit.Contain)
          .draggable(false)
          .margin({ top: this.winW * 0.0300 })

        Text(this.greetingText())
          .fontSize(this.winW * 0.0520)
          .fontFamily(UI_FONT)
          .fontColor(WP_ACCENT)

        if (this.stSuggest) {
        Row({ space: this.winW * 0.0200 }) {
          Row() {
          }
          .width(this.winW * 0.0560)
          .height(this.winW * 0.0440)
          .border({ width: 1.5, color: '#D0D0D0' })
          .borderRadius(this.winW * 0.0160)

          Text('你能做什么？')
            .fontSize(this.winW * 0.0420)
            .fontFamily(UI_FONT)
            .fontColor(WP_TEXT)
        }
        .margin({ top: this.winW * 0.0800 })
        .padding({
          left: this.winW * 0.0350,
          right: this.winW * 0.0350,
          top: this.winW * 0.0200,
          bottom: this.winW * 0.0200
        })
        .onClick(() => {
          this.send('你能做什么？');
        })

        Row({ space: this.winW * 0.0120 }) {
          Text('查看全部提示')
            .fontSize(this.winW * 0.0360)
            .fontFamily(UI_FONT)
            .fontColor(WP_TEXT)
          Text(this.tipsOpen ? '\u25B2' : '\u25BC')
            .fontSize(this.winW * 0.0240)
            .fontColor(WP_TEXT)
        }
        .margin({ top: this.winW * 0.0100 })
        .padding(this.winW * 0.0200)
        .onClick(() => {
          this.tipsOpen = !this.tipsOpen;
        })

        if (this.tipsOpen) {
          Column({ space: this.winW * 0.0060 }) {
            ForEach(CORTANA_TIPS, (t: string) => {
              Text(t)
                .fontSize(this.winW * 0.0300)
                .fontFamily(UI_FONT)
                .fontColor(WP_SUB)
                .width('100%')
                .padding({
                  left: this.winW * 0.0350,
                  top: this.winW * 0.0120,
                  bottom: this.winW * 0.0120
                })
                .onClick(() => {
                  this.send(t);
                })
            }, (t: string) => t)
          }
          .width(this.winW * 0.8600)
        }
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ bottom: this.winW * 0.0200 })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  @Builder Bubble(m: Msg) {
    Column() {
      if (m.me) {
        Text(m.text)
          .fontSize(this.winW * 0.0420)
          .fontFamily(UI_FONT)
          .fontColor(WP_ACCENT)
          .lineHeight(this.winW * 0.0560)
          .textAlign(TextAlign.End)
          .width('100%')
      } else {
        Text(m.text)
          .fontSize(this.winW * 0.0360)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .lineHeight(this.winW * 0.0520)
          .width('100%')
      }
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0350,
      right: this.winW * 0.0350,
      top: this.winW * 0.0150,
      bottom: this.winW * 0.0150
    })
  }

  @Builder ResultBody() {
    Column() {
      Image($rawfile(this.orbFile()))
        .width(this.winW * 0.3000)
        .height(this.winW * 0.3500)
        .objectFit(ImageFit.Contain)
        .draggable(false)

      List({ scroller: this.scroller }) {
        ForEach(this.msgs, (m: Msg, i: number) => {
          ListItem() {
            this.Bubble(m)
          }
        }, (m: Msg, i: number) => String(i) + m.text.length + (m.me ? 'm' : 'c'))

        if (this.thinking) {
          ListItem() {
            Text('正在想…')
              .fontSize(this.winW * 0.0280)
              .fontFamily(UI_FONT)
              .fontColor(WP_DIM)
              .width('100%')
              .padding({
                left: this.winW * 0.0400,
                right: this.winW * 0.0400,
                top: this.winW * 0.0120,
                bottom: this.winW * 0.0120
              })
          }
        }
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder InputBar() {
    Column() {
      if (this.listening) {
        Text(this.stLetters && this.heard.length > 0 ? this.heard : '正在聆听…')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT)
          .fontColor(WP_ACCENT)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ bottom: this.winW * 0.0040 })
      }
      Row({ space: this.winW * 0.0200 }) {
        TextInput({
          placeholder: this.listening ? '正在聆听…' : (this.view === V_HOME ? '在这里输入内容' : '问我任何事'),
          text: this.draft,
          controller: this.inputCtl
        })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#1A1A1A')
          .height(this.winW * 0.1120)
          .layoutWeight(1)
          .enterKeyType(EnterKeyType.Send)
          .onChange((v: string) => {
            this.draft = v;
          })
          .onSubmit(() => {
            this.send(this.draft);
          })
        if (this.stVoice) {
          Image($rawfile('cortana/mic.png'))
            .width(this.winW * 0.0780)
            .height(this.winW * 0.0780)
            .objectFit(ImageFit.Contain)
            .opacity(this.listening ? 0.45 : 1)
            .onClick(() => {
              this.toggleVoice();
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0300,
      right: this.winW * 0.0300,
      top: this.winW * 0.0100,
      bottom: this.winW * 0.0150
    })
  }

  @Builder DrItem(label: string, tap: () => void) {
    Text(label)
      .fontSize(this.winW * 0.0360)
      .fontFamily(UI_FONT)
      .fontColor(WP_TEXT)
      .width('100%')
      .padding({
        left: this.winW * 0.0400,
        top: this.winW * 0.0280,
        bottom: this.winW * 0.0280
      })
      .onClick(tap)
  }

  @Builder Drawer() {
    Row() {
      Column() {
        Text('Cortana')
          .fontSize(this.winW * 0.0560)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
          .padding({ left: this.winW * 0.0400, top: 20, bottom: 16 })
        this.DrItem('首页', () => {
          this.menuOpen = false;
          this.goHome();
        })
        this.DrItem('笔记本', () => {
          this.menuOpen = false;
          this.view = V_NOTEBOOK;
        })
        this.DrItem('收藏', () => {
          this.menuOpen = false;
          this.view = V_COLLECTIONS;
        })
        this.DrItem('关于我', () => {
          this.menuOpen = false;
          this.view = V_ABOUTME;
        })
        this.DrItem('设置', () => {
          this.menuOpen = false;
          this.view = V_SETTINGS;
        })
        this.DrItem('关于工具箱', () => {
          this.menuOpen = false;
          router.pushUrl({ url: 'pages/About' });
        })
      }
      .width(this.winW * 0.7200)
      .height('100%')
      .backgroundColor(this.stSideAccent ? WP_ACCENT : '#1F1F1F')
      .alignItems(HorizontalAlign.Start)

      Column()
        .layoutWeight(1)
        .height('100%')
        .onClick(() => {
          this.menuOpen = false;
        })
    }
    .width('100%')
    .height(this.winH - 27)
    .margin({ top: 27 })
    .backgroundColor('#99000000')
  }

  // ---------- Notebook ----------

  @Builder NbRow(glyph: string, title: string, sub: string, tap: () => void) {
    Row({ space: this.winW * 0.0250 }) {
      Text(glyph)
        .fontSize(this.winW * 0.0450)
        .fontColor(WP_SUB)
        .width(this.winW * 0.0750)
        .textAlign(TextAlign.Center)
      Column() {
        Text(title)
          .fontSize(this.winW * 0.0360)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_TEXT)
        if (sub.length > 0) {
          Text(sub)
            .fontSize(this.winW * 0.0250)
            .fontFamily(UI_FONT)
            .fontColor(WP_SUB)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('\u203A')
        .fontSize(this.winW * 0.0500)
        .fontColor(WP_DIM)
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0300,
      right: this.winW * 0.0300,
      top: this.winW * 0.0240,
      bottom: this.winW * 0.0240
    })
    .backgroundColor('#151515')
    .onClick(tap)
  }

  @Builder NotebookBody() {
    Scroll() {
      Column() {
        Row({ space: this.winW * 0.0250 }) {
          Image($rawfile(this.orbFile()))
            .width(this.winW * 0.1400)
            .height(this.winW * 0.1630)
            .objectFit(ImageFit.Contain)
          Column() {
            Text('关于我')
              .fontSize(this.winW * 0.0340)
              .fontFamily(UI_FONT)
              .fontColor(WP_TEXT)
            Text(this.myName.length > 0 ? this.myName : '点这里设置名字')
              .fontSize(this.winW * 0.0270)
              .fontColor(WP_SUB)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text('\u270E')
            .fontSize(this.winW * 0.0400)
            .fontColor(WP_SUB)
        }
        .width('100%')
        .padding({
          left: this.winW * 0.0300,
          right: this.winW * 0.0300,
          top: this.winW * 0.0200,
          bottom: this.winW * 0.0150
        })
        .onClick(() => {
          this.view = V_ABOUTME;
        })

        Row() {
          Column() {
            Text('整理')
              .fontSize(this.winW * 0.0330)
              .fontFamily(UI_FONT)
              .fontColor(this.nbTab === 0 ? WP_TEXT : WP_SUB)
              .padding({ bottom: this.winW * 0.0100 })
          }
          .layoutWeight(1)
          .border({ width: { bottom: this.nbTab === 0 ? 2 : 0 }, color: WP_ACCENT })
          .onClick(() => {
            this.nbTab = 0;
          })

          Column() {
            Text('管理技能')
              .fontSize(this.winW * 0.0330)
              .fontFamily(UI_FONT)
              .fontColor(this.nbTab === 1 ? WP_TEXT : WP_SUB)
              .padding({ bottom: this.winW * 0.0100 })
          }
          .layoutWeight(1)
          .border({ width: { bottom: this.nbTab === 1 ? 2 : 0 }, color: WP_ACCENT })
          .onClick(() => {
            this.nbTab = 1;
          })
        }
        .width('100%')
        .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200 })

        if (this.nbTab === 0) {
          Column({ space: this.winW * 0.0080 }) {
            this.NbRow('\u2713', '列表与任务', '记下要买的东西和待办', () => {
              this.view = V_TASKS;
            })
            this.NbRow('\u25F7', '提醒', '看看接下来有什么', () => {
              router.pushUrl({ url: 'pages/Calendar' });
            })
            this.NbRow('\u25A6', '收藏', '书、电影、菜谱等等', () => {
              this.view = V_COLLECTIONS;
            })
            this.NbRow('\u270E', '笔记', '值得记住的事', () => {
              this.view = V_NOTES;
            })
            this.NbRow('\u2600', '我的一天', '今天的提醒和待办', () => {
              this.view = V_MYDAY;
            })
          }
          .width('100%')

          Text('＋ 加到待办列表')
            .fontSize(this.winW * 0.0300)
            .fontFamily(UI_FONT)
            .fontColor(WP_ACCENT)
            .width('100%')
            .padding({
              left: this.winW * 0.0450,
              top: this.winW * 0.0250,
              bottom: this.winW * 0.0250
            })
            .onClick(() => {
              this.view = V_TASKS;
            })
        } else {
          Column({ space: this.winW * 0.0080 }) {
            this.NbRow('\u266B', '语音', '语音输入与朗读设置', () => {
              this.view = V_SETTINGS;
            })
            this.NbRow('\u2315', '搜索', '搜索范围和搜索引擎', () => {
              this.view = V_SETTINGS;
            })
            this.NbRow('\u2699', '设置', '所有小娜设置', () => {
              this.view = V_SETTINGS;
            })
          }
          .width('100%')
        }
      }
      .width('100%')
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  @Builder NotesBody() {
    Column() {
      Text('你的笔记')
        .fontSize(this.winW * 0.0400)
        .fontFamily(UI_FONT_SEMIBOLD)
        .fontColor(WP_TEXT)
        .width('100%')
      Text('笔记只保存在这台手机上')
        .fontSize(this.winW * 0.0260)
        .fontColor(WP_SUB)
        .width('100%')
        .margin({ top: this.winW * 0.0100 })

      TextArea({ placeholder: '写点值得记住的事…', text: this.notes })
        .fontFamily(UI_FONT)
        .fontSize(this.winW * 0.0320)
        .fontColor(WP_TEXT)
        .placeholderColor(WP_DIM)
        .backgroundColor('#151515')
        .width('100%')
        .height(this.winH * 0.5200)
        .margin({ top: this.winW * 0.0200 })
        .onChange((v: string) => {
          this.notes = v;
          Store.setStr('cortana.notes', v);
        })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder TasksBody() {
    Column() {
      Row({ space: this.winW * 0.0150 }) {
        TextInput({ placeholder: '添加任务…', text: this.taskInput })
          .fontFamily(UI_FONT)
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_TEXT)
          .placeholderColor(WP_DIM)
          .backgroundColor('#1A1A1A')
          .height(this.winW * 0.1000)
          .layoutWeight(1)
          .onChange((v: string) => {
            this.taskInput = v;
          })
          .onSubmit(() => {
            this.addTask();
          })
        Text('添加')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT_SEMIBOLD)
          .fontColor(WP_ACCENT)
          .padding({
            left: this.winW * 0.0200,
            right: this.winW * 0.0200,
            top: this.winW * 0.0200,
            bottom: this.winW * 0.0200
          })
          .onClick(() => {
            this.addTask();
          })
      }
      .width('100%')
      .padding({ top: this.winW * 0.0200 })

      if (this.tasks.length === 0) {
        Text('还没有任务。在上面写一条，回车就加进清单。')
          .fontSize(this.winW * 0.0280)
          .fontColor(WP_SUB)
          .width('100%')
          .padding({ top: this.winW * 0.0300 })
      }

      List() {
        ForEach(this.tasks, (t: CdTask, i: number) => {
          ListItem() {
            Row({ space: this.winW * 0.0200 }) {
              Text(t.done ? '\u2611' : '\u2610')
                .fontSize(this.winW * 0.0450)
                .fontColor(t.done ? WP_ACCENT : WP_SUB)
                .onClick(() => {
                  this.toggleTask(i);
                })
              Text(t.text)
                .fontSize(this.winW * 0.0330)
                .fontFamily(UI_FONT)
                .fontColor(t.done ? WP_DIM : WP_TEXT)
                .decoration({
                  type: t.done ? TextDecorationType.LineThrough : TextDecorationType.None,
                  color: WP_DIM
                })
                .layoutWeight(1)
              Text('\u00D7')
                .fontSize(this.winW * 0.0400)
                .fontColor(WP_DIM)
                .padding(this.winW * 0.0100)
                .onClick(() => {
                  this.removeTask(i);
                })
            }
            .width('100%')
            .padding({ top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
          }
        }, (t: CdTask, i: number) => String(i) + t.text + (t.done ? '1' : '0'))
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
  }

  private myDayDate(): string {
    const d: Date = new Date();
    return (d.getMonth() + 1) + ' 月 ' + d.getDate() + ' 日 · ' + this.weekName();
  }

  private daySummary(): string {
    const evs: CdEvent[] = this.todayEvents();
    let s: string = '';
    if (evs.length === 0) {
      s = '今天没有日程。';
    } else {
      s = '今天的日程：';
      for (let i = 0; i < evs.length && i < 8; i++) {
        s = s + '\n· ' + (evs[i].start.length > 0 ? evs[i].start + ' ' : '') + evs[i].title;
      }
    }
    let open: number = 0;
    let list: string = '';
    for (let i = 0; i < this.tasks.length; i++) {
      if (!this.tasks[i].done) {
        open++;
        list = list + '\n· ' + this.tasks[i].text;
      }
    }
    if (open === 0) {
      s = s + '\n\n待办：没有未完成的任务。';
    } else {
      s = s + '\n\n待办（' + open + ' 条）：' + list;
    }
    return s;
  }

  @Builder MyDayBody() {
    Scroll() {
      Column() {
        Text('我的一天')
          .fontSize(this.winW * 0.0440)
          .fontWeight(FontWeight.Lighter)
          .fontColor(WP_TEXT)
          .width('100%')
        Text(this.myName.length > 0 ? '你好，' + this.myName : this.myDayDate())
          .fontSize(this.winW * 0.0300)
          .fontColor(WP_SUB)
          .width('100%')
          .margin({ top: this.winW * 0.0100 })
        Text(this.daySummary())
          .fontSize(this.winW * 0.0320)
          .fontFamily(UI_FONT)
          .fontColor(WP_TEXT)
          .lineHeight(this.winW * 0.0460)
          .width('100%')          .margin({ top: this.winW * 0.0250 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200 })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  @Builder AboutMeBody() {
    Column() {
      Text('我该怎么称呼你？')
        .fontSize(this.winW * 0.0450)
        .fontFamily(UI_FONT_SEMIBOLD)
        .fontColor(WP_TEXT)
        .width('100%')
      Text('你的名字会出现在「我的一天」里。它只保存在这台手机上。')
        .fontSize(this.winW * 0.0280)
        .fontColor(WP_SUB)
        .width('100%')
        .margin({ top: this.winW * 0.0150 })

      TextInput({ placeholder: '你的名字', text: this.myName })
        .fontFamily(UI_FONT)
        .fontSize(this.winW * 0.0320)
        .fontColor(WP_TEXT)
        .placeholderColor(WP_DIM)
        .backgroundColor('#1A1A1A')
        .height(this.winW * 0.1100)
        .width('100%')
        .margin({ top: this.winW * 0.0300 })
        .onChange((v: string) => {
          this.myName = v;
          Store.setStr('cortana.name', v);
        })
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300, top: this.winW * 0.0200 })
    .alignItems(HorizontalAlign.Start)
  }

  private colItems(): string[] {
    for (let i = 0; i < this.collections.length; i++) {
      if (this.collections[i].name === this.colOpen) {
        return this.collections[i].items;
      }
    }
    return [];
  }

  @Builder CollectionsBody() {
    Scroll() {
      Column() {
        if (this.colOpen.length === 0) {
          Text('开始使用你的收藏')
            .fontSize(this.winW * 0.0340)
            .fontColor(WP_ACCENT)
            .width('100%')
            .margin({ top: this.winW * 0.0200 })

          if (this.collections.length === 0) {
            Text('还没有收藏。在下面新建一个。')
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_SUB)
              .width('100%')
              .margin({ top: this.winW * 0.0150 })
          }

          ForEach(this.collections, (c: CdCollection, i: number) => {
            Row() {
              Text(c.name)
                .fontSize(this.winW * 0.0340)
                .fontColor(WP_TEXT)
                .layoutWeight(1)
              Text(String(c.items.length))
                .fontSize(this.winW * 0.0280)
                .fontColor(WP_SUB)
                .margin({ right: this.winW * 0.0150 })
              Text('\u203A')
                .fontSize(this.winW * 0.0450)
                .fontColor(WP_DIM)
            }
            .width('100%')
            .padding({
              top: this.winW * 0.0220,
              bottom: this.winW * 0.0220,
              left: this.winW * 0.0200,
              right: this.winW * 0.0200
            })
            .backgroundColor('#151515')
            .onClick(() => {
              this.colOpen = c.name;
              this.colItemInput = '';
            })
          }, (c: CdCollection, i: number) => c.name + String(i) + String(c.items.length))

          Text('新建收藏')
            .fontSize(this.winW * 0.0280)
            .fontColor(WP_SUB)
            .width('100%')
            .margin({ top: this.winW * 0.0350, bottom: this.winW * 0.0100 })
          Row({ space: this.winW * 0.0150 }) {
            TextInput({ placeholder: '菜谱、书、地方……', text: this.colInput })
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#1A1A1A')
              .height(this.winW * 0.1000)
              .layoutWeight(1)
              .onChange((v: string) => {
                this.colInput = v;
              })
              .onSubmit(() => {
                this.createCollection();
              })
            Text('创建')
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_ACCENT)
              .padding(this.winW * 0.0200)
              .onClick(() => {
                this.createCollection();
              })
          }
          .width('100%')
        } else {
          Text(this.colOpen)
            .fontSize(this.winW * 0.0440)
            .fontWeight(FontWeight.Lighter)
            .fontColor(WP_TEXT)
            .width('100%')

          if (this.colItems().length === 0) {
            Text('这个收藏还是空的。在下面添加一条。')
              .fontSize(this.winW * 0.0280)
              .fontColor(WP_SUB)
              .width('100%')
              .margin({ top: this.winW * 0.0150 })
          }

          ForEach(this.colItems(), (s: string, i: number) => {
            Text('· ' + s)
              .fontSize(this.winW * 0.0320)
              .fontColor(WP_TEXT)
              .width('100%')
              .padding({ top: this.winW * 0.0150, bottom: this.winW * 0.0150 })
          }, (s: string, i: number) => String(i) + s)

          Row({ space: this.winW * 0.0150 }) {
            TextInput({ placeholder: '添加标题…', text: this.colItemInput })
              .fontFamily(UI_FONT)
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_TEXT)
              .placeholderColor(WP_DIM)
              .backgroundColor('#1A1A1A')
              .height(this.winW * 0.1000)
              .layoutWeight(1)
              .onChange((v: string) => {
                this.colItemInput = v;
              })
              .onSubmit(() => {
                this.addColItem();
              })
            Text('添加')
              .fontSize(this.winW * 0.0300)
              .fontColor(WP_ACCENT)
              .padding(this.winW * 0.0200)
              .onClick(() => {
                this.addColItem();
              })
          }
          .width('100%')
          .margin({ top: this.winW * 0.0200 })

          Text('\u2039 全部收藏')
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_SUB)
            .width('100%')
            .padding({ top: this.winW * 0.0300 })
            .onClick(() => {
              this.colOpen = '';
            })
        }
      }
      .width('100%')
      .padding({ left: this.winW * 0.0300, right: this.winW * 0.0300 })
      .alignItems(HorizontalAlign.Start)
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  private engineName(): string {
    if (this.stEngine === 1) {
      return 'DuckDuckGo';
    }
    if (this.stEngine === 2) {
      return '百度';
    }
    return 'Bing';
  }

  private resetCortana(): void {
    this.stSuggest = true;
    Store.setBool('cortana.suggest', true);
    this.stEngine = 0;
    Store.setNum('cortana.engine', 0);
    this.stGreet = 0;
    Store.setNum('cortana.greet', 0);
    this.stSideAccent = false;
    Store.setBool('cortana.sideaccent', false);
    this.stSkin = 0;
    Store.setNum('cortana.skin', 0);
    this.stVoice = true;
    Store.setBool('cortana.voice', true);
    this.stSpeak = true;
    Store.setBool('cortana.speak', true);
    this.stLetters = false;
    Store.setBool('cortana.letters', false);
    this.stSounds = true;
    Store.setBool('cortana.sounds', true);
    this.wxCity = '';
    Store.setStr('cortana.wxcity', '');
    this.wxUnit = 0;
    Store.setNum('cortana.wxunit', 0);
    this.stAi = false;
    Store.setBool('cortana.ai', false);
    this.aiUrl = '';
    Store.setStr('cortana.aiurl', '');
    this.aiKey = '';
    Store.setStr('cortana.aikey', '');
    this.aiModel = '';
    Store.setStr('cortana.aimodel', '');
    this.aiSys = '';
    Store.setStr('cortana.aisys', '');
    this.customActs = [];
    Store.setStr('cortana.actions', '[]');
    promptAction.showToast({ message: '小娜设置已恢复默认' });
  }

  private greetingText(): string {
    if (this.stGreet === 1) {
      return this.myName.length > 0 ? '你好，' + this.myName : '你好';
    }
    if (this.stGreet === 2) {
      return '我在这里。';
    }
    return '我能帮你什么？';
  }

  private greetingName(): string {
    if (this.stGreet === 1) {
      return '你好';
    }
    if (this.stGreet === 2) {
      return '我在这里';
    }
    return '我能帮你什么？';
  }

  @Builder SetInputRow(k: string, v: string, ph: string, cb: (v: string) => void) {
    Row() {
      Text(k)
        .fontSize(this.winW * 0.0330)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .width(this.winW * 0.2300)
      TextInput({ placeholder: ph, text: v })
        .fontFamily(UI_FONT)
        .fontSize(this.winW * 0.0280)
        .fontColor(WP_TEXT)
        .placeholderColor(WP_DIM)
        .backgroundColor('#282828')
        .height(this.winW * 0.0900)
        .layoutWeight(1)
        .onChange((x: string) => {
          cb(x);
        })
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0200,
      right: this.winW * 0.0200,
      top: this.winW * 0.0100,
      bottom: this.winW * 0.0100
    })
    .backgroundColor('#1C1C1C')
    .alignItems(VerticalAlign.Center)
  }

  @Builder SetHead(t: string) {
    Text(t)
      .fontSize(this.winW * 0.0300)
      .fontFamily(UI_FONT_SEMIBOLD)
      .fontColor(WP_SUB)
      .width('100%')
      .padding({ left: this.winW * 0.0150, top: this.winW * 0.0400, bottom: this.winW * 0.0150 })
  }

  @Builder SetSwitchRow(k: string, on: boolean, cb: (v: boolean) => void) {
    Row() {
      Text(k)
        .fontSize(this.winW * 0.0330)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: on })
        .selectedColor(WP_ACCENT)
        .switchPointColor('#FFFFFF')
        .onChange((v: boolean) => {
          cb(v);
        })
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0200,
      right: this.winW * 0.0200,
      top: this.winW * 0.0100,
      bottom: this.winW * 0.0100
    })
    .backgroundColor('#1C1C1C')
  }

  @Builder SetCycleRow(k: string, v: string, tap: () => void) {
    Row() {
      Text(k)
        .fontSize(this.winW * 0.0330)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .layoutWeight(1)
      Text(v)
        .fontSize(this.winW * 0.0300)
        .fontColor(WP_SUB)
      Text(' \u203A')
        .fontSize(this.winW * 0.0360)
        .fontColor(WP_DIM)
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0200,
      right: this.winW * 0.0200,
      top: this.winW * 0.0280,
      bottom: this.winW * 0.0280
    })
    .backgroundColor('#1C1C1C')
    .onClick(tap)
  }

  @Builder SetInfoRow(k: string, v: string) {
    Row() {
      Text(k)
        .fontSize(this.winW * 0.0330)
        .fontFamily(UI_FONT)
        .fontColor(WP_TEXT)
        .layoutWeight(1)
      Text(v)
        .fontSize(this.winW * 0.0300)
        .fontColor(WP_SUB)
    }
    .width('100%')
    .padding({
      left: this.winW * 0.0200,
      right: this.winW * 0.0200,
      top: this.winW * 0.0280,
      bottom: this.winW * 0.0280
    })
    .backgroundColor('#1C1C1C')
  }

  @Builder SettingsBody() {
    Scroll() {
      Column() {
        this.SetHead('个性化')
        this.SetSwitchRow('在首页显示建议', this.stSuggest, (v: boolean) => {
          this.stSuggest = v;
          Store.setBool('cortana.suggest', v);
        })
        this.SetCycleRow('浏览器搜索引擎', this.engineName(), () => {
          this.stEngine = (this.stEngine + 1) % 3;
          Store.setNum('cortana.engine', this.stEngine);
        })
        this.SetCycleRow('空闲问候语', this.greetingName(), () => {
          this.stGreet = (this.stGreet + 1) % 3;
          Store.setNum('cortana.greet', this.stGreet);
        })
        this.SetSwitchRow('侧栏使用强调色', this.stSideAccent, (v: boolean) => {
          this.stSideAccent = v;
          Store.setBool('cortana.sideaccent', v);
        })
        this.SetCycleRow('圆球皮肤', this.stSkin === 1 ? '团团' : '小娜圆环', () => {
          this.stSkin = (this.stSkin + 1) % 2;
          Store.setNum('cortana.skin', this.stSkin);
        })

        this.SetHead('语音')
        this.SetSwitchRow('语音输入', this.stVoice, (v: boolean) => {
          this.stVoice = v;
          Store.setBool('cortana.voice', v);
        })
        this.SetSwitchRow('聆听声音', this.stSounds, (v: boolean) => {
          this.stSounds = v;
          Store.setBool('cortana.sounds', v);
        })
        this.SetSwitchRow('朗读回答', this.stSpeak, (v: boolean) => {
          this.stSpeak = v;
          Store.setBool('cortana.speak', v);
        })
        this.SetSwitchRow('聆听时显示文字', this.stLetters, (v: boolean) => {
          this.stLetters = v;
          Store.setBool('cortana.letters', v);
        })

        this.SetHead('天气')
        this.SetInputRow('天气城市', this.wxCity, '例如：北京', (v: string) => {
          this.wxCity = v;
          Store.setStr('cortana.wxcity', v);
        })
        this.SetCycleRow('温度单位', this.wxUnit === 1 ? '华氏 (°F)' : '摄氏 (°C)', () => {
          this.wxUnit = (this.wxUnit + 1) % 2;
          Store.setNum('cortana.wxunit', this.wxUnit);
        })

        this.SetHead('AI')
        this.SetSwitchRow('使用 AI 回答', this.stAi, (v: boolean) => {
          this.stAi = v;
          Store.setBool('cortana.ai', v);
        })
        this.SetInputRow('服务地址', this.aiUrl, 'https://…/v1/chat/completions', (v: string) => {
          this.aiUrl = v;
          Store.setStr('cortana.aiurl', v);
        })
        this.SetInputRow('API 密钥', this.aiKey, 'sk-…', (v: string) => {
          this.aiKey = v;
          Store.setStr('cortana.aikey', v);
        })
        this.SetInputRow('模型', this.aiModel, 'gpt-4o-mini / qwen2.5…', (v: string) => {
          this.aiModel = v;
          Store.setStr('cortana.aimodel', v);
        })
        this.SetInputRow('系统提示词', this.aiSys, '用简短的中文回答', (v: string) => {
          this.aiSys = v;
          Store.setStr('cortana.aisys', v);
        })

        this.SetHead('自定义动作')
        if (this.customActs.length === 0) {
          Text('还没有自定义动作。下面添加一条：说触发词，小娜就回你写好的话。')
            .fontSize(this.winW * 0.0260)
            .fontColor(WP_DIM)
            .width('100%')
            .padding({ left: this.winW * 0.0150, bottom: this.winW * 0.0100 })
        }
        ForEach(this.customActs, (a: CdAction, i: number) => {
          Row() {
            Column() {
              Text(a.trigger)
                .fontSize(this.winW * 0.0320)
                .fontFamily(UI_FONT_SEMIBOLD)
                .fontColor(WP_TEXT)
              Text(a.reply)
                .fontSize(this.winW * 0.0270)
                .fontColor(WP_SUB)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('×')
              .fontSize(this.winW * 0.0400)
              .fontColor(WP_DIM)
              .padding(this.winW * 0.0100)
              .onClick(() => {
                this.removeCustomAction(i);
              })
          }
          .width('100%')
          .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0180, bottom: this.winW * 0.0180 })
          .backgroundColor('#1C1C1C')
        }, (a: CdAction, i: number) => String(i) + a.trigger + a.reply)
        Row() {
          TextInput({ placeholder: '触发词（例如 早上好）', text: this.caTrigger })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0280)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#282828')
            .height(this.winW * 0.0900)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.caTrigger = v;
            })
        }
        .width('100%')
        .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0100, bottom: this.winW * 0.0100 })
        .backgroundColor('#1C1C1C')
        Row() {
          TextInput({ placeholder: '小娜的回复', text: this.caReply })
            .fontFamily(UI_FONT)
            .fontSize(this.winW * 0.0280)
            .fontColor(WP_TEXT)
            .placeholderColor(WP_DIM)
            .backgroundColor('#282828')
            .height(this.winW * 0.0900)
            .layoutWeight(1)
            .onChange((v: string) => {
              this.caReply = v;
            })
          Text('添加')
            .fontSize(this.winW * 0.0300)
            .fontColor(WP_ACCENT)
            .padding(this.winW * 0.0200)
            .onClick(() => {
              this.addCustomAction();
            })
        }
        .width('100%')
        .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200, top: this.winW * 0.0100, bottom: this.winW * 0.0100 })
        .backgroundColor('#1C1C1C')

        this.SetHead('关于')
        this.SetInfoRow('版本', '0.2.0')
        this.SetInfoRow('界面来源', 'Cortana-Electron (GPL-3.0)')
        this.SetInfoRow('许可证', 'GPL-3.0')

        Text('恢复默认设置')
          .fontSize(this.winW * 0.0300)
          .fontFamily(UI_FONT)
          .fontColor('#FF8080')
          .width('100%')
          .padding({ top: this.winW * 0.0300, bottom: this.winW * 0.0100 })
          .onClick(() => {
            this.resetCortana();
          })

        Text('这是 HarmonyOS 上的小娜：界面和圆环动画来自 Cortana-Electron。\n语音识别与朗读用的是鸿蒙 Core Speech Kit（中文）。\n天气数据来自 Open-Meteo；AI 回答要自己填兼容 OpenAI 的服务地址（Ollama、LM Studio 等都可以）。')
          .fontSize(this.winW * 0.0260)
          .fontColor(WP_DIM)
          .width('100%')
          .margin({ top: this.winW * 0.0300, bottom: this.winW * 0.0300 })
      }
      .width('100%')
      .padding({ left: this.winW * 0.0200, right: this.winW * 0.0200 })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        WpStatusBar()
        this.TopBar()

        if (this.view === V_HOME) {
          this.HomeBody()
          this.ScopeRow()
        } else if (this.view === V_RESULTS) {
          this.ResultBody()
        } else if (this.view === V_NOTEBOOK) {
          this.NotebookBody()
        } else if (this.view === V_NOTES) {
          this.NotesBody()
        } else if (this.view === V_TASKS) {
          this.TasksBody()
        } else if (this.view === V_MYDAY) {
          this.MyDayBody()
        } else if (this.view === V_ABOUTME) {
          this.AboutMeBody()
        } else if (this.view === V_COLLECTIONS) {
          this.CollectionsBody()
        } else if (this.view === V_SETTINGS) {
          this.SettingsBody()
        }

        if (this.view === V_HOME || this.view === V_RESULTS) {
          this.InputBar()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(WP_BG)

      if (this.menuOpen) {
        this.Drawer()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(WP_BG)
    .padding({ bottom: this.botInset })
  }
}
