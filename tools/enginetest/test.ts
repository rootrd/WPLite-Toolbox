import { Dec, decAdd, decSub, decMul, decDiv, decRound, decFormat, FormatOptions, decCompare, decPowInt } from './Dec.ts';
import { NumFns } from './Functions.ts';

let pass = 0;
let fail = 0;

function fmt(x: Dec, p: number): string {
  return decFormat(x, p, new FormatOptions());
}

function R(x: Dec, p: number): Dec {
  return decRound(x, p);
}

function near(name: string, got: Dec, expect: number, p: number, tol: number): void {
  const g = Number(got.toPlainString());
  const rel = Math.abs(g - expect) / (Math.abs(expect) > 1e-300 ? Math.abs(expect) : 1);
  const ok = isFinite(g) && rel <= tol;
  if (ok) { pass++; } else {
    fail++;
    console.log('FAIL ' + name + ' got=' + fmt(got, p) + ' (' + g + ') expect=' + expect);
  }
}

function eq(name: string, got: string, expect: string): void {
  if (got === expect) { pass++; } else {
    fail++;
    console.log('FAIL ' + name + ' got=[' + got + '] expect=[' + expect + ']');
  }
}

eq('add', fmt(R(decAdd(Dec.parse('0.1'), Dec.parse('0.2'), 40), 16), 16), '0.3');
eq('add2', fmt(R(decAdd(Dec.parse('1.5e10'), Dec.parse('2.5'), 40), 16), 16), '15,000,000,002.5');
eq('sub', fmt(R(decSub(Dec.parse('1'), Dec.parse('0.9'), 40), 16), 16), '0.1');
eq('mul', fmt(R(decMul(Dec.parse('123456789'), Dec.parse('987654321')), 16), 16), '1.219326311126353e+17');
eq('div', fmt(decDiv(Dec.parse('10'), Dec.parse('3'), 16), 16), '3.333333333333333');
eq('div2', fmt(decDiv(Dec.parse('2'), Dec.parse('3'), 32), 32), '0.66666666666666666666666666666667');
eq('neg', fmt(R(decMul(Dec.parse('-5'), Dec.parse('3')), 16), 16), '-15');
eq('roundUp', fmt(R(Dec.parse('9.9999999999999995'), 16), 16), '10');
eq('sci1', fmt(Dec.parse('1e16'), 16), '1e+16');
eq('plain1', fmt(Dec.parse('9999999999999999'), 16), '9,999,999,999,999,999');
eq('small', fmt(Dec.parse('1e-5'), 16), '0.00001');
eq('small2', fmt(Dec.parse('1e-25'), 16), '1e-25');
eq('zero', fmt(Dec.parse('0'), 16), '0');
eq('neg0', fmt(Dec.parse('-0.5'), 16), '-0.5');
eq('e5', fmt(Dec.parse('123456.789e3'), 16), '123,456,789');

near('sin1', NumFns.sin(Dec.one(), 16), Math.sin(1), 16, 1e-15);
near('cos1', NumFns.cos(Dec.one(), 16), Math.cos(1), 16, 1e-15);
near('tan1', NumFns.tan(Dec.one(), 16), Math.tan(1), 16, 1e-15);
near('sin0', NumFns.sin(Dec.parse('0'), 16), 0, 16, 1e-15);
near('cos0', NumFns.cos(Dec.parse('0'), 16), 1, 16, 1e-15);
near('sin30', NumFns.sin(Dec.parse('0.52359877559829887307710723054658'), 16), 0.5, 16, 1e-14);
near('sin10', NumFns.sin(Dec.parse('10'), 16), Math.sin(10), 16, 1e-14);
near('sin100', NumFns.sin(Dec.parse('100'), 16), Math.sin(100), 16, 1e-13);
near('ln2', NumFns.ln(Dec.parse('2'), 16), Math.LN2, 16, 1e-15);
near('ln10', NumFns.ln(Dec.parse('10'), 16), Math.LN10, 16, 1e-15);
near('ln1e100', NumFns.ln(Dec.parse('1e100'), 16), Math.log(1e100), 16, 1e-15);
near('ln0.5', NumFns.ln(Dec.parse('0.5'), 16), Math.log(0.5), 16, 1e-15);
near('ln001', NumFns.ln(Dec.parse('0.01'), 16), Math.log(0.01), 16, 1e-14);
near('exp1', NumFns.exp(Dec.one(), 16), Math.E, 16, 1e-15);
near('exp10', NumFns.exp(Dec.parse('10'), 16), Math.exp(10), 16, 1e-15);
near('expm1', NumFns.exp(Dec.parse('-1'), 16), Math.exp(-1), 16, 1e-15);
near('sqrt2', NumFns.sqrt(Dec.parse('2'), 16), Math.SQRT2, 16, 1e-15);
near('sqrt3', NumFns.sqrt(Dec.parse('3'), 16), Math.sqrt(3), 16, 1e-15);
near('sqrt1e-7', NumFns.sqrt(Dec.parse('1e-7'), 16), Math.sqrt(1e-7), 16, 1e-15);
near('sqrt2e10', NumFns.sqrt(Dec.parse('2e10'), 16), Math.sqrt(2e10), 16, 1e-15);
near('atan1', NumFns.atan(Dec.one(), 16), Math.PI / 4, 16, 1e-15);
near('atan5', NumFns.atan(Dec.parse('5'), 16), Math.atan(5), 16, 1e-15);
near('atan0.1', NumFns.atan(Dec.parse('0.1'), 16), Math.atan(0.1), 16, 1e-15);
near('asin1', NumFns.asin(Dec.one(), 16), Math.PI / 2, 16, 1e-15);
near('acos0', NumFns.acos(Dec.parse('0'), 16), Math.PI / 2, 16, 1e-15);
near('log10_2', NumFns.log10(Dec.parse('2'), 16), Math.log10(2), 16, 1e-14);
near('pow2_10', NumFns.pow(Dec.parse('2'), Dec.parse('10'), 16), 1024, 16, 1e-14);
near('pow2_half', NumFns.pow(Dec.parse('2'), Dec.parse('0.5'), 16), Math.SQRT2, 16, 1e-14);
near('pow15_3', NumFns.pow(Dec.parse('1.5'), Dec.parse('3'), 16), 3.375, 16, 1e-14);
near('powNegExp', NumFns.pow(Dec.parse('2'), Dec.parse('-2'), 16), 0.25, 16, 1e-14);
near('fact5', NumFns.factorial(Dec.parse('5'), 16), 120, 16, 1e-14);
near('fact20', NumFns.factorial(Dec.parse('20'), 16), 2432902008176640000, 16, 1e-14);
near('sinh1', NumFns.sinh(Dec.one(), 16), Math.sinh(1), 16, 1e-14);
near('tanh1', NumFns.tanh(Dec.one(), 16), Math.tanh(1), 16, 1e-14);
near('asinh2', NumFns.asinh(Dec.parse('2'), 16), Math.asinh(2), 16, 1e-14);
near('atanh05', NumFns.atanh(Dec.parse('0.5'), 16), Math.atanh(0.5), 16, 1e-14);
near('root3_27', NumFns.root(Dec.parse('27'), 3, 16), 3, 16, 1e-13);
console.log('pi=' + fmt(NumFns.pi(32), 32));
console.log('e=' + fmt(NumFns.e(32), 32));
console.log('sin1_32=' + fmt(NumFns.sin(Dec.one(), 32), 32));
console.log('ln2_32=' + fmt(NumFns.ln(Dec.parse('2'), 32), 32));
console.log('sqrt2_32=' + fmt(NumFns.sqrt(Dec.parse('2'), 32), 32));
console.log('pass=' + pass + ' fail=' + fail);
