/**
 * 64 位无符号整数（拆成 4 个 16 位肢体，纯 number 运算，不依赖 bigint）。
 * 用途：程序员模式的定长整数运算。
 */
export class U64 {
  hi: number = 0; // 高 32 位（无符号）
  lo: number = 0; // 低 32 位（无符号）

  constructor(hi: number, lo: number) {
    this.hi = hi >>> 0;
    this.lo = lo >>> 0;
  }

  static zero(): U64 {
    return new U64(0, 0);
  }

  static fromNumber(n: number): U64 {
    const v: number = Math.trunc(n);
    return new U64(Math.floor(v / 4294967296), v % 4294967296);
  }

  static fromLo(lo: number): U64 {
    return new U64(0, lo);
  }

  clone(): U64 {
    return new U64(this.hi, this.lo);
  }

  private limbs(): number[] {
    return [this.lo & 0xFFFF, (this.lo >>> 16) & 0xFFFF, this.hi & 0xFFFF, (this.hi >>> 16) & 0xFFFF];
  }

  private static fromLimbs(l: number[]): U64 {
    const lo: number = ((l[1] & 0xFFFF) * 65536 + (l[0] & 0xFFFF)) >>> 0;
    const hi: number = ((l[3] & 0xFFFF) * 65536 + (l[2] & 0xFFFF)) >>> 0;
    return new U64(hi, lo);
  }

  isZero(): boolean {
    return this.hi === 0 && this.lo === 0;
  }

  isOne(): boolean {
    return this.hi === 0 && this.lo === 1;
  }

  cmp(o: U64): number {
    if (this.hi !== o.hi) {
      return this.hi < o.hi ? -1 : 1;
    }
    if (this.lo !== o.lo) {
      return this.lo < o.lo ? -1 : 1;
    }
    return 0;
  }

  eq(o: U64): boolean {
    return this.hi === o.hi && this.lo === o.lo;
  }

  add(o: U64): U64 {
    const a: number[] = this.limbs();
    const b: number[] = o.limbs();
    const r: number[] = [0, 0, 0, 0];
    let carry: number = 0;
    for (let i = 0; i < 4; i++) {
      const s: number = a[i] + b[i] + carry;
      r[i] = s & 0xFFFF;
      carry = s >>> 16;
    }
    return U64.fromLimbs(r);
  }

  sub(o: U64): U64 {
    const a: number[] = this.limbs();
    const b: number[] = o.limbs();
    const r: number[] = [0, 0, 0, 0];
    let borrow: number = 0;
    for (let i = 0; i < 4; i++) {
      let s: number = a[i] - b[i] - borrow;
      if (s < 0) {
        s += 65536;
        borrow = 1;
      } else {
        borrow = 0;
      }
      r[i] = s;
    }
    return U64.fromLimbs(r);
  }

  mul(o: U64): U64 {
    const a: number[] = this.limbs();
    const b: number[] = o.limbs();
    const acc: number[] = [0, 0, 0, 0, 0, 0, 0, 0];
    for (let i = 0; i < 4; i++) {
      let carry: number = 0;
      for (let j = 0; j < 4; j++) {
        const k: number = i + j;
        if (k > 7) {
          break;
        }
        const cur: number = acc[k] + a[i] * b[j] + carry;
        acc[k] = cur & 0xFFFF;
        carry = Math.floor(cur / 65536);
      }
      let k2: number = i + 4;
      while (carry > 0 && k2 < 8) {
        const cur2: number = acc[k2] + carry;
        acc[k2] = cur2 & 0xFFFF;
        carry = Math.floor(cur2 / 65536);
        k2++;
      }
    }
    return U64.fromLimbs([acc[0], acc[1], acc[2], acc[3]]);
  }

  /** 乘以 16 位小整数并加上 16 位小整数，返回是否溢出 64 位 */
  mulAddSmall(m: number, a: number): boolean {
    const lm: number[] = this.limbs();
    let carry: number = a;
    const r: number[] = [0, 0, 0, 0];
    for (let i = 0; i < 4; i++) {
      const cur: number = lm[i] * m + carry;
      r[i] = cur & 0xFFFF;
      carry = Math.floor(cur / 65536);
    }
    this.hi = U64.fromLimbs(r).hi;
    this.lo = U64.fromLimbs(r).lo;
    return carry > 0;
  }

  /** 除以小整数（< 65536），返回余数 */
  divModSmall(d: number): number {
    const l: number[] = this.limbs();
    const r: number[] = [0, 0, 0, 0];
    let rem: number = 0;
    for (let i = 3; i >= 0; i--) {
      const cur: number = rem * 65536 + l[i];
      r[i] = Math.floor(cur / d);
      rem = cur % d;
    }
    const q: U64 = U64.fromLimbs(r);
    this.hi = q.hi;
    this.lo = q.lo;
    return rem;
  }

  divmod(o: U64): U64[] {
    if (o.isZero()) {
      return [U64.zero(), U64.zero()];
    }
    const quotient: U64 = U64.zero();
    let rem: U64 = U64.zero();
    for (let i = 63; i >= 0; i--) {
      rem = rem.shl(1);
      if (this.bit(i)) {
        rem = rem.or(U64.fromLo(1));
      }
      if (rem.cmp(o) >= 0) {
        rem = rem.sub(o);
        quotient.setBit(i);
      }
    }
    return [quotient, rem];
  }

  and(o: U64): U64 {
    return new U64(this.hi & o.hi, this.lo & o.lo);
  }

  or(o: U64): U64 {
    return new U64(this.hi | o.hi, this.lo | o.lo);
  }

  xor(o: U64): U64 {
    return new U64(this.hi ^ o.hi, this.lo ^ o.lo);
  }

  not(): U64 {
    return new U64(~this.hi, ~this.lo);
  }

  neg(): U64 {
    return this.not().add(U64.fromLo(1));
  }

  shl(n: number): U64 {
    const s: number = n & 63;
    if (s === 0) {
      return this.clone();
    }
    if (s >= 32) {
      return new U64((this.lo << (s - 32)) >>> 0, 0);
    }
    const hi: number = ((this.hi << s) | (this.lo >>> (32 - s))) >>> 0;
    const lo: number = (this.lo << s) >>> 0;
    return new U64(hi, lo);
  }

  shr(n: number): U64 {
    const s: number = n & 63;
    if (s === 0) {
      return this.clone();
    }
    if (s >= 32) {
      return new U64(0, this.hi >>> (s - 32));
    }
    const lo: number = ((this.lo >>> s) | (this.hi << (32 - s))) >>> 0;
    const hi: number = this.hi >>> s;
    return new U64(hi, lo);
  }

  bit(i: number): boolean {
    if (i < 32) {
      return ((this.lo >>> i) & 1) === 1;
    }
    return ((this.hi >>> (i - 32)) & 1) === 1;
  }

  setBit(i: number): void {
    if (i < 32) {
      this.lo = (this.lo | (1 << i)) >>> 0;
    } else {
      this.hi = (this.hi | (1 << (i - 32))) >>> 0;
    }
  }

  clearBit(i: number): void {
    if (i < 32) {
      this.lo = (this.lo & ~(1 << i)) >>> 0;
    } else {
      this.hi = (this.hi & ~(1 << (i - 32))) >>> 0;
    }
  }

  toggleBit(i: number): void {
    if (this.bit(i)) {
      this.clearBit(i);
    } else {
      this.setBit(i);
    }
  }

  /** 只保留低 bits 位（bits: 8/16/32/64） */
  mask(bits: number): U64 {
    if (bits >= 64) {
      return this.clone();
    }
    if (bits <= 0) {
      return U64.zero();
    }
    if (bits < 32) {
      const m: number = (1 << bits) - 1;
      return new U64(0, this.lo & m);
    }
    if (bits === 32) {
      return new U64(0, this.lo);
    }
    const lowBits: number = bits - 32;
    const hiMask: number = (1 << lowBits) - 1;
    return new U64(this.hi & hiMask, this.lo);
  }

  toDecimalString(): string {
    if (this.isZero()) {
      return '0';
    }
    const t: U64 = this.clone();
    let out: string = '';
    while (!t.isZero()) {
      const d: number = t.divModSmall(10);
      out = String.fromCharCode(48 + d) + out;
    }
    return out;
  }

  static fromDecimalString(s: string): U64 {
    const v: U64 = U64.zero();
    for (let i = 0; i < s.length; i++) {
      const c: number = s.charCodeAt(i) - 48;
      if (c < 0 || c > 9) {
        continue;
      }
      v.mulAddSmall(10, c);
    }
    return v;
  }

  toBaseString(base: number): string {
    if (this.isZero()) {
      return '0';
    }
    const t: U64 = this.clone();
    let out: string = '';
    while (!t.isZero()) {
      const d: number = t.divModSmall(base);
      out = U64.digitChar(d) + out;
    }
    return out;
  }

  static digitChar(d: number): string {
    if (d < 10) {
      return String.fromCharCode(48 + d);
    }
    return String.fromCharCode(65 + d - 10);
  }

  static digitValue(ch: string): number {
    const c: number = ch.toUpperCase().charCodeAt(0);
    if (c >= 48 && c <= 57) {
      return c - 48;
    }
    if (c >= 65 && c <= 70) {
      return c - 55;
    }
    return -1;
  }

  /** 符号位是否置位（按 bits 字长解释） */
  isNegative(bits: number): boolean {
    return this.bit(bits - 1);
  }

  /** 按字长解释为有符号十进制字符串 */
  toSignedDecimalString(bits: number): string {
    const m: U64 = this.mask(bits);
    if (!m.isNegative(bits)) {
      return m.toDecimalString();
    }
    const abs: U64 = U64.zero().sub(m).mask(bits);
    return '-' + abs.toDecimalString();
  }
}

const BASE_DEC: number = 10;
const BASE_HEX: number = 16;
const BASE_OCT: number = 8;
const BASE_BIN: number = 2;

const WORD_QWORD: number = 64;
const WORD_DWORD: number = 32;
const WORD_WORD: number = 16;
const WORD_BYTE: number = 8;

/** 程序员模式引擎：定长整数、多进制、位运算、位移 */
export class ProgrammerEngine {
  private wordBits: number = WORD_DWORD;
  private base: number = BASE_DEC;
  private current: U64 = U64.zero();
  private pending: string = '';
  private pendingValue: U64 = U64.zero();
  private repeatOp: string = '';
  private repeatValue: U64 = U64.zero();
  private entryDigits: string = '';
  private entryActive: boolean = false;
  private error: boolean = false;
  private lastDisplay: string = '0';

  getWordBits(): number {
    return this.wordBits;
  }

  setWordBits(bits: number): void {
    this.wordBits = bits;
    this.current = this.current.mask(bits);
    this.pendingValue = this.pendingValue.mask(bits);
    this.entryActive = false;
    this.entryDigits = '';
    this.error = false;
    this.lastDisplay = this.display();
  }

  getBase(): number {
    return this.base;
  }

  setBase(base: number): void {
    this.base = base;
    this.entryActive = false;
    this.entryDigits = '';
    this.lastDisplay = this.display();
  }

  baseLabel(): string {
    if (this.base === BASE_HEX) {
      return 'HEX';
    }
    if (this.base === BASE_OCT) {
      return 'OCT';
    }
    if (this.base === BASE_BIN) {
      return 'BIN';
    }
    return 'DEC';
  }

  wordLabel(): string {
    if (this.wordBits === WORD_DWORD) {
      return 'DWORD';
    }
    if (this.wordBits === WORD_WORD) {
      return 'WORD';
    }
    if (this.wordBits === WORD_BYTE) {
      return 'BYTE';
    }
    return 'QWORD';
  }

  hasError(): boolean {
    return this.error;
  }

  /** 当前值以指定进制展示（带分组） */
  formatIn(base: number, grouping: boolean): string {
    const m: U64 = this.current.mask(this.wordBits);
    let raw: string = '';
    if (base === BASE_DEC) {
      raw = m.toSignedDecimalString(this.wordBits);
    } else {
      raw = m.toBaseString(base);
    }
    if (!grouping) {
      return raw;
    }
    let neg: boolean = false;
    if (raw.length > 0 && raw.charAt(0) === '-') {
      neg = true;
      raw = raw.substring(1);
    }
    let group: number = 3;
    let sep: string = ',';
    if (base === BASE_HEX || base === BASE_BIN) {
      group = 4;
      sep = ' ';
    } else if (base === BASE_OCT) {
      group = 3;
      sep = ' ';
    }
    if (base === BASE_DEC) {
      sep = ',';
      group = 3;
    }
    let out: string = '';
    let count: number = 0;
    for (let i = raw.length - 1; i >= 0; i--) {
      if (count > 0 && count % group === 0) {
        out = sep + out;
      }
      out = raw.charAt(i) + out;
      count++;
    }
    return (neg ? '-' : '') + out;
  }

  display(): string {
    if (this.error) {
      return '溢出';
    }
    return this.formatIn(this.base, true);
  }

  /** 输入一位数字（按当前进制） */
  inputDigit(d: number): void {
    if (this.error) {
      this.error = false;
      this.current = U64.zero();
      this.entryDigits = '';
      this.entryActive = false;
    }
    if (d < 0 || d >= this.base) {
      return;
    }
    if (!this.entryActive) {
      this.entryActive = true;
      this.entryDigits = '';
      this.current = U64.zero();
    }
    if (this.entryDigits === '0') {
      this.entryDigits = '';
    }
    if (this.entryDigits.length >= 64) {
      return;
    }
    this.entryDigits = this.entryDigits + U64.digitChar(d);
    this.current = U64.fromDecimalString('0');
    for (let i = 0; i < this.entryDigits.length; i++) {
      this.current.mulAddSmall(this.base, U64.digitValue(this.entryDigits.charAt(i)));
    }
    this.current = this.current.mask(this.wordBits);
    this.lastDisplay = this.display();
  }

  backspace(): void {
    if (this.error) {
      this.clearAll();
      return;
    }
    if (!this.entryActive) {
      return;
    }
    if (this.entryDigits.length <= 1) {
      this.entryDigits = '0';
      this.current = U64.zero();
      this.entryActive = false;
    } else {
      this.entryDigits = this.entryDigits.substring(0, this.entryDigits.length - 1);
      this.current = U64.zero();
      for (let i = 0; i < this.entryDigits.length; i++) {
        this.current.mulAddSmall(this.base, U64.digitValue(this.entryDigits.charAt(i)));
      }
      this.current = this.current.mask(this.wordBits);
    }
    this.lastDisplay = this.display();
  }

  clearAll(): void {
    this.current = U64.zero();
    this.pending = '';
    this.pendingValue = U64.zero();
    this.repeatOp = '';
    this.repeatValue = U64.zero();
    this.entryDigits = '';
    this.entryActive = false;
    this.error = false;
    this.lastDisplay = '0';
  }

  clearEntry(): void {
    this.current = U64.zero();
    this.entryDigits = '';
    this.entryActive = false;
    this.error = false;
    this.lastDisplay = this.display();
  }

  negate(): void {
    if (this.error) {
      return;
    }
    this.current = this.current.neg().mask(this.wordBits);
    this.entryActive = false;
    this.entryDigits = '';
    this.lastDisplay = this.display();
  }

  bitNot(): void {
    if (this.error) {
      return;
    }
    this.current = this.current.not().mask(this.wordBits);
    this.entryActive = false;
    this.entryDigits = '';
    this.lastDisplay = this.display();
  }

  toggleBit(index: number): void {
    if (this.error) {
      return;
    }
    if (index < 0 || index >= this.wordBits) {
      return;
    }
    if (this.entryActive) {
      this.entryActive = false;
      this.entryDigits = '';
    }
    this.current.toggleBit(index);
    this.current = this.current.mask(this.wordBits);
    this.lastDisplay = this.display();
  }

  private applyOp(a: U64, op: string, b: U64): U64 {
    let r: U64 = U64.zero();
    if (op === '+') {
      r = a.add(b);
    } else if (op === '-') {
      r = a.sub(b);
    } else if (op === '*') {
      r = a.mul(b);
    } else if (op === '/') {
      if (b.isZero()) {
        this.error = true;
        return U64.zero();
      }
      r = a.divmod(b)[0];
    } else if (op === 'mod') {
      if (b.isZero()) {
        this.error = true;
        return U64.zero();
      }
      r = a.divmod(b)[1];
    } else if (op === 'and') {
      r = a.and(b);
    } else if (op === 'or') {
      r = a.or(b);
    } else if (op === 'xor') {
      r = a.xor(b);
    } else if (op === 'nand') {
      r = a.and(b).not();
    } else if (op === 'nor') {
      r = a.or(b).not();
    } else if (op === 'lsh') {
      r = a.shl(ProgrammerEngine.shiftCount(b));
    } else if (op === 'rsh') {
      r = a.shr(ProgrammerEngine.shiftCount(b));
    }
    return r.mask(this.wordBits);
  }

  private static shiftCount(b: U64): number {
    if (b.hi !== 0) {
      return 63;
    }
    return b.lo & 63;
  }

  setOperator(op: string): void {
    if (this.error) {
      this.clearAll();
    }
    if (this.pending.length > 0) {
      const r: U64 = this.applyOp(this.pendingValue, this.pending, this.current);
      this.current = r;
      if (this.error) {
        this.pending = '';
        return;
      }
    }
    this.pendingValue = this.current;
    this.pending = op;
    this.entryActive = false;
    this.entryDigits = '';
    this.repeatOp = '';
    this.lastDisplay = this.display();
  }

  equals(): void {
    if (this.error) {
      return;
    }
    let op: string = this.pending;
    let left: U64 = this.pendingValue;
    let right: U64 = this.current;
    if (op.length === 0) {
      if (this.repeatOp.length === 0) {
        return;
      }
      op = this.repeatOp;
      left = this.current;
      right = this.repeatValue;
    } else {
      this.repeatOp = op;
      this.repeatValue = right;
    }
    const r: U64 = this.applyOp(left, op, right);
    this.current = r;
    this.pending = '';
    this.entryActive = false;
    this.entryDigits = '';
    this.lastDisplay = this.display();
  }

  opSymbol(op: string): string {
    if (op === '*') {
      return '×';
    }
    if (op === '/') {
      return '÷';
    }
    if (op === '-') {
      return '−';
    }
    if (op === 'and') {
      return 'AND';
    }
    if (op === 'or') {
      return 'OR';
    }
    if (op === 'xor') {
      return 'XOR';
    }
    if (op === 'nand') {
      return 'NAND';
    }
    if (op === 'nor') {
      return 'NOR';
    }
    if (op === 'lsh') {
      return 'Lsh';
    }
    if (op === 'rsh') {
      return 'Rsh';
    }
    return op;
  }

  /** 显示在表达式行的内容：左边操作数 + 运算符 */
  getPendingText(): string {
    if (this.error) {
      return '';
    }
    if (this.pending.length === 0) {
      return '';
    }
    return this.pendingValue.mask(this.wordBits).toBaseString(this.base) + ' ' + this.opSymbol(this.pending);
  }

  getValue(): U64 {
    return this.current.clone();
  }

  setValue(v: U64): void {
    this.current = v.mask(this.wordBits);
    this.entryActive = false;
    this.entryDigits = '';
    this.error = false;
    this.lastDisplay = this.display();
  }

  /** 从另一个进制的字符串载入（不校验合法性时返回 false） */
  setValueFromBase(text: string, base: number): boolean {
    let t: string = text.trim();
    let neg: boolean = false;
    if (t.length > 0 && t.charAt(0) === '-') {
      neg = true;
      t = t.substring(1);
    }
    if (t.length === 0) {
      return false;
    }
    const v: U64 = U64.zero();
    for (let i = 0; i < t.length; i++) {
      const d: number = U64.digitValue(t.charAt(i));
      if (d < 0 || d >= base) {
        return false;
      }
      v.mulAddSmall(base, d);
    }
    this.current = (neg ? v.neg() : v).mask(this.wordBits);
    this.entryActive = false;
    this.entryDigits = '';
    this.error = false;
    this.lastDisplay = this.display();
    return true;
  }

  /** 按当前字长返回位数组，索引 0 为最低位 */
  bits(): number[] {
    const out: number[] = [];
    const m: U64 = this.current.mask(this.wordBits);
    for (let i = 0; i < this.wordBits; i++) {
      out.push(m.bit(i) ? 1 : 0);
    }
    return out;
  }

  allBasesText(): string[] {
    return [
      this.formatIn(BASE_HEX, true) + '  HEX',
      this.formatIn(BASE_DEC, true) + '  DEC',
      this.formatIn(BASE_OCT, true) + '  OCT',
      this.formatIn(BASE_BIN, true) + '  BIN'
    ];
  }
}

export { BASE_BIN, BASE_DEC, BASE_HEX, BASE_OCT, WORD_BYTE, WORD_DWORD, WORD_QWORD, WORD_WORD };
