import { CalcEngine, CalcMode } from './CalcEngine.ts';

let pass = 0;
let fail = 0;
function eq(name: string, got: string, expect: string) {
  if (got === expect) { pass++; } else { fail++; console.log('FAIL ' + name + ' got=[' + got + '] expect=[' + expect + ']'); }
}

function press(e: CalcEngine, seq: string[]) {
  for (const k of seq) {
    if (k === '+') e.setOperator('+');
    else if (k === '-') e.setOperator('-');
    else if (k === '*') e.setOperator('*');
    else if (k === '/') e.setOperator('/');
    else if (k === '=') e.equals();
    else if (k === '.') e.inputDot();
    else if (k === 'C') e.clearAll();
    else if (k === 'BS') e.backspace();
    else if (k === 'NEG') e.toggleSign();
    else if (k === '^') e.setOperator('^');
    else if (k === 'mod') e.setOperator('mod');
    else if (k === '(') e.openParen();
    else if (k === ')') e.closeParen();
    else e.inputDigit(Number(k));
  }
}

const e = new CalcEngine();
// 1) 10 / 3
press(e, ['1','0','/','3','=']);
eq('std_div', e.getDisplayText(), '3.333333333333333');
// 2) 2 + 3 * 4 left-to-right in standard
press(e, ['C','2','+','3','*','4','=']);
eq('std_ltr', e.getDisplayText(), '20');
// 3) grouping
press(e, ['C','1','2','3','4','5','6','7']);
eq('std_group', e.getDisplayText(), '1,234,567');
// 4) sqrt 9
e.clearAll(); e.inputDigit(9); e.unary('sqrt');
eq('sqrt9', e.getDisplayText(), '3');
// 5) 1/0 error
e.clearAll(); e.inputDigit(1); e.setOperator('/'); e.inputDigit(0); e.equals();
eq('div0', e.getDisplayText(), 'Cannot divide by zero');
// 6) repeated equals: 2 + 3 = = -> 8
e.clearAll(); press(e, ['2','+','3','=','=']);
eq('repeat_eq', e.getDisplayText(), '8');
// 7) percent: 200 + 10% = 220
e.clearAll(); press(e, ['2','0','0','+','1','0']); e.percent(); e.equals();
eq('pct_add', e.getDisplayText(), '220');
// 8) scientific precedence 2 + 3 * 4 = 14
e.setMode(CalcMode.Scientific);
e.clearAll(); press(e, ['2','+','3','*','4','=']);
eq('sci_prec', e.getDisplayText(), '14');
// 9) scientific 10/3 -> 32 digits
e.clearAll(); press(e, ['1','0','/','3','=']);
eq('sci_div', e.getDisplayText(), '3.3333333333333333333333333333333');
// 10) sci: 5 + = ? just check display after operator shows partial
e.clearAll(); press(e, ['5','+']);
eq('sci_partial', e.getDisplayText(), '5');
// 11) history recorded
eq('history_len', String(e.getHistory().length), '2');
// 12) sin 30 deg = 0.5
e.clearAll(); press(e, ['3','0']); e.unary('sin');
eq('sin30', e.getDisplayText(), '0.5');
// 13) memory
e.clearAll(); press(e, ['4','2']); e.memoryStore(); e.clearAll(); eq('mem_display', e.getDisplayText(), '0');
e.memoryRecall();
eq('mem_recall', e.getDisplayText(), '42');
// 14) big number
e.clearAll(); e.inputDigit(1); e.inputDot();
for (let i = 0; i < 10; i++) e.inputDigit(0);
eq('typed_dot', e.getDisplayText(), '1.0000000000');
// 15) factorial 20
e.clearAll(); press(e, ['2','0']); e.unary('fact');
eq('fact20', e.getDisplayText(), '2,432,902,008,176,640,000');

// --- extended cases ---
e.setMode(CalcMode.Standard);
e.clearAll(); press(e, ['0','.','1','+','0','.','2','=']);
eq('float_add', e.getDisplayText(), '0.3');
e.clearAll(); press(e, ['1','2','3','BS']);
eq('backspace', e.getDisplayText(), '12');
e.clearAll(); press(e, ['1','2','+','3','4']); e.clearEntry(); press(e, ['5','=']);
eq('clear_entry', e.getDisplayText(), '17');
e.clearAll(); press(e, ['4']); e.unary('inv');
eq('inv4', e.getDisplayText(), '0.25');
e.setMode(CalcMode.Scientific);
e.clearAll(); press(e, ['2','^','1','0','=']);
eq('pow_2_10', e.getDisplayText(), '1,024');
e.clearAll(); press(e, ['1','0','mod','3','=']);
eq('mod', e.getDisplayText(), '1');
e.clearAll(); press(e, ['5']); e.unary('fact');
eq('fact5', e.getDisplayText(), '120');
e.clearAll(); press(e, ['1','0','0']); e.unary('log');
eq('log100', e.getDisplayText(), '2');
e.clearAll(); press(e, ['9','0']); e.unary('sin');
eq('sin90', e.getDisplayText(), '1');
e.clearAll(); press(e, ['4','5']); e.unary('tan');
eq('tan45', e.getDisplayText(), '1');
e.clearAll(); press(e, ['0','.','5']); e.unary('asin');
eq('asin05', e.getDisplayText(), '30');
e.clearAll(); press(e, ['9']); e.unary('sqrt');
eq('sqrt9', e.getDisplayText(), '3');
e.clearAll(); press(e, ['2','^','0','.','5','=']);
eq('pow_half', e.getDisplayText(), '1.4142135623730950488016887242097');
e.clearAll(); press(e, ['8','+','2','*','3','=']);
eq('sci_prec2', e.getDisplayText(), '14');
e.clearAll(); press(e, ['(','2','+','3',')','*','4','=']);
eq('sci_paren', e.getDisplayText(), '20');
e.clearAll(); press(e, ['1','/','0','=']);
eq('sci_div0', e.getDisplayText(), 'Cannot divide by zero');
e.clearAll(); press(e, ['5']); e.unary('ln');
eq('ln5', e.getDisplayText(), '1.6094379124341003746007593332262');
console.log('pass=' + pass + ' fail=' + fail);
