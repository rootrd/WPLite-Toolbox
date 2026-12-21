/**
 * Calculator engine - reproduces Microsoft Calculator semantics:
 *  - Standard mode: left-to-right immediate execution, 16 significant digits
 *  - Scientific mode: operator precedence, 32 significant digits
 */
import { Dec, decAdd, decSub, decMul, decDiv, decRound, decFormat, FormatOptions, decCompare, decIsInteger, decTrunc, decFloor, decCeil } from './Dec.ts';
import { NumFns } from './Functions.ts';

export class CalcMode {
  static readonly Standard: number = 0;
  static readonly Scientific: number = 1;
}

export class AngleUnit {
  static readonly DEG: number = 0;
  static readonly RAD: number = 1;
  static readonly GRAD: number = 2;
}

export class HistoryItem {
  expression: string;
  result: string;
  value: Dec;
  stamp: number;

  constructor(expression: string, result: string, value: Dec, stamp: number) {
    this.expression = expression;
    this.result = result;
    this.value = value;
    this.stamp = stamp;
  }
}

class ExprToken {
  static readonly Num: number = 0;
  static readonly Op: number = 1;
  static readonly LParen: number = 2;
  static readonly RParen: number = 3;

  kind: number;
  text: string;
  value: Dec;
  op: string;

  constructor(kind: number, text: string, value: Dec, op: string) {
    this.kind = kind;
    this.text = text;
    this.value = value;
    this.op = op;
  }
}

export class CalcError extends Error {
  constructor(message: string) {
    super(message);
  }
}

const OP_ADD = '+';
const OP_SUB = '-';
const OP_MUL = '*';
const OP_DIV = '/';
const OP_POW = '^';
const OP_MOD = 'mod';
const OP_ROOT = 'root';
const OP_LOGB = 'logb';

function opSymbol(op: string): string {
  if (op === OP_ADD) {
    return '+';
  }
  if (op === OP_SUB) {
    return '-';
  }
  if (op === OP_MUL) {
    return 'x';
  }
  if (op === OP_DIV) {
    return '/';
  }
  if (op === OP_POW) {
    return '^';
  }
  return op;
}

function precedenceOf(op: string): number {
  if (op === OP_ADD || op === OP_SUB) {
    return 1;
  }
  if (op === OP_MUL || op === OP_DIV || op === OP_MOD) {
    return 2;
  }
  return 3;
}

export class CalcEngine {
  private mode: number = CalcMode.Standard;
  private angle: number = AngleUnit.DEG;
  private precision: number = 16;
  private group: boolean = true;

  private display: Dec = Dec.zero();
  private inputBuffer: string | null = null;
  private tokens: ExprToken[] = [];
  private pendingOp: string | null = null;
  private accumulator: Dec | null = null;
  private lastOp: string | null = null;
  private lastOperand: Dec | null = null;
  private justEvaluated: boolean = false;
  private errorText: string | null = null;
  private expressionText: string = '';

  private memory: Dec = Dec.zero();
  private memoryList: Dec[] = [];
  private history: HistoryItem[] = [];

  getMode(): number {
    return this.mode;
  }

  getAngle(): number {
    return this.angle;
  }

  setAngle(a: number): void {
    this.angle = a;
  }

  getPrecision(): number {
    return this.precision;
  }

  setGrouping(on: boolean): void {
    this.group = on;
  }

  isGrouping(): boolean {
    return this.group;
  }

  setMode(m: number): void {
    if (m === this.mode) {
      return;
    }
    this.mode = m;
    this.precision = m === CalcMode.Scientific ? 32 : 16;
    this.clearAll();
    this.history = [];
  }

  hasError(): boolean {
    return this.errorText !== null;
  }

  getError(): string | null {
    return this.errorText;
  }

  // ---------- display ----------

  getDisplayText(): string {
    if (this.errorText !== null) {
      return this.errorText;
    }
    if (this.inputBuffer !== null) {
      return this.formatTyped(this.inputBuffer);
    }
    return this.formatValue(this.display);
  }

  getExpressionText(): string {
    if (this.errorText !== null) {
      return this.expressionText;
    }
    if (this.mode === CalcMode.Scientific) {
      return this.renderTokens();
    }
    return this.expressionText;
  }

  private formatValue(v: Dec): string {
    const opts = new FormatOptions();
    opts.group = this.group;
    const s = decFormat(v, this.precision, opts);
    if (s.length === 0) {
      this.errorText = 'Overflow';
      return 'Overflow';
    }
    return s;
  }

  private formatTyped(buf: string): string {
    let neg = false;
    let t = buf;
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
      if (this.group && count % 3 === 0 && i > 0) {
        out = ',' + out;
      }
    }
    return (neg ? '-' : '') + out + fp;
  }

  private currentValue(): Dec {
    if (this.inputBuffer !== null) {
      return Dec.parse(this.inputBuffer);
    }
    return this.display;
  }

  // ---------- numeric input ----------

  private clearError(): void {
    if (this.errorText !== null) {
      this.clearAll();
    }
  }

  inputDigit(d: number): void {
    this.clearError();
    if (this.justEvaluated && this.inputBuffer === null) {
      this.startNewEntry();
    }
    if (this.inputBuffer === null) {
      this.inputBuffer = '';
    }
    const buf = this.inputBuffer;
    const digits = buf.replace('-', '').replace('.', '').length;
    if (digits >= this.precision) {
      return;
    }
    if (buf === '0') {
      this.inputBuffer = String(d);
    } else if (buf === '-0') {
      this.inputBuffer = '-' + String(d);
    } else {
      this.inputBuffer = buf + String(d);
    }
    this.justEvaluated = false;
  }

  inputDot(): void {
    this.clearError();
    if (this.justEvaluated && this.inputBuffer === null) {
      this.startNewEntry();
    }
    if (this.inputBuffer === null) {
      this.inputBuffer = '0.';
    } else if (this.inputBuffer.indexOf('.') < 0) {
      this.inputBuffer = this.inputBuffer + '.';
    }
    this.justEvaluated = false;
  }

  private startNewEntry(): void {
    this.inputBuffer = '';
    this.display = Dec.zero();
    this.expressionText = '';
    if (this.mode === CalcMode.Scientific) {
      this.tokens = [];
    }
  }

  toggleSign(): void {
    this.clearError();
    if (this.inputBuffer !== null) {
      if (this.inputBuffer.startsWith('-')) {
        this.inputBuffer = this.inputBuffer.substring(1);
      } else if (this.inputBuffer.length > 0 && this.inputBuffer !== '0') {
        this.inputBuffer = '-' + this.inputBuffer;
      }
      return;
    }
    this.display = this.display.negate();
  }

  backspace(): void {
    this.clearError();
    if (this.justEvaluated) {
      this.justEvaluated = false;
    }
    if (this.inputBuffer === null) {
      // edit the current value as text
      const s = this.formatValue(this.display).replace(/,/g, '');
      this.inputBuffer = s.replace(/\.0*$/, '');
      if (this.inputBuffer.indexOf('.') < 0 && s.indexOf('.') >= 0) {
        this.inputBuffer = s.replace(/,/g, '');
      }
    }
    let buf = this.inputBuffer;
    buf = buf.substring(0, buf.length - 1);
    if (buf === '' || buf === '-') {
      this.inputBuffer = null;
      this.display = Dec.zero();
      return;
    }
    this.inputBuffer = buf;
  }

  clearAll(): void {
    this.display = Dec.zero();
    this.inputBuffer = null;
    this.tokens = [];
    this.pendingOp = null;
    this.accumulator = null;
    this.lastOp = null;
    this.lastOperand = null;
    this.justEvaluated = false;
    this.errorText = null;
    this.expressionText = '';
  }

  clearEntry(): void {
    this.errorText = null;
    if (this.inputBuffer !== null) {
      this.inputBuffer = null;
      this.display = Dec.zero();
      this.justEvaluated = false;
    } else {
      this.display = Dec.zero();
      this.justEvaluated = false;
    }
  }

  // ---------- operators ----------

  setOperator(op: string): void {
    if (this.errorText !== null) {
      return;
    }
    if (this.mode === CalcMode.Standard) {
      this.operatorStandard(op);
    } else {
      this.operatorScientific(op);
    }
  }

  private operatorStandard(op: string): void {
    const v = this.currentValue();
    this.inputBuffer = null;
    this.justEvaluated = false;
    if (this.pendingOp !== null && this.accumulator !== null) {
      const r = this.apply(this.accumulator, v, this.pendingOp);
      this.accumulator = r;
      this.display = r;
    } else {
      this.accumulator = v;
      this.display = v;
    }
    this.pendingOp = op;
    this.expressionText = this.formatValue(this.accumulator) + ' ' + opSymbol(op);
  }

  private operatorScientific(op: string): void {
    const fresh = this.inputBuffer !== null;
    const v = this.currentValue();
    this.inputBuffer = null;
    this.justEvaluated = false;
    if (!fresh && this.tokens.length > 0) {
      const last = this.tokens[this.tokens.length - 1];
      // replace a dangling operator
      if (last.kind === ExprToken.Op) {
        this.tokens[this.tokens.length - 1] = new ExprToken(ExprToken.Op, opSymbol(op), Dec.zero(), op);
        this.refreshScientificDisplay();
        return;
      }
      // after a closing parenthesis the operand is already in the expression
      if (last.kind === ExprToken.RParen) {
        this.tokens.push(new ExprToken(ExprToken.Op, opSymbol(op), Dec.zero(), op));
        this.refreshScientificDisplay();
        return;
      }
    }
    this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(v), v, ''));
    this.tokens.push(new ExprToken(ExprToken.Op, opSymbol(op), Dec.zero(), op));
    this.refreshScientificDisplay();
  }

  private apply(a: Dec, b: Dec, op: string): Dec {
    const p = this.precision;
    try {
      let r: Dec;
      if (op === OP_ADD) {
        r = decRound(decAdd(a, b, p + 5), p);
      } else if (op === OP_SUB) {
        r = decRound(decSub(a, b, p + 5), p);
      } else if (op === OP_MUL) {
        r = decRound(decMul(a, b), p);
      } else if (op === OP_DIV) {
        if (b.isZero()) {
          throw new CalcError('Cannot divide by zero');
        }
        r = decDiv(a, b, p);
      } else if (op === OP_POW) {
        r = NumFns.pow(a, b, p);
      } else if (op === OP_MOD) {
        if (b.isZero()) {
          throw new CalcError('Cannot divide by zero');
        }
        const q = decTrunc(decDiv(a, b, p + 5));
        r = decRound(decSub(a, decMul(q, b), p + 5), p);
      } else if (op === OP_ROOT) {
        const n = NumFns.toDouble(b);
        if (n === 0) {
          throw new CalcError('Invalid input');
        }
        r = NumFns.root(a, Math.trunc(n), p);
      } else if (op === OP_LOGB) {
        r = NumFns.log(b, a, p);
      } else {
        throw new CalcError('Invalid input');
      }
      this.checkRange(r);
      return r;
    } catch (e) {
      const msg = e instanceof Error ? e.message : 'Invalid input';
      this.fail(msg);
      throw new CalcError(msg);
    }
  }

  private checkRange(v: Dec): void {
    if (v.isZero()) {
      return;
    }
    const exponent = v.exp + v.d.length - 1;
    if (exponent > 9999 || exponent < -9999) {
      throw new CalcError('Overflow');
    }
  }

  private fail(msg: string): void {
    this.errorText = msg === 'Divide by zero' ? 'Cannot divide by zero' : msg;
    this.inputBuffer = null;
    this.justEvaluated = true;
  }

  equals(): void {
    if (this.errorText !== null) {
      return;
    }
    if (this.mode === CalcMode.Standard) {
      this.equalsStandard();
    } else {
      this.equalsScientific();
    }
  }

  private equalsStandard(): void {
    const v = this.currentValue();
    this.inputBuffer = null;
    if (this.pendingOp !== null && this.accumulator !== null) {
      const op = this.pendingOp;
      try {
        const r = this.apply(this.accumulator, v, op);
        const expr = this.expressionText + ' ' + this.formatValue(v) + ' =';
        this.pushHistory(expr, r);
        this.display = r;
        this.lastOp = op;
        this.lastOperand = v;
      } catch (e) {
        return;
      }
      this.pendingOp = null;
      this.accumulator = null;
      this.expressionText = '';
      this.justEvaluated = true;
      return;
    }
    if (this.lastOp !== null && this.lastOperand !== null) {
      try {
        const r = this.apply(v, this.lastOperand, this.lastOp);
        const expr = this.formatValue(v) + ' ' + opSymbol(this.lastOp) + ' ' + this.formatValue(this.lastOperand) + ' =';
        this.pushHistory(expr, r);
        this.display = r;
      } catch (e) {
        return;
      }
      this.justEvaluated = true;
      return;
    }
    this.display = v;
    this.justEvaluated = true;
  }

  private equalsScientific(): void {
    if (this.inputBuffer !== null) {
      const v = Dec.parse(this.inputBuffer);
      this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(v), v, ''));
      this.inputBuffer = null;
    }
    if (this.tokens.length === 0) {
      return;
    }
    if (this.tokens[this.tokens.length - 1].kind === ExprToken.Op) {
      return;
    }
    const expr = this.renderTokens().replace(/ $/, '') + ' =';
    let r: Dec;
    try {
      r = this.evaluate(this.tokens);
    } catch (e) {
      return;
    }
    this.pushHistory(expr, r);
    this.display = r;
    this.tokens = [new ExprToken(ExprToken.Num, this.formatValue(r), r, '')];
    this.inputBuffer = null;
    this.justEvaluated = true;
  }

  percent(): void {
    if (this.errorText !== null) {
      return;
    }
    if (this.mode === CalcMode.Standard) {
      const v = this.currentValue();
      if (this.pendingOp !== null && this.accumulator !== null) {
        const acc = this.accumulator;
        let r: Dec;
        if (this.pendingOp === OP_ADD || this.pendingOp === OP_SUB) {
          r = decRound(decDiv(decMul(acc, v), NumFns.small(100), this.precision + 5), this.precision);
        } else if (this.pendingOp === OP_MUL) {
          r = decRound(decDiv(v, NumFns.small(100), this.precision + 5), this.precision);
        } else {
          r = decRound(decDiv(v, NumFns.small(100), this.precision + 5), this.precision);
          if (r.isZero()) {
            this.fail('Cannot divide by zero');
            return;
          }
        }
        this.inputBuffer = null;
        this.display = r;
        return;
      }
      const half = decRound(decDiv(v, NumFns.small(100), this.precision + 5), this.precision);
      this.display = half;
      this.inputBuffer = null;
      return;
    }
    // scientific: current operand behaves the same relative to the preceding operator
    const v = this.currentValue();
    let base = this.tokens.length > 0 ? this.tokens[this.tokens.length - 1] : null;
    let pct = decDiv(v, NumFns.small(100), this.precision);
    const lastOp = this.lastBinaryOp();
    if (lastOp === OP_ADD || lastOp === OP_SUB) {
      const left = this.evaluatePartial();
      pct = decDiv(decMul(left, v), NumFns.small(100), this.precision);
    }
    this.inputBuffer = null;
    this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(pct), pct, ''));
    this.refreshScientificDisplay();
  }

  private lastBinaryOp(): string | null {
    for (let i = this.tokens.length - 1; i >= 0; i--) {
      if (this.tokens[i].kind === ExprToken.Op) {
        return this.tokens[i].op;
      }
    }
    return null;
  }

  // ---------- unary functions ----------

  unary(name: string): void {
    if (this.errorText !== null) {
      return;
    }
    const v = this.currentValue();
    let r: Dec;
    try {
      r = this.applyUnary(name, v);
    } catch (e) {
      return;
    }
    this.inputBuffer = null;
    this.display = r;
    if (this.mode === CalcMode.Scientific) {
      if (this.tokens.length > 0) {
        const last = this.tokens[this.tokens.length - 1];
        if (last.kind === ExprToken.Num) {
          this.tokens[this.tokens.length - 1] = new ExprToken(ExprToken.Num, this.functionText(name, v), r, '');
          this.refreshScientificDisplay();
          return;
        }
      }
      this.tokens.push(new ExprToken(ExprToken.Num, this.functionText(name, v), r, ''));
      this.refreshScientificDisplay();
      return;
    }
    this.pushHistory(this.functionText(name, v) + ' =', r);
    this.expressionText = this.functionText(name, v) + ' =';
    this.justEvaluated = true;
  }

  private functionText(name: string, v: Dec): string {
    const s = this.formatValue(v);
    if (name === 'sqr') {
      return 'sqr(' + s + ')';
    }
    if (name === 'cube') {
      return 'cube(' + s + ')';
    }
    if (name === 'sqrt') {
      return '\u221A(' + s + ')';
    }
    if (name === 'cbrt') {
      return '\u221B(' + s + ')';
    }
    if (name === 'inv') {
      return '1/(' + s + ')';
    }
    if (name === 'fact') {
      return 'fact(' + s + ')';
    }
    return name + '(' + s + ')';
  }

  private applyUnary(name: string, v: Dec): Dec {
    const p = this.precision;
    try {
      let r: Dec;
      if (name === 'sqr') {
        r = decRound(decMul(v, v), p);
      } else if (name === 'cube') {
        r = decRound(decMul(decMul(v, v), v), p);
      } else if (name === 'inv') {
        if (v.isZero()) {
          throw new CalcError('Cannot divide by zero');
        }
        r = decDiv(Dec.one(), v, p);
      } else if (name === 'sqrt') {
        r = NumFns.sqrt(v, p);
      } else if (name === 'cbrt') {
        r = NumFns.root(v, 3, p);
      } else if (name === 'pow10') {
        r = NumFns.pow(NumFns.small(10), v, p);
      } else if (name === 'exp') {
        r = NumFns.exp(v, p);
      } else if (name === 'ln') {
        r = NumFns.ln(v, p);
      } else if (name === 'log') {
        r = NumFns.log10(v, p);
      } else if (name === 'sin') {
        const wp = p + 10;
        r = decRound(NumFns.sin(this.toRadiansP(v, wp), wp), p);
      } else if (name === 'cos') {
        const wp = p + 10;
        r = decRound(NumFns.cos(this.toRadiansP(v, wp), wp), p);
      } else if (name === 'tan') {
        const wp = p + 10;
        r = decRound(NumFns.tan(this.toRadiansP(v, wp), wp), p);
      } else if (name === 'asin') {
        const wp = p + 10;
        r = decRound(this.fromRadiansP(NumFns.asin(v, wp), wp), p);
      } else if (name === 'acos') {
        const wp = p + 10;
        r = decRound(this.fromRadiansP(NumFns.acos(v, wp), wp), p);
      } else if (name === 'atan') {
        const wp = p + 10;
        r = decRound(this.fromRadiansP(NumFns.atan(v, wp), wp), p);
      } else if (name === 'sinh') {
        r = NumFns.sinh(v, p);
      } else if (name === 'cosh') {
        r = NumFns.cosh(v, p);
      } else if (name === 'tanh') {
        r = NumFns.tanh(v, p);
      } else if (name === 'asinh') {
        r = NumFns.asinh(v, p);
      } else if (name === 'acosh') {
        r = NumFns.acosh(v, p);
      } else if (name === 'atanh') {
        r = NumFns.atanh(v, p);
      } else if (name === 'fact') {
        r = NumFns.factorial(v, p);
      } else if (name === 'abs') {
        r = v.abs();
      } else if (name === 'floor') {
        r = decFloor(v);
      } else if (name === 'ceil') {
        r = decCeil(v);
      } else if (name === 'dms') {
        r = this.toDms(v);
      } else if (name === 'degrees') {
        r = decRound(this.fromRadiansP(v, p + 10), p);
      } else if (name === 'radians') {
        r = decRound(this.toRadiansP(v, p + 10), p);
      } else if (name === 'pi') {
        r = NumFns.pi(p);
      } else if (name === 'e') {
        r = NumFns.e(p);
      } else {
        throw new CalcError('Invalid input');
      }
      this.checkRange(r);
      return r;
    } catch (e) {
      const msg = e instanceof Error ? e.message : 'Invalid input';
      this.fail(msg);
      throw new CalcError(msg);
    }
  }

  private toRadiansP(v: Dec, p: number): Dec {
    if (this.angle === AngleUnit.DEG) {
      return NumFns.div(NumFns.mul(v, NumFns.pi(p), p), NumFns.small(180), p);
    }
    if (this.angle === AngleUnit.GRAD) {
      return NumFns.div(NumFns.mul(v, NumFns.pi(p), p), NumFns.small(200), p);
    }
    return v;
  }

  private fromRadiansP(v: Dec, p: number): Dec {
    if (this.angle === AngleUnit.DEG) {
      return NumFns.div(NumFns.mul(v, NumFns.small(180), p), NumFns.pi(p), p);
    }
    if (this.angle === AngleUnit.GRAD) {
      return NumFns.div(NumFns.mul(v, NumFns.small(200), p), NumFns.pi(p), p);
    }
    return v;
  }

  private toDms(v: Dec): Dec {
    const p = this.precision;
    const neg = v.isNeg();
    const a = v.abs();
    const deg = decTrunc(a);
    const rem = decSub(a, deg, p + 5);
    const minutesTotal = decMul(rem, NumFns.small(60));
    const min = decTrunc(minutesTotal);
    const sec = decMul(decSub(minutesTotal, min, p + 5), NumFns.small(60));
    const secRounded = decRound(sec, p - 4 > 4 ? p - 4 : 4);
    const mm = decRound(min, p);
    const dd = decRound(deg, p);
    const out = decAdd(decAdd(dd, decDiv(mm, NumFns.small(100), p + 3), p + 3),
      decDiv(secRounded, NumFns.small(10000), p + 3), p + 3);
    const r = decRound(out, p);
    return neg ? r.negate() : r;
  }

  // ---------- scientific expression ----------

  private renderTokens(): string {
    let s = '';
    for (let i = 0; i < this.tokens.length; i++) {
      const t = this.tokens[i];
      if (t.kind === ExprToken.Op) {
        s += ' ' + t.text + ' ';
      } else if (t.kind === ExprToken.LParen) {
        s += '(';
      } else if (t.kind === ExprToken.RParen) {
        s += ')';
      } else {
        s += t.text;
      }
    }
    return s;
  }

  private refreshScientificDisplay(): void {
    this.tokens = this.tokens;
    const v = this.evaluatePartial();
    this.display = v;
  }

  /** value of the expression without a trailing (dangling) operator */
  private evaluatePartial(): Dec {
    const toks = this.tokens.slice();
    while (toks.length > 0 && (toks[toks.length - 1].kind === ExprToken.Op || toks[toks.length - 1].kind === ExprToken.LParen)) {
      toks.pop();
    }
    if (toks.length === 0) {
      return this.display;
    }
    try {
      return this.evaluate(toks);
    } catch (e) {
      return this.display;
    }
  }

  private evaluate(toks: ExprToken[]): Dec {
    let pos = 0;
    const self = this;
    const parsePrimary = (): Dec => {
      if (pos >= toks.length) {
        throw new CalcError('Invalid input');
      }
      const t = toks[pos];
      if (t.kind === ExprToken.Op && t.op === OP_SUB) {
        pos++;
        return parsePrimary().negate();
      }
      if (t.kind === ExprToken.Op && t.op === OP_ADD) {
        pos++;
        return parsePrimary();
      }
      if (t.kind === ExprToken.LParen) {
        pos++;
        const v = parseExpr(0);
        if (pos < toks.length && toks[pos].kind === ExprToken.RParen) {
          pos++;
        }
        return v;
      }
      if (t.kind === ExprToken.Num) {
        pos++;
        return t.value;
      }
      throw new CalcError('Invalid input');
    };
    const parseExpr = (minPrec: number): Dec => {
      let left = parsePrimary();
      while (pos < toks.length) {
        const t = toks[pos];
        if (t.kind !== ExprToken.Op) {
          break;
        }
        const prec = precedenceOf(t.op);
        if (prec < minPrec) {
          break;
        }
        pos++;
        const rightAssoc = t.op === OP_POW;
        const right = parseExpr(rightAssoc ? prec : prec + 1);
        left = self.apply(left, right, t.op);
        if (self.errorText !== null) {
          throw new CalcError(self.errorText);
        }
      }
      return left;
    };
    const result = parseExpr(0);
    if (pos < toks.length) {
      throw new CalcError('Invalid input');
    }
    return result;
  }

  // ---------- memory ----------

  memoryStore(): void {
    const v = this.currentValue();
    this.inputBuffer = null;
    this.display = v;
    this.memory = v;
    this.addToMemoryList(v);
  }

  memoryRecall(): void {
    this.errorText = null;
    this.inputBuffer = null;
    this.display = this.memory;
    this.justEvaluated = true;
    if (this.mode === CalcMode.Scientific) {
      this.tokens = [new ExprToken(ExprToken.Num, this.formatValue(this.memory), this.memory, '')];
    }
  }

  memoryClear(): void {
    this.memory = Dec.zero();
    this.memoryList = [];
  }

  memoryAdd(): void {
    const v = this.currentValue();
    this.inputBuffer = null;
    try {
      this.memory = decRound(decAdd(this.memory, v, this.precision + 5), this.precision);
    } catch (e) {
      return;
    }
    this.addToMemoryList(v);
  }

  memorySub(): void {
    const v = this.currentValue();
    this.inputBuffer = null;
    try {
      this.memory = decRound(decSub(this.memory, v, this.precision + 5), this.precision);
    } catch (e) {
      return;
    }
    this.addToMemoryList(v.negate());
  }

  private addToMemoryList(v: Dec): void {
    this.memoryList.push(v);
    if (this.memoryList.length > 20) {
      this.memoryList.shift();
    }
  }

  getMemoryValue(): Dec {
    return this.memory;
  }

  getMemoryList(): Dec[] {
    return this.memoryList;
  }

  getMemoryText(): string {
    return this.formatValue(this.memory);
  }

  clearMemoryList(): void {
    this.memoryList = [];
    this.memory = Dec.zero();
  }

  // ---------- history ----------

  private pushHistory(expr: string, value: Dec): void {
    if (expr.length === 0) {
      return;
    }
    const item = new HistoryItem(expr, this.formatValue(value), value, Date.now());
    this.history.unshift(item);
    if (this.history.length > 50) {
      this.history.pop();
    }
  }

  getHistory(): HistoryItem[] {
    return this.history;
  }

  clearHistory(): void {
    this.history = [];
  }

  /** reuse a history entry as the current value */
  useHistoryValue(v: Dec): void {
    this.errorText = null;
    this.inputBuffer = null;
    this.display = v;
    this.justEvaluated = true;
    if (this.mode === CalcMode.Scientific) {
      this.tokens = [new ExprToken(ExprToken.Num, this.formatValue(v), v, '')];
    }
  }

  // ---------- constants / insertions ----------

  insertConstant(name: string): void {
    this.errorText = null;
    const p = this.precision;
    const v = name === 'pi' ? NumFns.pi(p) : NumFns.e(p);
    this.inputBuffer = null;
    this.display = v;
    if (this.mode === CalcMode.Scientific) {
      this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(v), v, ''));
      this.refreshScientificDisplay();
    }
    this.justEvaluated = true;
  }

  openParen(): void {
    if (this.mode !== CalcMode.Scientific) {
      return;
    }
    this.clearError();
    if (this.inputBuffer !== null) {
      const v = Dec.parse(this.inputBuffer);
      this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(v), v, ''));
      this.inputBuffer = null;
    }
    this.tokens.push(new ExprToken(ExprToken.LParen, '(', Dec.zero(), ''));
    this.justEvaluated = false;
    this.refreshScientificDisplay();
  }

  closeParen(): void {
    if (this.mode !== CalcMode.Scientific) {
      return;
    }
    this.clearError();
    if (this.inputBuffer !== null) {
      const v = Dec.parse(this.inputBuffer);
      this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(v), v, ''));
      this.inputBuffer = null;
    }
    if (this.tokens.length === 0) {
      return;
    }
    this.tokens.push(new ExprToken(ExprToken.RParen, ')', Dec.zero(), ''));
    this.justEvaluated = false;
    this.refreshScientificDisplay();
  }

  random(): void {
    this.errorText = null;
    const v = Dec.fromNumber(Math.random());
    const p = this.precision;
    const r = decRound(v, 8);
    this.inputBuffer = null;
    this.display = r;
    if (this.mode === CalcMode.Scientific) {
      this.tokens.push(new ExprToken(ExprToken.Num, this.formatValue(r), r, ''));
      this.refreshScientificDisplay();
    }
    this.justEvaluated = true;
  }

  /** set the current entry from an external value (e.g. paste) */
  setValue(v: Dec): void {
    this.errorText = null;
    this.inputBuffer = null;
    this.display = decRound(v, this.precision);
    this.justEvaluated = true;
  }
}

