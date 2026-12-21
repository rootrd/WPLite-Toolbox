import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/**
 * 极简持久化：用 preferences 存字符串/数字/布尔。
 * 结构化数据由调用方自己 JSON 序列化后存成字符串。
 */
export class Store {
  private static pref: preferences.Preferences | undefined = undefined;

  static init(ctx: common.Context): void {
    if (Store.pref !== undefined) {
      return;
    }
    try {
      const opt: preferences.Options = { name: 'wplite' };
      Store.pref = preferences.getPreferencesSync(ctx, opt);
    } catch (e) {
      Store.pref = undefined;
    }
  }

  static getStr(key: string, def: string): string {
    const p: preferences.Preferences | undefined = Store.pref;
    if (p === undefined) {
      return def;
    }
    try {
      const v: preferences.ValueType = p.getSync(key, def);
      if (typeof v === 'string') {
        return v;
      }
      return def;
    } catch (e) {
      return def;
    }
  }

  static setStr(key: string, value: string): void {
    const p: preferences.Preferences | undefined = Store.pref;
    if (p === undefined) {
      return;
    }
    try {
      p.putSync(key, value);
      p.flush();
    } catch (e) {
    }
  }

  static getBool(key: string, def: boolean): boolean {
    const p: preferences.Preferences | undefined = Store.pref;
    if (p === undefined) {
      return def;
    }
    try {
      const v: preferences.ValueType = p.getSync(key, def);
      if (typeof v === 'boolean') {
        return v;
      }
      return def;
    } catch (e) {
      return def;
    }
  }

  static setBool(key: string, value: boolean): void {
    const p: preferences.Preferences | undefined = Store.pref;
    if (p === undefined) {
      return;
    }
    try {
      p.putSync(key, value);
      p.flush();
    } catch (e) {
    }
  }

  static getNum(key: string, def: number): number {
    const p: preferences.Preferences | undefined = Store.pref;
    if (p === undefined) {
      return def;
    }
    try {
      const v: preferences.ValueType = p.getSync(key, def);
      if (typeof v === 'number') {
        return v;
      }
      return def;
    } catch (e) {
      return def;
    }
  }

  static setNum(key: string, value: number): void {
    const p: preferences.Preferences | undefined = Store.pref;
    if (p === undefined) {
      return;
    }
    try {
      p.putSync(key, value);
      p.flush();
    } catch (e) {
    }
  }
}

export function pad2(n: number): string {
  return n < 10 ? '0' + n : String(n);
}

export function dayKey(y: number, m: number, d: number): string {
  return y + '-' + pad2(m + 1) + '-' + pad2(d);
}
