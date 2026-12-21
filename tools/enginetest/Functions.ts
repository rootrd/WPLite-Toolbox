/**
 * Transcendental and elementary functions on Dec values.
 * Series are evaluated with guard digits (working precision = display precision + 10).
 */
import { Dec, decAdd, decSub, decMul, decDiv, decRound, decPowInt, decCompare, decIsInteger, decTrunc } from './Dec.ts';

const GUARD = 10;

export class NumFns {
  private static piCache: Dec | null = null;
  private static piCachePrec: number = 0;
  private static ln2Cache: Dec | null = null;
  private static ln2CachePrec: number = 0;
  private static ln10Cache: Dec | null = null;
  private static ln10CachePrec: number = 0;
  private static eCache: Dec | null = null;
  private static eCachePrec: number = 0;

  static mul(a: Dec, b: Dec, p: number): Dec {
    return decRound(decMul(a, b), p);
  }

  static div(a: Dec, b: Dec, p: number): Dec {
    return decDiv(a, b, p);
  }

  static add(a: Dec, b: Dec, p: number): Dec {
    return decRound(decAdd(a, b, p + 5), p);
  }

  static sub(a: Dec, b: Dec, p: number): Dec {
    return decRound(decSub(a, b, p + 5), p);
  }

  static small(n: number): Dec {
    return Dec.fromNumber(n);
  }

  static pow10(k: number): Dec {
    const r = new Dec();
    r.d = [1];
    r.exp = k;
    return r;
  }

  /** rough double value, used only for argument reduction */
  static toDouble(x: Dec): number {
    if (x.isZero()) {
      return 0;
    }
    const ds = Dec.digitsToString(x.d);
    const lead = ds.length > 17 ? ds.substring(0, 17) : ds;
    let v = 0;
    for (let i = 0; i < lead.length; i++) {
      v = v * 10 + (lead.charCodeAt(i) - 48);
    }
    let scale = x.exp + ds.length - lead.length;
    while (scale > 0) {
      v *= 10;
      scale--;
      if (!isFinite(v)) {
        return x.neg ? -Infinity : Infinity;
      }
    }
    while (scale < 0) {
      v /= 10;
      scale++;
    }
    return x.neg ? -v : v;
  }

  static eps(p: number): Dec {
    const r = new Dec();
    r.d = [1];
    r.exp = -p - GUARD;
    return r;
  }

  static isTiny(x: Dec, p: number): boolean {
    if (x.isZero()) {
      return true;
    }
    // |x| < 10^-(p+guard)
    return x.exp + x.d.length < -(p + GUARD);
  }

  static pi(p: number): Dec {
    const wp = p + GUARD;
    if (NumFns.piCache !== null && NumFns.piCachePrec >= wp) {
      return NumFns.piCache;
    }
    // Machin: pi = 16*atan(1/5) - 4*atan(1/239)
    const a = NumFns.atanSeries(NumFns.div(Dec.one(), NumFns.small(5), wp), wp);
    const b = NumFns.atanSeries(NumFns.div(Dec.one(), NumFns.small(239), wp), wp);
    const pi = NumFns.sub(NumFns.mul(NumFns.small(16), a, wp), NumFns.mul(NumFns.small(4), b, wp), wp);
    NumFns.piCache = pi;
    NumFns.piCachePrec = wp;
    return pi;
  }

  static ln2(p: number): Dec {
    const wp = p + GUARD;
    if (NumFns.ln2Cache !== null && NumFns.ln2CachePrec >= wp) {
      return NumFns.ln2Cache;
    }
    // ln 2 = 2 * atanh(1/3)
    const r = NumFns.atanhSeries(NumFns.div(Dec.one(), NumFns.small(3), wp), wp);
    NumFns.ln2Cache = r;
    NumFns.ln2CachePrec = wp;
    return r;
  }

  static ln10(p: number): Dec {
    const wp = p + GUARD;
    if (NumFns.ln10Cache !== null && NumFns.ln10CachePrec >= wp) {
      return NumFns.ln10Cache;
    }
    // ln(10) = ln(2) + ln(5)
    const ln5 = NumFns.lnPositive(NumFns.small(5), wp, 0);
    const res = NumFns.add(NumFns.ln2(wp), ln5, wp);
    NumFns.ln10Cache = res;
    NumFns.ln10CachePrec = wp;
    return res;
  }

  static e(p: number): Dec {
    const wp = p + GUARD;
    if (NumFns.eCache !== null && NumFns.eCachePrec >= wp) {
      return NumFns.eCache;
    }
    const r = NumFns.exp(Dec.one(), wp);
    NumFns.eCache = r;
    NumFns.eCachePrec = wp;
    return r;
  }

  /** atan via Taylor for |x| <= 0.5 */
  private static atanSeries(x: Dec, wp: number): Dec {
    const x2 = NumFns.mul(x, x, wp);
    let term = x.clone();
    let sum = x.clone();
    let n = 1;
    const limit = 10000;
    while (n < limit) {
      term = NumFns.mul(term, x2, wp);
      const denom = NumFns.small(2 * n + 1);
      const part = NumFns.div(term, denom, wp);
      if (n % 2 === 1) {
        sum = NumFns.sub(sum, part, wp);
      } else {
        sum = NumFns.add(sum, part, wp);
      }
      if (NumFns.isTiny(part, wp)) {
        break;
      }
      n++;
    }
    return sum;
  }

  private static atanhSeries(t: Dec, wp: number): Dec {
    const t2 = NumFns.mul(t, t, wp);
    let term = t.clone();
    let sum = t.clone();
    let n = 1;
    while (n < 10000) {
      term = NumFns.mul(term, t2, wp);
      const part = NumFns.div(term, NumFns.small(2 * n + 1), wp);
      sum = NumFns.add(sum, part, wp);
      if (NumFns.isTiny(part, wp)) {
        break;
      }
      n++;
    }
    // 2*atanh(t) = ln((1+t)/(1-t))
    return NumFns.mul(NumFns.small(2), sum, wp);
  }

  static atan(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    if (x.isZero()) {
      return new Dec();
    }
    const neg = x.isNeg();
    const ax = x.abs();
    let r = NumFns.atanPositive(ax, wp);
    if (neg) {
      r = r.negate();
    }
    return decRound(r, p);
  }

  private static atanPositive(x: Dec, wp: number): Dec {
    const half = NumFns.div(Dec.one(), NumFns.small(2), wp);
    if (decCompare(x, NumFns.small(1)) > 0) {
      const inv = NumFns.div(Dec.one(), x, wp);
      return NumFns.sub(NumFns.div(NumFns.pi(wp), NumFns.small(2), wp), NumFns.atanPositive(inv, wp), wp);
    }
    if (decCompare(x, half) > 0) {
      // atan(x) = 2*atan(x / (1+sqrt(1+x^2)))
      const sq = NumFns.add(Dec.one(), NumFns.mul(x, x, wp), wp);
      const rt = NumFns.sqrt(sq, wp);
      const t = NumFns.div(x, NumFns.add(Dec.one(), rt, wp), wp);
      return NumFns.mul(NumFns.small(2), NumFns.atanPositive(t, wp), wp);
    }
    return NumFns.atanSeries(x, wp);
  }

  static ln(x: Dec, p: number): Dec {
    if (x.sign() <= 0) {
      throw new Error('Invalid input');
    }
    const wp = p + GUARD;
    return decRound(NumFns.lnPositive(x, wp, 0), p);
  }

  /**
   * ln for x > 0.  Splits x into m * 10^e with m in [1,10), then further into
   * m = n * 2^k with n in [1,2).
   */
  private static lnPositive(x: Dec, wp: number, depth: number): Dec {
    const ds = Dec.digitsToString(x.d);
    const exponent = x.exp + ds.length;
    const take = Math.min(ds.length, 18);
    const mDigits = ds.substring(0, take);
    let m = Dec.parse(mDigits);
    // x = m * 10^e with m in [1, 10)
    m.exp = -(take - 1);
    const e = exponent - 1;
    let k = 0;
    while (m.cmp(NumFns.small(2)) >= 0) {
      m = NumFns.div(m, NumFns.small(2), wp + 5);
      k++;
    }
    const t = NumFns.div(NumFns.sub(m, Dec.one(), wp), NumFns.add(m, Dec.one(), wp), wp);
    let result = NumFns.atanhSeries(t, wp);
    if (k > 0) {
      result = NumFns.add(result, NumFns.mul(NumFns.small(k), NumFns.ln2(wp), wp), wp);
    }
    if (e !== 0) {
      result = NumFns.add(result, NumFns.mul(NumFns.small(e), NumFns.ln10(wp), wp), wp);
    }
    return result;
  }

  static exp(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    if (x.isZero()) {
      return Dec.one();
    }
    const dbl = NumFns.toDouble(x);
    if (!isFinite(dbl) || dbl > 23030) {
      throw new Error('Overflow');
    }
    if (dbl < -23030) {
      return new Dec();
    }
    const ln2 = NumFns.ln2(wp);
    const kEst = Math.round(dbl / 0.6931471805599453);
    const kDec = NumFns.small(kEst);
    let r = NumFns.sub(x, NumFns.mul(kDec, ln2, wp), wp);
    // taylor
    let term = Dec.one();
    let sum = Dec.one();
    let n = 1;
    while (n < 10000) {
      term = NumFns.div(NumFns.mul(term, r, wp), NumFns.small(n), wp);
      sum = NumFns.add(sum, term, wp);
      if (NumFns.isTiny(term, wp)) {
        break;
      }
      n++;
    }
    if (kEst !== 0) {
      const kk = Math.abs(kEst);
      // 2^k as integer
      let p2 = Dec.one();
      let base = NumFns.small(2);
      let n2 = kk;
      while (n2 > 0) {
        if (n2 % 2 === 1) {
          p2 = decMul(p2, base);
        }
        n2 = Math.floor(n2 / 2);
        if (n2 > 0) {
          base = decMul(base, base);
        }
      }
      if (kEst > 0) {
        sum = NumFns.mul(sum, p2, wp + 5);
      } else {
        sum = NumFns.div(sum, p2, wp);
      }
    }
    return decRound(sum, p);
  }

  static sqrt(x: Dec, p: number): Dec {
    if (x.isNeg()) {
      throw new Error('Invalid input');
    }
    if (x.isZero()) {
      return new Dec();
    }
    const wp = p + GUARD + 5;
    // write x = m * 10^(2j) with m a plain integer
    let d = x.d.slice();
    let e = x.exp;
    if (e % 2 !== 0) {
      const scaled: number[] = [0];
      for (let i = 0; i < d.length; i++) {
        scaled.push(d[i]);
      }
      d = scaled;
      e -= 1;
    }
    const j = e / 2;
    const m = new Dec();
    m.d = d;
    m.exp = 0;
    const guess = NumFns.small(Math.sqrt(NumFns.toDouble(m)));
    let y = guess;
    for (let i = 0; i < 100; i++) {
      const next = NumFns.div(NumFns.add(y, NumFns.div(m, y, wp), wp), NumFns.small(2), wp);
      if (decCompare(next, y) === 0) {
        y = next;
        break;
      }
      y = next;
    }
    const r = new Dec();
    r.d = y.d.slice();
    r.exp = y.exp + j;
    r.neg = false;
    return decRound(r, p);
  }

  static root(x: Dec, n: number, p: number): Dec {
    if (n === 2) {
      return NumFns.sqrt(x, p);
    }
    if (x.isNeg() && Math.abs(n) % 2 === 0) {
      throw new Error('Invalid input');
    }
    const wp = p + GUARD;
    const lnAbs = NumFns.lnPositive(x.abs(), wp, 0);
    const q = NumFns.div(lnAbs, NumFns.small(n), wp);
    let r = NumFns.exp(q, wp);
    if (x.isNeg()) {
      r = r.negate();
    }
    return decRound(r, p);
  }

  static sin(x: Dec, p: number): Dec {
    return NumFns.sinCos(x, p, false);
  }

  static cos(x: Dec, p: number): Dec {
    return NumFns.sinCos(x, p, true);
  }

  private static sinCos(x: Dec, p: number, isCos: boolean): Dec {
    const wp = p + GUARD + 5;
    const pi = NumFns.pi(wp);
    const twoPi = NumFns.mul(pi, NumFns.small(2), wp);
    const dbl = NumFns.toDouble(x);
    if (!isFinite(dbl)) {
      throw new Error('Invalid input');
    }
    const n = Math.round(dbl / (2 * 3.141592653589793));
    let r = NumFns.sub(x, NumFns.mul(NumFns.small(n), twoPi, wp), wp);
    // bring to [-pi, pi]
    const cmpPi = decCompare(r.abs(), pi);
    if (cmpPi > 0) {
      if (!r.isNeg()) {
        r = NumFns.sub(r, twoPi, wp);
      } else {
        r = NumFns.add(r, twoPi, wp);
      }
    }
    const r2 = NumFns.mul(r, r, wp);
    let term = isCos ? Dec.one() : r.clone();
    let sum = term.clone();
    let k = 1;
    while (k < 10000) {
      const denom = isCos ? (2 * k) * (2 * k - 1) : (2 * k) * (2 * k + 1);
      term = NumFns.div(NumFns.mul(term, r2, wp), NumFns.small(denom), wp);
      if (k % 2 === 1) {
        sum = NumFns.sub(sum, term, wp);
      } else {
        sum = NumFns.add(sum, term, wp);
      }
      if (NumFns.isTiny(term, wp)) {
        break;
      }
      k++;
    }
    return decRound(sum, p);
  }

  static tan(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    const s = NumFns.sin(x, wp);
    const c = NumFns.cos(x, wp);
    if (c.isZero()) {
      throw new Error('Divide by zero');
    }
    return decRound(NumFns.div(s, c, wp), p);
  }

  static asin(x: Dec, p: number): Dec {
    if (decCompare(x.abs(), Dec.one()) > 0) {
      throw new Error('Invalid input');
    }
    const wp = p + GUARD;
    const one = Dec.one();
    const denom = NumFns.sqrt(NumFns.sub(one, NumFns.mul(x, x, wp), wp), wp);
    if (denom.isZero()) {
      const half = NumFns.div(NumFns.pi(wp), NumFns.small(2), wp);
      return decRound(x.isNeg() ? half.negate() : half, p);
    }
    return decRound(NumFns.atan(NumFns.div(x, denom, wp), wp), p);
  }

  static acos(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    const s = NumFns.asin(x, wp);
    return decRound(NumFns.sub(NumFns.div(NumFns.pi(wp), NumFns.small(2), wp), s, wp), p);
  }

  static sinh(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    const e1 = NumFns.exp(x, wp);
    const e2 = NumFns.exp(x.negate(), wp);
    return decRound(NumFns.div(NumFns.sub(e1, e2, wp), NumFns.small(2), wp), p);
  }

  static cosh(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    const e1 = NumFns.exp(x, wp);
    const e2 = NumFns.exp(x.negate(), wp);
    return decRound(NumFns.div(NumFns.add(e1, e2, wp), NumFns.small(2), wp), p);
  }

  static tanh(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    const e1 = NumFns.exp(NumFns.mul(NumFns.small(2), x, wp), wp);
    const t = NumFns.div(NumFns.sub(e1, Dec.one(), wp), NumFns.add(e1, Dec.one(), wp), wp);
    return decRound(t, p);
  }

  static asinh(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    const t = NumFns.add(x, NumFns.sqrt(NumFns.add(NumFns.mul(x, x, wp), Dec.one(), wp), wp), wp);
    return decRound(NumFns.ln(t, wp), p);
  }

  static acosh(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    if (decCompare(x, Dec.one()) < 0) {
      throw new Error('Invalid input');
    }
    const t = NumFns.add(x, NumFns.sqrt(NumFns.sub(NumFns.mul(x, x, wp), Dec.one(), wp), wp), wp);
    return decRound(NumFns.ln(t, wp), p);
  }

  static atanh(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    if (decCompare(x.abs(), Dec.one()) >= 0) {
      throw new Error('Invalid input');
    }
    const t = NumFns.div(NumFns.add(Dec.one(), x, wp), NumFns.sub(Dec.one(), x, wp), wp);
    return decRound(NumFns.mul(NumFns.small(0.5), NumFns.ln(t, wp), wp), p);
  }

  static log10(x: Dec, p: number): Dec {
    const wp = p + GUARD;
    if (x.sign() <= 0) {
      throw new Error('Invalid input');
    }
    return decRound(NumFns.div(NumFns.lnPositive(x, wp, 0), NumFns.ln10(wp), wp), p);
  }

  static log(base: Dec, x: Dec, p: number): Dec {
    const wp = p + GUARD;
    if (x.sign() <= 0 || base.sign() <= 0 || decCompare(base, Dec.one()) === 0) {
      throw new Error('Invalid input');
    }
    return decRound(NumFns.div(NumFns.lnPositive(x, wp, 0), NumFns.lnPositive(base, wp, 0), wp), p);
  }

  static pow(x: Dec, y: Dec, p: number): Dec {
    if (decIsInteger(y) && y.exp + y.d.length < 7) {
      const n = NumFns.toDouble(y);
      return decPowInt(x, n, p);
    }
    if (x.sign() === 0) {
      return new Dec();
    }
    if (x.isNeg()) {
      throw new Error('Invalid input');
    }
    const wp = p + GUARD;
    const l = NumFns.lnPositive(x, wp, 0);
    return decRound(NumFns.exp(NumFns.mul(y, l, wp), wp), p);
  }

  static factorial(n: Dec, p: number): Dec {
    if (!decIsInteger(n) || n.isNeg()) {
      throw new Error('Invalid input');
    }
    const dbl = NumFns.toDouble(n);
    if (dbl > 3000) {
      throw new Error('Overflow');
    }
    let acc = Dec.one();
    for (let i = 2; i <= dbl; i++) {
      acc = decMul(acc, NumFns.small(i));
      if (acc.d.length > 4000) {
        throw new Error('Overflow');
      }
    }
    return decRound(acc, p);
  }
}

