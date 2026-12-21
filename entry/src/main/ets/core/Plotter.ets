/**
 * Plotter.ets - 绘图模式的表达式引擎（纯计算模块，不依赖 UI / 系统库）。
 *
 * 导出的 API:
 *   export class CompiledExpression {
 *     ok: boolean;              // 编译是否成功
 *     error: string;            // 失败时的中文错误信息；成功时为空串
 *     eval(x: number): number;  // 求值；编译失败或定义域外返回 NaN
 *   }
 *   export function compileExpression(src: string): CompiledExpression;
 *   export function autoRange(samples: number[]): number[];
 *
 * 支持的语法:
 *   数字     123 / 1.5 / .5 / 1e3
 *   变量     x（大小写不敏感）
 *   常量     pi / π / e / tau
 *   运算符   + - * / ^(右结合) %(取模 = a - b*Math.floor(a/b)) 一元正负号
 *   括号     嵌套括号
 *   隐式乘法 2x、2(x+1)、(x+1)(x-1)、3sin(x)、x(x+1)、2π
 *   函数     sin cos tan asin acos atan sinh cosh tanh asinh acosh atanh
 *            ln log(以 10 为底) log2 sqrt cbrt abs exp floor ceil round sign
 *
 * 端到端错误处理：任何词法/语法错误都会让 ok=false，error 为中文说明，
 * 此时 eval(x) 恒为 NaN。
 */

/** 词法单元类型 */
class TokenKind {
  static readonly Num: number = 0;
  static readonly Id: number = 1;
  static readonly Op: number = 2;
  static readonly LParen: number = 3;
  static readonly RParen: number = 4;
  static readonly End: number = 5;
}

/** 一个词法单元 */
class Token {
  kind: number;
  text: string;
  num: number;

  constructor(kind: number, text: string, num: number) {
    this.kind = kind;
    this.text = text;
    this.num = num;
  }
}

/** 词法分析结果 */
class LexResult {
  tokens: Token[];
  error: string;

  constructor(tokens: Token[], error: string) {
    this.tokens = tokens;
    this.error = error;
  }
}

function isDigit(c: string): boolean {
  return c >= '0' && c <= '9';
}

function isAlpha(c: string): boolean {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
}

function isSpace(c: string): boolean {
  return c === ' ' || c === '\t' || c === '\n' || c === '\r';
}

/** 不用 Number.isFinite，避免依赖运行时库（ArkTS 子集更安全） */
function isFiniteNumber(v: number): boolean {
  return v === v && v !== Number.POSITIVE_INFINITY && v !== Number.NEGATIVE_INFINITY;
}

function stripSpaces(s: string): string {
  let out = '';
  for (let i = 0; i < s.length; i++) {
    const c = s.charAt(i);
    if (!isSpace(c)) {
      out = out + c;
    }
  }
  return out;
}

/**
 * 词法分析。数字 / 标识符 / 运算符 / 括号 / 结束符。
 * 注意 2e 会被切成 2 和 e（隐式乘法 2*e），只有 e 后面跟数字才是科学计数法。
 */
function tokenize(src: string): LexResult {
  const out: Token[] = [];
  let i = 0;
  const n = src.length;
  while (i < n) {
    const c = src.charAt(i);
    if (isSpace(c)) {
      i++;
      continue;
    }
    // U+03C0（π）用码点判断：即使源文件经过非 UTF-8 的编码转换也不会失效
    if (c.charCodeAt(0) === 960) {
      out.push(new Token(TokenKind.Id, 'pi', 0));
      i++;
      continue;
    }
    if (isDigit(c) || (c === '.' && i + 1 < n && isDigit(src.charAt(i + 1)))) {
      const start = i;
      while (i < n && isDigit(src.charAt(i))) {
        i++;
      }
      if (i < n && src.charAt(i) === '.') {
        i++;
        while (i < n && isDigit(src.charAt(i))) {
          i++;
        }
      }
      // 科学计数法：只有 e/E 后面确实跟数字时才吸收
      if (i < n) {
        const ec = src.charAt(i);
        if (ec === 'e' || ec === 'E') {
          let j = i + 1;
          if (j < n && (src.charAt(j) === '+' || src.charAt(j) === '-')) {
            j++;
          }
          if (j < n && isDigit(src.charAt(j))) {
            i = j;
            while (i < n && isDigit(src.charAt(i))) {
              i++;
            }
          }
        }
      }
      const text = src.substring(start, i);
      const v = parseFloat(text);
      if (!isFiniteNumber(v)) {
        return new LexResult(out, '数字超出范围 ' + text);
      }
      if (i < n && src.charAt(i) === '.') {
        return new LexResult(out, '数字格式错误 ' + text + '.');
      }
      out.push(new Token(TokenKind.Num, text, v));
      continue;
    }
    if (isAlpha(c)) {
      const start = i;
      while (i < n) {
        const cc = src.charAt(i);
        if (isAlpha(cc) || isDigit(cc) || cc === '_') {
          i++;
        } else {
          break;
        }
      }
      out.push(new Token(TokenKind.Id, src.substring(start, i), 0));
      continue;
    }
    if (c === '(') {
      out.push(new Token(TokenKind.LParen, c, 0));
      i++;
      continue;
    }
    if (c === ')') {
      out.push(new Token(TokenKind.RParen, c, 0));
      i++;
      continue;
    }
    if (c === '+' || c === '-' || c === '*' || c === '/' || c === '^' || c === '%') {
      out.push(new Token(TokenKind.Op, c, 0));
      i++;
      continue;
    }
    return new LexResult(out, '无法识别的字符 ' + c);
  }
  out.push(new Token(TokenKind.End, '', 0));
  return new LexResult(out, '');
}

function isFunctionName(name: string): boolean {
  return name === 'sin' || name === 'cos' || name === 'tan' ||
    name === 'asin' || name === 'acos' || name === 'atan' ||
    name === 'sinh' || name === 'cosh' || name === 'tanh' ||
    name === 'asinh' || name === 'acosh' || name === 'atanh' ||
    name === 'ln' || name === 'log' || name === 'log2' ||
    name === 'sqrt' || name === 'cbrt' || name === 'abs' ||
    name === 'exp' || name === 'floor' || name === 'ceil' ||
    name === 'round' || name === 'sign';
}

/** AST 基类。子类覆盖 eval；基类返回 NaN（解析失败时用它占位）。 */
class ExprNode {
  eval(x: number): number {
    return NaN;
  }
}

/** 字面常量节点 */
class NumNode extends ExprNode {
  value: number;

  constructor(value: number) {
    super();
    this.value = value;
  }

  eval(x: number): number {
    return this.value;
  }
}

/** 变量 x 节点 */
class VarNode extends ExprNode {
  constructor() {
    super();
  }

  eval(x: number): number {
    return x;
  }
}

/** 解析失败占位节点 */
class ErrorNode extends ExprNode {
  constructor() {
    super();
  }

  eval(x: number): number {
    return NaN;
  }
}

/** 一元负号 */
class NegNode extends ExprNode {
  operand: ExprNode;

  constructor(operand: ExprNode) {
    super();
    this.operand = operand;
  }

  eval(x: number): number {
    return -this.operand.eval(x);
  }
}

/** 二元运算 */
class BinNode extends ExprNode {
  op: string;
  left: ExprNode;
  right: ExprNode;

  constructor(op: string, left: ExprNode, right: ExprNode) {
    super();
    this.op = op;
    this.left = left;
    this.right = right;
  }

  eval(x: number): number {
    const a: number = this.left.eval(x);
    const b: number = this.right.eval(x);
    const op: string = this.op;
    if (op === '+') {
      return a + b;
    }
    if (op === '-') {
      return a - b;
    }
    if (op === '*') {
      return a * b;
    }
    if (op === '/') {
      return a / b;
    }
    if (op === '^') {
      return Math.pow(a, b);
    }
    if (op === '%') {
      if (b === 0) {
        return NaN;
      }
      return a - b * Math.floor(a / b);
    }
    return NaN;
  }
}

/** 函数调用（单参数） */
class CallNode extends ExprNode {
  name: string;
  arg: ExprNode;

  constructor(name: string, arg: ExprNode) {
    super();
    this.name = name;
    this.arg = arg;
  }

  eval(x: number): number {
    const v: number = this.arg.eval(x);
    const name: string = this.name;
    if (name === 'sin') {
      return Math.sin(v);
    }
    if (name === 'cos') {
      return Math.cos(v);
    }
    if (name === 'tan') {
      return Math.tan(v);
    }
    if (name === 'asin') {
      if (!(v >= -1 && v <= 1)) {
        return NaN;
      }
      return Math.asin(v);
    }
    if (name === 'acos') {
      if (!(v >= -1 && v <= 1)) {
        return NaN;
      }
      return Math.acos(v);
    }
    if (name === 'atan') {
      return Math.atan(v);
    }
    if (name === 'sinh') {
      return Math.sinh(v);
    }
    if (name === 'cosh') {
      return Math.cosh(v);
    }
    if (name === 'tanh') {
      return Math.tanh(v);
    }
    if (name === 'asinh') {
      return Math.asinh(v);
    }
    if (name === 'acosh') {
      if (!(v >= 1)) {
        return NaN;
      }
      return Math.acosh(v);
    }
    if (name === 'atanh') {
      if (!(v > -1 && v < 1)) {
        return NaN;
      }
      return Math.atanh(v);
    }
    if (name === 'ln') {
      if (!(v > 0)) {
        return NaN;
      }
      return Math.log(v);
    }
    if (name === 'log') {
      if (!(v > 0)) {
        return NaN;
      }
      return Math.log(v) / Math.LN10;
    }
    if (name === 'log2') {
      if (!(v > 0)) {
        return NaN;
      }
      return Math.log(v) / Math.LN2;
    }
    if (name === 'sqrt') {
      if (!(v >= 0)) {
        return NaN;
      }
      return Math.sqrt(v);
    }
    if (name === 'cbrt') {
      return Math.cbrt(v);
    }
    if (name === 'abs') {
      return Math.abs(v);
    }
    if (name === 'exp') {
      return Math.exp(v);
    }
    if (name === 'floor') {
      return Math.floor(v);
    }
    if (name === 'ceil') {
      return Math.ceil(v);
    }
    if (name === 'round') {
      return Math.round(v);
    }
    if (name === 'sign') {
      if (!(v === v)) {
        return NaN;
      }
      if (v > 0) {
        return 1;
      }
      if (v < 0) {
        return -1;
      }
      return 0;
    }
    return NaN;
  }
}

/** 递归下降解析器。错误通过 error 字段向上传递，解析失败时返回 ErrorNode。 */
class Parser {
  tokens: Token[];
  pos: number;
  error: string;
  depth: number;

  constructor(tokens: Token[]) {
    this.tokens = tokens;
    this.pos = 0;
    this.error = '';
    this.depth = 0;
  }

  peek(): Token {
    return this.tokens[this.pos];
  }

  advance(): Token {
    const t: Token = this.tokens[this.pos];
    if (this.pos < this.tokens.length - 1) {
      this.pos++;
    }
    return t;
  }

  fail(msg: string): void {
    if (this.error === '') {
      this.error = msg;
    }
  }

  parse(): ExprNode {
    const node: ExprNode = this.parseExpr();
    if (this.error !== '') {
      return new ErrorNode();
    }
    const t: Token = this.peek();
    if (t.kind !== TokenKind.End) {
      if (t.kind === TokenKind.RParen) {
        this.fail('括号不匹配');
      } else if (t.kind === TokenKind.Num) {
        this.fail('运算符缺失');
      } else {
        this.fail('表达式语法错误');
      }
      return new ErrorNode();
    }
    return node;
  }

  /** expr := term (('+'|'-') term)* */
  parseExpr(): ExprNode {
    let left: ExprNode = this.parseTerm();
    while (this.error === '') {
      const t: Token = this.peek();
      if (t.kind === TokenKind.Op && (t.text === '+' || t.text === '-')) {
        this.advance();
        const right: ExprNode = this.parseTerm();
        left = new BinNode(t.text, left, right);
      } else {
        break;
      }
    }
    return left;
  }

  /** term := unary (('*'|'/'|'%') unary | 隐式乘法)* */
  parseTerm(): ExprNode {
    let left: ExprNode = this.parseUnary();
    while (this.error === '') {
      const t: Token = this.peek();
      if (t.kind === TokenKind.Op &&
        (t.text === '*' || t.text === '/' || t.text === '%')) {
        this.advance();
        const right: ExprNode = this.parseUnary();
        left = new BinNode(t.text, left, right);
      } else if (t.kind === TokenKind.Id || t.kind === TokenKind.LParen) {
        // 隐式乘法：2x、2(x+1)、(x+1)(x-1)、3sin(x)、2π
        const right: ExprNode = this.parsePower();
        left = new BinNode('*', left, right);
      } else {
        break;
      }
    }
    return left;
  }

  /** unary := ('+'|'-') unary | power */
  parseUnary(): ExprNode {
    const t: Token = this.peek();
    if (t.kind === TokenKind.Op && (t.text === '+' || t.text === '-')) {
      this.advance();
      const operand: ExprNode = this.parseUnary();
      if (t.text === '-') {
        return new NegNode(operand);
      }
      return operand;
    }
    return this.parsePower();
  }

  /** power := primary ('^' unary)?  —— 右结合，2^3^2 = 2^(3^2) */
  parsePower(): ExprNode {
    const base: ExprNode = this.parsePrimary();
    if (this.error !== '') {
      return base;
    }
    const t: Token = this.peek();
    if (t.kind === TokenKind.Op && t.text === '^') {
      this.advance();
      const exponent: ExprNode = this.parseUnary();
      return new BinNode('^', base, exponent);
    }
    return base;
  }

  /** primary := number | id | id '(' expr ')' | '(' expr ')' */
  parsePrimary(): ExprNode {
    const t: Token = this.peek();
    if (t.kind === TokenKind.Num) {
      this.advance();
      return new NumNode(t.num);
    }
    if (t.kind === TokenKind.LParen) {
      this.advance();
      if (this.peek().kind === TokenKind.RParen) {
        this.fail('括号内缺少表达式');
        return new ErrorNode();
      }
      this.depth++;
      if (this.depth > 200) {
        this.fail('表达式嵌套过深');
        return new ErrorNode();
      }
      const inner: ExprNode = this.parseExpr();
      if (this.error !== '') {
        return inner;
      }
      if (this.peek().kind !== TokenKind.RParen) {
        this.fail('括号不匹配');
        return new ErrorNode();
      }
      this.advance();
      this.depth--;
      return inner;
    }
    if (t.kind === TokenKind.Id) {
      const raw: string = t.text;
      const name: string = raw.toLowerCase();
      if (name === 'x') {
        this.advance();
        return new VarNode();
      }
      if (name === 'pi') {
        this.advance();
        return new NumNode(Math.PI);
      }
      if (name === 'e') {
        this.advance();
        return new NumNode(Math.E);
      }
      if (name === 'tau') {
        this.advance();
        return new NumNode(Math.PI * 2);
      }
      if (isFunctionName(name)) {
        this.advance();
        if (this.peek().kind !== TokenKind.LParen) {
          this.fail('函数 ' + name + ' 缺少括号');
          return new ErrorNode();
        }
        this.advance();
        if (this.peek().kind === TokenKind.RParen) {
          this.fail('函数 ' + name + ' 缺少参数');
          return new ErrorNode();
        }
        if (this.peek().kind === TokenKind.End) {
          this.fail('括号不匹配');
          return new ErrorNode();
        }
        const arg: ExprNode = this.parseExpr();
        if (this.error !== '') {
          return new ErrorNode();
        }
        if (this.peek().kind !== TokenKind.RParen) {
          this.fail('括号不匹配');
          return new ErrorNode();
        }
        this.advance();
        return new CallNode(name, arg);
      }
      this.fail('未知标识符 ' + raw);
      return new ErrorNode();
    }
    if (t.kind === TokenKind.RParen) {
      this.fail('括号不匹配');
      return new ErrorNode();
    }
    this.fail('运算符位置错误');
    return new ErrorNode();
  }
}

/** 编译结果。ok=false 时 eval 恒为 NaN。 */
export class CompiledExpression {
  ok: boolean;
  error: string;
  root: ExprNode;

  constructor(ok: boolean, error: string, root: ExprNode) {
    this.ok = ok;
    this.error = error;
    this.root = root;
  }

  eval(x: number): number {
    if (!this.ok) {
      return NaN;
    }
    return this.root.eval(x);
  }
}

/**
 * 编译表达式。接受可选的 'y=' 或 'f(x)=' 前缀（大小写不敏感、允许空格）。
 * 失败时返回 ok=false 且 error 为中文说明。
 */
export function compileExpression(src: string): CompiledExpression {
  let text: string = src.trim();
  if (text.length === 0) {
    return new CompiledExpression(false, '表达式为空', new ErrorNode());
  }
  const eqIndex: number = text.indexOf('=');
  if (eqIndex >= 0) {
    const head: string = stripSpaces(text.substring(0, eqIndex)).toLowerCase();
    if (head === 'y' || head === 'f(x)') {
      text = text.substring(eqIndex + 1).trim();
      if (text.length === 0) {
        return new CompiledExpression(false, '表达式为空', new ErrorNode());
      }
    } else {
      return new CompiledExpression(false, '只支持 y= 或 f(x)= 形式的表达式', new ErrorNode());
    }
  }
  if (text.length > 4000) {
    return new CompiledExpression(false, '表达式过长', new ErrorNode());
  }
  const lex: LexResult = tokenize(text);
  if (lex.error !== '') {
    return new CompiledExpression(false, lex.error, new ErrorNode());
  }
  const parser: Parser = new Parser(lex.tokens);
  const root: ExprNode = parser.parse();
  if (parser.error !== '') {
    return new CompiledExpression(false, parser.error, new ErrorNode());
  }
  return new CompiledExpression(true, '', root);
}

/** y 轴取值范围裁剪阈值：|y| 超过它的样本会被夹到 ±1e12，避免无穷大压扁图形 */
const RANGE_LIMIT: number = 1e12;

/**
 * 由一组采样 y 值计算绘图窗口的 [yMin, yMax]。
 * - 忽略 NaN / ±Infinity / 非数字
 * - 全部无效时返回 [-10, 10]
 * - |y| > 1e12 的样本夹到 ±1e12
 * - yMin == yMax 时上下各扩展 1
 */
export function autoRange(samples: number[]): number[] {
  let lo: number = 0;
  let hi: number = 0;
  let count: number = 0;
  for (let i = 0; i < samples.length; i++) {
    let v: number = samples[i];
    if (!isFiniteNumber(v)) {
      continue;
    }
    if (v > RANGE_LIMIT) {
      v = RANGE_LIMIT;
    }
    if (v < -RANGE_LIMIT) {
      v = -RANGE_LIMIT;
    }
    if (count === 0) {
      lo = v;
      hi = v;
    } else {
      if (v < lo) {
        lo = v;
      }
      if (v > hi) {
        hi = v;
      }
    }
    count++;
  }
  if (count === 0) {
    return [-10, 10];
  }
  if (hi === lo) {
    return [lo - 1, hi + 1];
  }
  return [lo, hi];
}
