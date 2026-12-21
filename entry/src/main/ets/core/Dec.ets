/**
 * Microsoft Calculator - HarmonyOS port
 * Arbitrary precision decimal core (mirrors CalcManager rational arithmetic semantics).
 *
 * A value is (-1)^neg * (digits as integer) * 10^exp.
 * digits is little-endian base 10, high zeros trimmed, [] means zero.
 */

class DivMod {
  q: number[];
  r: number[];

  constructor(q: number[], r: number[]) {
    this.q = q;
    this.r = r;
  }
}

function trimHigh(d: number[]): number[] {
  let n = d.length;
  while (n > 0 && d[n - 1] === 0) {
    n--;
  }
  if (n === d.length) {
    return d;
  }
  return d.slice(0, n);
}

function cmpMag(a: number[], b: number[]): number {
  if (a.length !== b.length) {
    return a.length > b.length ? 1 : -1;
  }
  for (let i = a.length - 1; i >= 0; i--) {
    if (a[i] !== b[i]) {
      return a[i] > b[i] ? 1 : -1;
    }
  }
  return 0;
}

function addMag(a: number[], b: number[]): number[] {
  const out: number[] = [];
  let carry = 0;
  const n = Math.max(a.length, b.length);
  for (let i = 0; i < n; i++) {
    const s = (i < a.length ? a[i] : 0) + (i < b.length ? b[i] : 0) + carry;
    out.push(s % 10);
    carry = s >= 10 ? 1 : 0;
  }
  if (carry > 0) {
    out.push(carry);
  }
  return trimHigh(out);
}

/** a - b, requires |a| >= |b| */
function subMag(a: number[], b: number[]): number[] {
  const out: number[] = [];
  let borrow = 0;
  for (let i = 0; i < a.length; i++) {
    let s = a[i] - (i < b.length ? b[i] : 0) - borrow;
    if (s < 0) {
      s += 10;
      borrow = 1;
    } else {
      borrow = 0;
    }
    out.push(s);
  }
  return trimHigh(out);
}

function mulMag(a: number[], b: number[]): number[] {
  if (a.length === 0 || b.length === 0) {
    return [];
  }
  const out: number[] = new Array<number>(a.length + b.length).fill(0);
  for (let i = 0; i < a.length; i++) {
    const ai = a[i];
    if (ai === 0) {
      continue;
    }
    let carry = 0;
    for (let j = 0; j < b.length; j++) {
      const cur = out[i + j] + ai * b[j] + carry;
      out[i + j] = cur % 10;
      carry = Math.floor(cur / 10);
    }
    let k = i + b.length;
    while (carry > 0) {
      const cur = out[k] + carry;
      out[k] = cur % 10;
      carry = Math.floor(cur / 10);
      k++;
    }
  }
  return trimHigh(out);
}

function incMag(a: number[], v: number): number[] {
  const out = a.slice();
  let carry = v;
  let i = 0;
  while (carry > 0) {
    if (i >= out.length) {
      out.push(0);
    }
    const s = out[i] + carry;
    out[i] = s % 10;
    carry = Math.floor(s / 10);
    i++;
  }
  return trimHigh(out);
}

function divmodMag(a: number[], b: number[]): DivMod {
  if (b.length === 0) {
    throw new Error('division by zero');
  }
  const q: number[] = new Array<number>(a.length).fill(0);
  let rem: number[] = [];
  for (let i = a.length - 1; i >= 0; i--) {
    rem.unshift(a[i]);
    rem = trimHigh(rem);
    let digit = 0;
    while (cmpMag(rem, b) >= 0) {
      rem = subMag(rem, b);
      digit++;
    }
    q[i] = digit;
  }
  return new DivMod(trimHigh(q), trimHigh(rem));
}

function shiftLow(a: number[], k: number): number[] {
  if (a.length === 0) {
    return [];
  }
  if (k <= 0) {
    return a;
  }
  const out: number[] = new Array<number>(k).fill(0);
  for (let i = 0; i < a.length; i++) {
    out.push(a[i]);
  }
  return out;
}

export class Dec {
  neg: boolean = false;
  d: number[] = [];
  exp: number = 0;

  static zero(): Dec {
    return new Dec();
  }

  static one(): Dec {
    const r = new Dec();
    r.d = [1];
    r.exp = 0;
    return r;
  }

  static fromNumber(v: number): Dec {
    return Dec.parse(Dec.numberToString(v));
  }

  static numberToString(v: number): string {
    if (!isFinite(v)) {
      throw new Error('non finite number');
    }
    const s = v.toString();
    if (s.indexOf('e') < 0 && s.indexOf('E') < 0) {
      return s;
    }
    return Dec.expandExponential(s);
  }

  static expandExponential(s: string): string {
    let neg = false;
    let t = s;
    if (t.startsWith('-')) {
      neg = true;
      t = t.substring(1);
    } else if (t.startsWith('+')) {
      t = t.substring(1);
    }
    const ePos = t.search(/[eE]/);
    const mant = t.substring(0, ePos);
    const eVal = parseInt(t.substring(ePos + 1), 10);
    const dot = mant.indexOf('.');
    const digits = dot >= 0 ? mant.substring(0, dot) + mant.substring(dot + 1) : mant;
    const pointPos = (dot >= 0 ? dot : mant.length) + eVal;
    let out: string;
    if (pointPos <= 0) {
      out = '0.' + new Array<string>(-pointPos).fill('0').join('') + digits;
    } else if (pointPos >= digits.length) {
      out = digits + new Array<string>(pointPos - digits.length).fill('0').join('');
    } else {
      out = digits.substring(0, pointPos) + '.' + digits.substring(pointPos);
    }
    return (neg ? '-' : '') + out;
  }

  static parse(s: string): Dec {
    const r = new Dec();
    let t = s.trim();
    if (t.length === 0) {
      return r;
    }
    if (t.startsWith('-')) {
      r.neg = true;
      t = t.substring(1);
    } else if (t.startsWith('+')) {
      t = t.substring(1);
    }
    let expPart = 0;
    const ePos = t.search(/[eE]/);
    if (ePos >= 0) {
      expPart = parseInt(t.substring(ePos + 1), 10);
      if (isNaN(expPart)) {
        expPart = 0;
      }
      t = t.substring(0, ePos);
    }
    const dot = t.indexOf('.');
    let intPart = t;
    let fracPart = '';
    if (dot >= 0) {
      intPart = t.substring(0, dot);
      fracPart = t.substring(dot + 1);
    }
    const all = intPart + fracPart;
    const digits: number[] = [];
    for (let i = all.length - 1; i >= 0; i--) {
      const c = all.charCodeAt(i) - 48;
      if (c < 0 || c > 9) {
        continue;
      }
      digits.push(c);
    }
    const trimmed = trimHigh(digits);
    if (trimmed.length === 0) {
      return new Dec();
    }
    r.d = trimmed;
    r.exp = expPart - fracPart.length;
    r.normalize();
    return r;
  }

  clone(): Dec {
    const r = new Dec();
    r.neg = this.neg;
    r.d = this.d.slice();
    r.exp = this.exp;
    return r;
  }

  normalize(): void {
    this.d = trimHigh(this.d);
    if (this.d.length === 0) {
      this.neg = false;
      this.exp = 0;
      this.d = [];
      return;
    }
    // strip insignificant fractional zeros: 10.000 -> 10
    while (this.exp < 0 && this.d.length > 0 && this.d[0] === 0) {
      this.d = this.d.slice(1);
      this.exp++;
    }
    if (this.d.length === 0) {
      this.neg = false;
      this.exp = 0;
    }
  }

  isZero(): boolean {
    return this.d.length === 0;
  }

  sign(): number {
    if (this.d.length === 0) {
      return 0;
    }
    return this.neg ? -1 : 1;
  }

  isNeg(): boolean {
    return this.neg && this.d.length > 0;
  }

  negate(): Dec {
    const r = this.clone();
    if (r.d.length > 0) {
      r.neg = !r.neg;
    }
    return r;
  }

  abs(): Dec {
    const r = this.clone();
    r.neg = false;
    return r;
  }

  cmpAbs(o: Dec): number {
    if (this.d.length === 0 && o.d.length === 0) {
      return 0;
    }
    if (this.d.length === 0) {
      return -1;
    }
    if (o.d.length === 0) {
      return 1;
    }
    const ea = this.exp + this.d.length;
    const eb = o.exp + o.d.length;
    if (ea !== eb) {
      return ea > eb ? 1 : -1;
    }
    // same decimal magnitude: compare digit by digit, aligned on the decimal point
    const hi = ea - 1;
    const lo = Math.min(this.exp, o.exp);
    const aLo = this.exp;
    const bLo = o.exp;
    for (let pos = hi; pos >= lo; pos--) {
      const ai = pos - aLo;
      const bi = pos - bLo;
      const a = ai >= 0 && ai < this.d.length ? this.d[ai] : 0;
      const b = bi >= 0 && bi < o.d.length ? o.d[bi] : 0;
      if (a !== b) {
        return a > b ? 1 : -1;
      }
    }
    return 0;
  }

  cmp(o: Dec): number {
    const sa = this.sign();
    const sb = o.sign();
    if (sa !== sb) {
      return sa > sb ? 1 : -1;
    }
    if (sa === 0) {
      return 0;
    }
    const m = this.cmpAbs(o);
    return sa > 0 ? m : -m;
  }

  toPlainString(): string {
    if (this.d.length === 0) {
      return '0';
    }
    const ds = Dec.digitsToString(this.d);
    const point = this.exp + ds.length;
    let body: string;
    if (point <= 0) {
      body = '0.' + new Array<string>(-point).fill('0').join('') + ds;
    } else if (point >= ds.length) {
      body = ds + new Array<string>(point - ds.length).fill('0').join('');
    } else {
      body = ds.substring(0, point) + '.' + ds.substring(point);
    }
    return (this.neg ? '-' : '') + body;
  }

  static digitsToString(d: number[]): string {
    let s = '';
    for (let i = d.length - 1; i >= 0; i--) {
      s += String.fromCharCode(48 + d[i]);
    }
    return s;
  }

  sigDigits(): number {
    return this.d.length;
  }

  isIntegerValue(): boolean {
    return this.exp >= 0;
  }
}

/** Round to p significant digits, half away from zero (CalcManager behavior). */
export function decRound(x: Dec, p: number): Dec {
  if (x.d.length === 0 || x.d.length <= p) {
    return x.clone();
  }
  const drop = x.d.length - p;
  const kept = x.d.slice(drop);
  const firstDropped = x.d[drop - 1];
  const r = new Dec();
  r.neg = x.neg;
  r.exp = x.exp + drop;
  r.d = kept;
  if (firstDropped >= 5) {
    r.d = incMag(r.d, 1);
    if (r.d.length > p) {
      r.exp += r.d.length - p;
      r.d = r.d.slice(r.d.length - p);
    }
  }
  r.normalize();
  return r;
}

export function decAdd(a: Dec, b: Dec, maxAlign: number): Dec {
  if (a.d.length === 0) {
    return b.clone();
  }
  if (b.d.length === 0) {
    return a.clone();
  }
  // Only a difference in decimal magnitude makes the smaller operand irrelevant;
  // equal magnitudes may still cancel exactly (1 - 1.000... = 0).
  const magA = a.exp + a.d.length;
  const magB = b.exp + b.d.length;
  if (Math.abs(magA - magB) > maxAlign) {
    return (magA > magB ? a : b).clone();
  }
  const e = Math.min(a.exp, b.exp);
  const sa = a.exp - e;
  const sb = b.exp - e;
  const da = shiftLow(a.d, sa);
  const db = shiftLow(b.d, sb);
  const r = new Dec();
  r.exp = e;
  if (a.neg === b.neg) {
    r.neg = a.neg;
    r.d = addMag(da, db);
  } else {
    const c = cmpMag(da, db);
    if (c === 0) {
      return new Dec();
    }
    if (c > 0) {
      r.neg = a.neg;
      r.d = subMag(da, db);
    } else {
      r.neg = b.neg;
      r.d = subMag(db, da);
    }
  }
  r.normalize();
  return r;
}

export function decSub(a: Dec, b: Dec, maxAlign: number): Dec {
  return decAdd(a, b.negate(), maxAlign);
}

export function decMul(a: Dec, b: Dec): Dec {
  const r = new Dec();
  if (a.d.length === 0 || b.d.length === 0) {
    return r;
  }
  r.neg = a.neg !== b.neg;
  r.d = mulMag(a.d, b.d);
  r.exp = a.exp + b.exp;
  r.normalize();
  return r;
}

/** divide, keeping p significant digits */
export function decDiv(a: Dec, b: Dec, p: number): Dec {
  if (b.d.length === 0) {
    throw new Error('divide by zero');
  }
  if (a.d.length === 0) {
    return new Dec();
  }
  const scale = p + 3 - a.d.length + b.d.length;
  let num: number[];
  if (scale >= 0) {
    num = shiftLow(a.d, scale);
  } else {
    num = a.d.slice(-scale);
  }
  const dm = divmodMag(num, b.d);
  const r = new Dec();
  r.neg = a.neg !== b.neg;
  r.d = dm.q;
  r.exp = a.exp - b.exp - scale;
  r.normalize();
  return decRound(r, p);
}

export function decPowInt(x: Dec, y: number, p: number): Dec {
  let n = Math.abs(Math.trunc(y));
  let base = y < 0 ? decDiv(Dec.one(), x, p + 4) : x.clone();
  let result = Dec.one();
  while (n > 0) {
    if (n % 2 === 1) {
      result = decRound(decMul(result, base), p + 4);
    }
    n = Math.floor(n / 2);
    if (n > 0) {
      base = decRound(decMul(base, base), p + 4);
    }
  }
  return decRound(result, p);
}

export function decCompare(a: Dec, b: Dec): number {
  return a.cmp(b);
}

export function decIsInteger(x: Dec): boolean {
  if (x.d.length === 0) {
    return true;
  }
  if (x.exp >= 0) {
    return true;
  }
  const frac = -x.exp;
  if (frac >= x.d.length) {
    return false;
  }
  for (let i = 0; i < frac; i++) {
    if (x.d[i] !== 0) {
      return false;
    }
  }
  return true;
}

/** truncate toward zero */
export function decTrunc(x: Dec): Dec {
  if (x.exp >= 0 || x.d.length === 0) {
    return x.clone();
  }
  const cut = -x.exp;
  if (cut >= x.d.length) {
    return new Dec();
  }
  const r = new Dec();
  r.neg = x.neg;
  r.d = x.d.slice(cut);
  r.exp = 0;
  r.normalize();
  return r;
}

export function decFloor(x: Dec): Dec {
  const t = decTrunc(x);
  if (x.neg && !decIsInteger(x)) {
    return decSub(t, Dec.one(), 100);
  }
  return t;
}

export function decCeil(x: Dec): Dec {
  const t = decTrunc(x);
  if (!x.neg && !decIsInteger(x)) {
    return decAdd(t, Dec.one(), 100);
  }
  return t;
}

function groupInteger(s: string): string {
  let neg = false;
  let t = s;
  if (t.startsWith('-')) {
    neg = true;
    t = t.substring(1);
  }
  const dot = t.indexOf('.');
  const ip = dot >= 0 ? t.substring(0, dot) : t;
  const fp = dot >= 0 ? t.substring(dot) : '';
  let out = '';
  let count = 0;
  for (let i = ip.length - 1; i >= 0; i--) {
    out = ip.charAt(i) + out;
    count++;
    if (count % 3 === 0 && i > 0) {
      out = ',' + out;
    }
  }
  return (neg ? '-' : '') + out + fp;
}

export class FormatOptions {
  group: boolean = true;
  maxExpDigits: number = 4;
}

/**
 * Format like CalcManager NumberToString(Float):
 *  - scientific when the integer part exceeds p digits, or when more than p
 *    fractional digits would be needed and the value is below 0.01
 *  - otherwise plain decimal with trailing zeros trimmed
 */
export function decFormat(x: Dec, p: number, opts: FormatOptions): string {
  if (x.d.length === 0) {
    return '0';
  }
  const ds = Dec.digitsToString(x.d);
  const exponent = x.exp + ds.length;
  let sci = exponent > p;
  if (!sci && ds.length - exponent > p && exponent < -2) {
    sci = true;
  }
  if (sci) {
    const mant = ds.length > 1 ? ds.charAt(0) + '.' + ds.substring(1) : ds;
    const eout = exponent - 1;
    const es = String(Math.abs(eout));
    if (es.length > opts.maxExpDigits) {
      return '';
    }
    return (x.neg ? '-' : '') + mant + 'e' + (eout < 0 ? '-' : '+') + es;
  }
  let body: string;
  if (exponent <= 0) {
    body = '0.' + new Array<string>(-exponent).fill('0').join('') + ds;
  } else if (exponent >= ds.length) {
    body = ds + new Array<string>(exponent - ds.length).fill('0').join('');
  } else {
    body = ds.substring(0, exponent) + '.' + ds.substring(exponent);
  }
  let out = (x.neg ? '-' : '') + body;
  if (opts.group) {
    out = groupInteger(out);
  }
  return out;
}
