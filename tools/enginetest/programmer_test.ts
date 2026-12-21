import { U64, ProgrammerEngine, BASE_BIN, BASE_DEC, BASE_HEX, BASE_OCT, WORD_BYTE, WORD_DWORD, WORD_QWORD, WORD_WORD } from './Programmer.ts';

let pass = 0;
let fail = 0;

function eq(actual: string, expected: string, label: string): void {
  if (actual === expected) {
    pass++;
  } else {
    fail++;
    console.log('FAIL ' + label + '\n  expected: ' + expected + '\n  actual  : ' + actual);
  }
}

function eqn(actual: number, expected: number, label: string): void {
  eq(String(actual), String(expected), label);
}

function toBig(v: U64): bigint {
  return (BigInt(v.hi >>> 0) << 32n) | BigInt(v.lo >>> 0);
}

function fromBig(b: bigint): U64 {
  const m: bigint = (1n << 64n) - 1n;
  const x: bigint = b & m;
  return new U64(Number(x >> 32n), Number(x & 0xFFFFFFFFn));
}

// ---------- U64 ----------
const cases: string[] = ['0', '1', '2', '255', '65535', '65536', '4294967295', '4294967296',
  '18446744073709551615', '12345678901234567', '9223372036854775808'];
for (const cs of cases) {
  const v: U64 = U64.fromDecimalString(cs);
  eq(v.toDecimalString(), cs, 'decimal roundtrip ' + cs);
  eq(toBig(v).toString(), cs, 'decimal -> bigint ' + cs);
  eq(v.toBaseString(16), toBig(v).toString(16).toUpperCase(), 'hex ' + cs);
  eq(v.toBaseString(2), toBig(v).toString(2), 'bin ' + cs);
  eq(v.toBaseString(8), toBig(v).toString(8), 'oct ' + cs);
}

const vals: U64[] = ['0', '1', '7', '255', '1000000', '4294967296', '987654321012345',
  '18446744073709551615'].map((s: string) => U64.fromDecimalString(s));

for (const a of vals) {
  const A: bigint = toBig(a);
  for (const b of vals) {
    const B: bigint = toBig(b);
    eq(toBig(a.add(b)).toString(), ((A + B) & ((1n << 64n) - 1n)).toString(), 'add ' + A + '+' + B);
    eq(toBig(a.sub(b)).toString(), ((A - B) & ((1n << 64n) - 1n)).toString(), 'sub ' + A + '-' + B);
    eq(toBig(a.mul(b)).toString(), ((A * B) & ((1n << 64n) - 1n)).toString(), 'mul ' + A + '*' + B);
    eq(toBig(a.and(b)).toString(), (A & B).toString(), 'and ' + A + '&' + B);
    eq(toBig(a.or(b)).toString(), (A | B).toString(), 'or ' + A + '|' + B);
    eq(toBig(a.xor(b)).toString(), (A ^ B).toString(), 'xor ' + A + '^' + B);
    eq(a.cmp(b) === 0, A === B, 'cmp ' + A + ' ' + B);
    if (!b.isZero()) {
      const qr: U64[] = a.divmod(b);
      eq(toBig(qr[0]).toString(), (A / B).toString(), 'div ' + A + '/' + B);
      eq(toBig(qr[1]).toString(), (A % B).toString(), 'mod ' + A + '%' + B);
    }
  }
  eq(toBig(a.not()).toString(), (~A & ((1n << 64n) - 1n)).toString(), 'not ' + A);
  eq(toBig(a.neg()).toString(), ((-A) & ((1n << 64n) - 1n)).toString(), 'neg ' + A);
  for (let s = 0; s < 64; s += 7) {
    eq(toBig(a.shl(s)).toString(), ((A << BigInt(s)) & ((1n << 64n) - 1n)).toString(), 'shl ' + A + ' ' + s);
    eq(toBig(a.shr(s)).toString(), (A >> BigInt(s)).toString(), 'shr ' + A + ' ' + s);
  }
}

// mask / signed
eq(U64.fromDecimalString('255').mask(8).toDecimalString(), '255', 'mask8 keeps 255');
eq(U64.fromDecimalString('256').mask(8).toDecimalString(), '0', 'mask8 clears 256');
eq(U64.fromDecimalString('65535').mask(16).toDecimalString(), '65535', 'mask16');
eq(U64.fromDecimalString('65536').mask(16).toDecimalString(), '0', 'mask16 clears');
eq(U64.fromDecimalString('4294967296').mask(32).toDecimalString(), '0', 'mask32');
eq(U64.fromDecimalString('1').not().mask(8).toSignedDecimalString(8), '-2', 'signed byte ~1 = -2');
eq(U64.fromDecimalString('128').toSignedDecimalString(8), '-128', 'signed byte -128');
eq(U64.fromDecimalString('9223372036854775808').toSignedDecimalString(64), '-9223372036854775808', 'signed qword min');

// ---------- engine ----------
const e: ProgrammerEngine = new ProgrammerEngine();
e.setBase(BASE_HEX);
e.inputDigit(15);
e.inputDigit(15);
eq(e.display(), 'FF', 'hex input FF');
e.setBase(BASE_DEC);
eq(e.display(), '255', 'hex FF -> dec');
e.setBase(BASE_BIN);
eq(e.display(), '1111 1111', 'hex FF -> bin grouped');
e.setBase(BASE_OCT);
eq(e.display(), '377', 'hex FF -> oct');
e.setBase(BASE_DEC);
e.clearAll();

// 1 + 2 = 3
e.setBase(BASE_DEC);
e.inputDigit(1);
e.setOperator('+');
e.inputDigit(2);
e.equals();
eq(e.display(), '3', '1+2');

// repeated equals repeats the last operand: 3+2 -> 5 -> 7
e.equals();
eq(e.display(), '5', 'repeat equals 3+2');
e.equals();
eq(e.display(), '7', 'repeat equals 5+2');

// 10 / 3 = 3, 10 mod 3 = 1
e.clearAll();
e.inputDigit(1);
e.inputDigit(0);
e.setOperator('/');
e.inputDigit(3);
e.equals();
eq(e.display(), '3', '10/3 trunc');
e.clearAll();
e.inputDigit(1);
e.inputDigit(0);
e.setOperator('mod');
e.inputDigit(3);
e.equals();
eq(e.display(), '1', '10 mod 3');

// division by zero
e.clearAll();
e.inputDigit(5);
e.setOperator('/');
e.inputDigit(0);
e.equals();
eq(e.hasError(), true, 'div zero error');
e.clearAll();
eq(e.display(), '0', 'clear after error');

// bitwise
e.clearAll();
e.inputDigit(1);
e.inputDigit(2); // 12
e.setOperator('and');
e.inputDigit(1);
e.inputDigit(0); // 10
e.equals();
eq(e.display(), '8', '12 and 10 = 8');

e.setOperator('or');
e.inputDigit(3);
e.equals();
eq(e.display(), '11', '8 or 3 = 11');

e.setOperator('xor');
e.inputDigit(3);
e.equals();
eq(e.display(), '8', '11 xor 3 = 8');

e.bitNot();
eq(e.display(), '-9', 'not 8 with qword = -9 signed');

// word size masking
e.clearAll();
e.setWordBits(WORD_BYTE);
e.setValue(U64.fromDecimalString('255'));
eq(e.display(), '-1', 'byte 255 shows -1 signed');
e.bitNot();
eq(e.display(), '0', 'not -1 in byte = 0');
e.setWordBits(WORD_DWORD);
e.setValue(U64.fromDecimalString('4294967295'));
eq(e.display(), '-1', 'dword max shows -1');
e.setWordBits(WORD_WORD);
e.setValue(U64.fromDecimalString('100000'));
eq(e.display(), '-31,072', 'word mask 100000 -> -31,072 signed');
e.setWordBits(WORD_QWORD);

// shifts
e.clearAll();
e.inputDigit(1);
e.setOperator('lsh');
e.inputDigit(4);
e.equals();
eq(e.display(), '16', '1 lsh 4 = 16');
e.clearAll();
e.inputDigit(1);
e.inputDigit(2);
e.inputDigit(8); // 128
e.setOperator('rsh');
e.inputDigit(3);
e.equals();
eq(e.display(), '16', '128 rsh 3 = 16');

// bit toggle grid
e.clearAll();
e.toggleBit(7);
eq(e.display(), '128', 'toggle bit 7');
e.toggleBit(0);
eq(e.display(), '129', 'toggle bit 0');
e.toggleBit(7);
eq(e.display(), '1', 'untoggle bit 7');
eqn(e.bits().length, 64, 'bits length qword');
eqn(e.bits()[0], 1, 'bits[0]');
e.setWordBits(WORD_BYTE);
eqn(e.bits().length, 8, 'bits length byte');

// negative hex display
e.setWordBits(WORD_QWORD);
e.clearAll();
e.setBase(BASE_HEX);
e.toggleBit(63);
eq(e.display(), '8000 0000 0000 0000', 'bit63 hex');
e.setBase(BASE_DEC);
eq(e.display(), '-9,223,372,036,854,775,808', 'bit63 dec signed');
e.setBase(BASE_HEX);
e.negate();
eq(e.display(), '8000 0000 0000 0000', 'negate min stays min');

// setValueFromBase
e.clearAll();
e.setBase(BASE_HEX);
eq(e.setValueFromBase('FF', 16), true, 'parse hex 255');
eq(e.display(), 'FF', 'display hex 255');
eq(e.setValueFromBase('3G', 16), false, 'reject bad hex');
e.setBase(BASE_DEC);
eq(e.setValueFromBase('18446744073709551615', 10), true, 'parse max');
eq(e.display(), '-1', 'max qword signed dec');

// backspace
e.clearAll();
e.inputDigit(1);
e.inputDigit(2);
e.inputDigit(3);
e.backspace();
eq(e.display(), '12', 'backspace 123 -> 12');
e.backspace();
e.backspace();
eq(e.display(), '0', 'backspace to zero');

// allBasesText
e.clearAll();
e.inputDigit(2);
e.inputDigit(5);
e.inputDigit(5);
const all: string[] = e.allBasesText();
eq(all[0].indexOf('FF') === 0, true, 'allBases hex');
eq(all[1].indexOf('255') === 0, true, 'allBases dec');
eq(all[2].indexOf('377') === 0, true, 'allBases oct');
eq(all[3].indexOf('1111 1111') === 0, true, 'allBases bin');

console.log('Programmer: pass=' + pass + ' fail=' + fail);
if (fail > 0) {
  process.exit(1);
}
