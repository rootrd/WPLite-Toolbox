import { CompiledExpression, compileExpression, autoRange } from './Plotter.ts';

// NOTE: assertions are intentionally ASCII-only: on Windows PowerShell 5.1 a
// Get-Content/Set-Content round-trip can mangle UTF-8 Chinese, so the suite never
// compares Chinese text. Exact error strings are documented in Plotter.ets.
let pass = 0;
let fail = 0;

function failMsg(name: string, detail: string): void {
  fail++;
  console.log('FAIL ' + name + ' ' + detail);
}

function near(name: string, expr: string, x: number, expect: number, tol: number): void {
  const c: CompiledExpression = compileExpression(expr);
  if (!c.ok) {
    failMsg(name, 'compile failed src=[' + expr + '] err=[' + c.error + ']');
    return;
  }
  const got: number = c.eval(x);
  const scale: number = Math.abs(expect) > 1 ? Math.abs(expect) : 1;
  const diff: number = Math.abs(got - expect);
  if (diff <= tol * scale) {
    pass++;
  } else {
    failMsg(name, 'src=[' + expr + '] x=' + x + ' got=' + got + ' expect=' + expect + ' diff=' + diff);
  }
}

function near0(name: string, expr: string, x: number, expect: number): void {
  near(name, expr, x, expect, 1e-12);
}

function eqNum(name: string, expr: string, x: number, expect: number): void {
  const c: CompiledExpression = compileExpression(expr);
  if (!c.ok) {
    failMsg(name, 'compile failed src=[' + expr + '] err=[' + c.error + ']');
    return;
  }
  const got: number = c.eval(x);
  if (got === expect) {
    pass++;
  } else {
    failMsg(name, 'src=[' + expr + '] x=' + x + ' got=' + got + ' expect=' + expect);
  }
}

function isNaNCase(name: string, expr: string, x: number): void {
  const c: CompiledExpression = compileExpression(expr);
  if (!c.ok) {
    failMsg(name, 'compile failed src=[' + expr + '] err=[' + c.error + ']');
    return;
  }
  const got: number = c.eval(x);
  if (Number.isNaN(got)) {
    pass++;
  } else {
    failMsg(name, 'src=[' + expr + '] x=' + x + ' got=' + got + ' expect=NaN');
  }
}

function bad(name: string, src: string): void {
  const c: CompiledExpression = compileExpression(src);
  if (!c.ok && c.error.length > 0 && Number.isNaN(c.eval(1)) && Number.isNaN(c.eval(0))) {
    pass++;
  } else {
    failMsg(name, 'src=[' + src + '] ok=' + c.ok + ' error=[' + c.error + '] eval=' + c.eval(1));
  }
}

function diffErr(name: string, a: string, b: string): void {
  const ca: CompiledExpression = compileExpression(a);
  const cb: CompiledExpression = compileExpression(b);
  if (!ca.ok && !cb.ok && ca.error.length > 0 && cb.error.length > 0 && ca.error !== cb.error) {
    pass++;
  } else {
    failMsg(name, 'a=[' + a + '] errA=[' + ca.error + '] b=[' + b + '] errB=[' + cb.error + ']');
  }
}

function eqStr(name: string, got: string, expect: string): void {
  if (got === expect) {
    pass++;
  } else {
    failMsg(name, 'got=[' + got + '] expect=[' + expect + ']');
  }
}

function eqArr(name: string, got: number[], expect: number[]): void {
  let ok: boolean = got.length === expect.length;
  if (ok) {
    for (let i = 0; i < got.length; i++) {
      if (got[i] !== expect[i]) {
        ok = false;
        break;
      }
    }
  }
  if (ok) {
    pass++;
  } else {
    failMsg(name, 'got=[' + got.join(',') + '] expect=[' + expect.join(',') + ']');
  }
}

// ---------- compare against Math (relative tolerance 1e-12) ----------
near0('sin', 'sin(x)', 0.7, Math.sin(0.7));
near0('cos', 'cos(x)', 1.1, Math.cos(1.1));
near0('tan', 'tan(x)', 0.4, Math.tan(0.4));
near0('2x', '2x', 3, 6);
near0('x^2-1', 'x^2-1', 2.5, 5.25);
near0('(x+1)(x-1)', '(x+1)(x-1)', 5, 24);
near0('3sin+cos2x', '3sin(x)+cos(2x)', 0.3, 3 * Math.sin(0.3) + Math.cos(0.6));
eqNum('pow_right_assoc', '2^3^2', 0, 512);
eqNum('neg_pow', '-x^2', 3, -9);
eqNum('two_pow_neg1', '2^-1', 0, 0.5);
eqNum('neg_base_cube', '(-2)^3', 0, -8);
near0('sqrt2_pow', '2^0.5', 0, Math.SQRT2);
near0('nested_sqrt', 'sqrt(x^2+1)', 3, Math.sqrt(10));
near0('abs_sin', 'abs(sin(x))', -1, Math.abs(Math.sin(-1)));
near0('sin_cos_nest', 'sin(cos(0))', 0, Math.sin(1));

// ---------- implicit multiplication ----------
near0('implicit_2x', '2x', 3, 6);
near0('implicit_2_paren', '2(x+1)', 3, 8);
near0('implicit_paren_paren', '(x+1)(x-1)', 5, 24);
near0('implicit_3sin', '3sin(0)', 0, 0);
near0('implicit_2pi', '2pi', 0, 6.283185307179586);
near0('implicit_x_paren', 'x(x+1)', 4, 20);
near0('implicit_2_pi_char', '2\u03c0', 0, Math.PI * 2);
near0('implicit_3x2', '3x^2', 2, 12);
near0('implicit_2x2_pow', '2x^2', 3, 18);
near0('implicit_x_x', '(x)(x)', 3, 9);
near0('implicit_sin_cos', 'sin(x)cos(x)', 0.5, Math.sin(0.5) * Math.cos(0.5));
near0('implicit_num_paren', '2(3)', 0, 6);
near0('implicit_space', '2 x', 3, 6);

// ---------- constants ----------
near0('const_pi', 'pi', 0, Math.PI);
near0('const_PI_upper', 'PI', 0, Math.PI);
near0('const_e', 'e', 0, Math.E);
near0('const_tau', 'tau', 0, Math.PI * 2);
near0('const_2e', '2e', 0, 2 * Math.E);
near0('const_e_in_ln', 'ln(e)', 0, 1);

// ---------- functions ----------
near0('ln', 'ln(x)', 2.5, Math.log(2.5));
near0('log10', 'log(1000)', 0, 3);
near0('log2', 'log2(8)', 0, 3);
near0('sqrt', 'sqrt(9)', 0, 3);
near0('cbrt', 'cbrt(-27)', 0, -3);
near0('abs', 'abs(-3.5)', 0, 3.5);
near0('exp', 'exp(0)', 0, 1);
near0('floor', 'floor(2.7)', 0, 2);
near0('ceil', 'ceil(2.1)', 0, 3);
near0('round_up', 'round(2.5)', 0, 3);
near0('round_neg', 'round(-2.5)', 0, -2);
near0('sign_neg', 'sign(-4)', 0, -1);
near0('sign_zero', 'sign(0)', 0, 0);
near0('sinh', 'sinh(1)', 0, Math.sinh(1));
near0('cosh', 'cosh(1)', 0, Math.cosh(1));
near0('tanh', 'tanh(1)', 0, Math.tanh(1));
near0('asinh', 'asinh(2)', 0, Math.asinh(2));
near0('acosh', 'acosh(2)', 0, Math.acosh(2));
near0('atanh', 'atanh(0.5)', 0, Math.atanh(0.5));
near0('asin', 'asin(0.5)', 0, Math.PI / 6);
near0('acos', 'acos(0.5)', 0, Math.PI / 3);
near0('atan', 'atan(1)', 0, Math.PI / 4);
near0('upper_sin', 'SIN(x)', 1, Math.sin(1));

// ---------- precedence / associativity ----------
eqNum('prec_mul_add', '2+3*4', 0, 14);
eqNum('prec_paren', '(2+3)*4', 0, 20);
eqNum('prec_pow_mul', '2*3^2', 0, 18);
eqNum('prec_neg_pow', '-2^2', 0, -4);
eqNum('prec_mul_neg', '2*-3', 0, -6);
eqNum('prec_sub_neg', '3--2', 0, 5);
eqNum('unary_plus', '+x', 7, 7);
eqNum('unary_double_neg', '--x', 5, 5);
eqNum('mod_pos', '5%3', 0, 2);
eqNum('mod_neg_a', '-5%3', 0, 1);
eqNum('mod_neg_b', '5%-3', 0, -1);
eqNum('mod_float', '7.5%2', 0, 1.5);
eqNum('prec_combo', '2+3*4^2', 0, 50);
eqNum('div_assoc', '1/2/2', 0, 0.25);
eqNum('sub_assoc', '2-3-4', 0, -5);

// ---------- number literals ----------
near0('num_dec', '1.5+1.5', 0, 3);
near0('num_dot_lead', '.5*2', 0, 1);
near0('num_sci', '1e3', 0, 1000);
near0('num_sci_neg', '1.5e-2', 0, 0.015);
near0('num_sci_var', '2e3x', 2, 4000);
near0('num_sci_add', '1e3+1', 0, 1001);
near0('num_trailing_dot', '1.+1', 0, 2);

// ---------- y= / f(x)= prefix ----------
near0('prefix_y', 'y=2x', 3, 6);
near0('prefix_Y_space', 'Y = 2X', 3, 6);
near0('prefix_fx', 'f(x)=x^2', 4, 16);
near0('prefix_fx_space', '  f ( x ) = sin(x)', 0.5, Math.sin(0.5));
near0('prefix_y_plus', 'y=x+1', 3, 4);

// ---------- domain ----------
isNaNCase('domain_sqrt_neg', 'sqrt(-1)', 0);
isNaNCase('domain_ln_zero', 'ln(0)', 0);
isNaNCase('domain_ln_neg', 'ln(-2)', 0);
isNaNCase('domain_asin', 'asin(2)', 0);
isNaNCase('domain_acos', 'acos(2)', 0);
isNaNCase('domain_atanh', 'atanh(1)', 0);
isNaNCase('domain_acosh', 'acosh(0.5)', 0);
isNaNCase('domain_log_zero', 'log(0)', 0);
isNaNCase('domain_log2_neg', 'log2(-1)', 0);
isNaNCase('domain_frac_pow_neg', '(-8)^(1/3)', 0);
isNaNCase('domain_mod_zero', '5%0', 0);
isNaNCase('domain_zero_div_zero', '0/0', 0);
eqNum('inf_div_zero', '1/0', 0, Infinity);
eqNum('inf_div_zero_neg', '-1/0', 0, -Infinity);

// ---------- errors ----------
bad('err_empty', '');
bad('err_empty_prefix', 'y=');
bad('err_paren_open', '(x+1');
bad('err_op_end', 'x+');
bad('err_unknown_id', 'foo(x)');
bad('err_sin_no_arg', 'sin()');
bad('err_sqrt_no_arg', 'sqrt()');
bad('err_extra_rparen', 'x)');
bad('err_bad_prefix', 'x=1');
bad('err_num_format', '1.2.3');
bad('err_func_no_paren', 'sin');
bad('err_unknown_char', '@');
bad('err_double_op', 'x**2');
bad('err_two_numbers', '2 3');
bad('err_paren_empty', '()');
bad('err_unclosed_nested', '((x)');
diffErr('err_distinct_paren_vs_op', '(x+1', 'x+');
diffErr('err_distinct_unknown_vs_paren', 'foo(x)', '(x+1');
diffErr('err_distinct_arg_vs_unknown', 'sin()', 'foo(x)');

// ok=true must carry an empty error string
const okCase: CompiledExpression = compileExpression('x+1');
eqStr('ok_error_empty', okCase.error, '');
eqStr('bad_error_nonempty', compileExpression('x+').error.length > 0 ? 'yes' : 'no', 'yes');

// ---------- autoRange ----------
eqArr('range_empty', autoRange([]), [-10, 10]);
eqArr('range_all_nan', autoRange([NaN, NaN, NaN]), [-10, 10]);
eqArr('range_all_inf', autoRange([Infinity, -Infinity, NaN]), [-10, 10]);
eqArr('range_flat', autoRange([1, 1]), [0, 2]);
eqArr('range_mixed', autoRange([3, -2, NaN]), [-2, 3]);
eqArr('range_single', autoRange([0.5]), [-0.5, 1.5]);
eqArr('range_symmetric', autoRange([5, -5, 0]), [-5, 5]);
eqArr('range_huge_clamp', autoRange([1e15]), [1e12 - 1, 1e12 + 1]);
eqArr('range_huge_mixed', autoRange([-1e15, 2]), [-1e12, 2]);
eqArr('range_zero', autoRange([0, 0, 0]), [-1, 1]);
eqArr('range_small', autoRange([1e-9]), [1e-9 - 1, 1e-9 + 1]);

console.log('pass=' + pass + ' fail=' + fail);
if (fail > 0) {
  process.exit(1);
}
