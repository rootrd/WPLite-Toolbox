/**
 * 日期计算引擎单元测试（Node >= 22，原生 TS 类型擦除，直接 node date_test.ts）。
 *
 * 运行前先把引擎同步到本目录（.ets -> .ts）。注意：本机是 PowerShell 5.1，
 * Get-Content 默认按 ANSI 读取，会把中文注释读坏，必须显式指定 UTF-8：
 *   Copy-Item ..\..\entry\src\main\ets\core\Dec.ets .\Dec.ts -Force
 *   $src = [System.IO.File]::ReadAllText(
 *       (Join-Path '..\..\entry\src\main\ets\core' 'DateCalc.ets'),
 *       [System.Text.Encoding]::UTF8)
 *   $out = $src -replace "'./Dec'", "'./Dec.ts'"
 *   [System.IO.File]::WriteAllText((Join-Path (Get-Location) 'DateCalc.ts'), $out,
 *       (New-Object System.Text.UTF8Encoding($false)))
 * 然后：node date_test.ts（输出 pass=N fail=M，fail > 0 时 exit 1）
 *
 * 说明（语义固化）：
 *   - diff 采用 Windows 计算器的「向前借位」拆解：
 *       2024-02-29 -> 2025-02-28 = 0 年 11 月 30 天（totalDays = 365），
 *       而不是「1 年 0 月 0 天」；理由：2 月 29 日按日借位需要向 2025-01 借 31 天。
 *       2023-01-31 -> 2023-02-28 = 0 年 0 月 28 天（2 月没有 31 日，不计整月）。
 *   - add 采用「加年/加月后裁剪到月末」：2024-01-31 +1 月 = 2024-02-29。
 */

import { DateCalc } from './DateCalc.ts';
import type { DateYmd, DateDiff } from './DateCalc.ts';

let pass = 0;
let fail = 0;

function ymd(year: number, month: number, day: number): DateYmd {
  const r: DateYmd = { year: year, month: month, day: day };
  return r;
}

function ds(d: DateYmd): string {
  return d.year + '-' + d.month + '-' + d.day;
}

function eqB(name: string, got: boolean, want: boolean): void {
  if (got === want) { pass++; } else {
    fail++;
    console.log('FAIL ' + name + ' got=' + got + ' expect=' + want);
  }
}

function eqN(name: string, got: number, want: number): void {
  if (got === want) { pass++; } else {
    fail++;
    console.log('FAIL ' + name + ' got=' + got + ' expect=' + want);
  }
}

function eqS(name: string, got: string, want: string): void {
  if (got === want) { pass++; } else {
    fail++;
    console.log('FAIL ' + name + ' got=[' + got + '] expect=[' + want + ']');
  }
}

function eqD(name: string, got: DateYmd, want: DateYmd): void {
  if (got.year === want.year && got.month === want.month && got.day === want.day) {
    pass++;
  } else {
    fail++;
    console.log('FAIL ' + name + ' got=[' + ds(got) + '] expect=[' + ds(want) + ']');
  }
}

function eqDiff(name: string, got: DateDiff, neg: boolean, y: number, m: number,
  d: number, total: number): void {
  const ok = got.negative === neg && got.years === y && got.months === m &&
    got.days === d && got.totalDays === total;
  if (ok) { pass++; } else {
    fail++;
    console.log('FAIL ' + name + ' got=[' + got.negative + ' ' + got.years + 'y ' +
      got.months + 'm ' + got.days + 'd total=' + got.totalDays + '] expect=[' + neg +
      ' ' + y + 'y ' + m + 'm ' + d + 'd total=' + total + ']');
  }
}

// ---------------------------------------------------------------- 闰年
console.log('--- 闰年 / 每月天数 ---');
eqB('isLeap(1900)=false', DateCalc.isLeap(1900), false);
eqB('isLeap(2000)=true', DateCalc.isLeap(2000), true);
eqB('isLeap(2024)=true', DateCalc.isLeap(2024), true);
eqB('isLeap(2100)=false', DateCalc.isLeap(2100), false);
eqB('isLeap(2023)=false', DateCalc.isLeap(2023), false);

eqN('daysInMonth(2024,2)=29', DateCalc.daysInMonth(2024, 2), 29);
eqN('daysInMonth(2023,2)=28', DateCalc.daysInMonth(2023, 2), 28);
eqN('daysInMonth(2000,2)=29', DateCalc.daysInMonth(2000, 2), 29);
eqN('daysInMonth(1900,2)=28', DateCalc.daysInMonth(1900, 2), 28);
eqN('daysInMonth(2024,1)=31', DateCalc.daysInMonth(2024, 1), 31);
eqN('daysInMonth(2023,4)=30', DateCalc.daysInMonth(2023, 4), 30);
eqN('daysInMonth(2023,12)=31', DateCalc.daysInMonth(2023, 12), 31);

// ---------------------------------------------------------------- 校验
console.log('--- 校验 ---');
eqB('isValid 2023-02-29=false', DateCalc.isValid(ymd(2023, 2, 29)), false);
eqB('isValid 2024-02-29=true', DateCalc.isValid(ymd(2024, 2, 29)), true);
eqB('isValid 2024-13-01=false', DateCalc.isValid(ymd(2024, 13, 1)), false);
eqB('isValid 0000-01-01=false', DateCalc.isValid(ymd(0, 1, 1)), false);
eqB('isValid 10000-01-01=false', DateCalc.isValid(ymd(10000, 1, 1)), false);
eqB('isValid 2024-00-10=false', DateCalc.isValid(ymd(2024, 0, 10)), false);
eqB('isValid 2024-01-00=false', DateCalc.isValid(ymd(2024, 1, 0)), false);
eqB('isValid 2024-12-31=true', DateCalc.isValid(ymd(2024, 12, 31)), true);
eqB('isValid 2024-1-1.5=false', DateCalc.isValid(ymd(2024, 1, 1.5)), false);

// ---------------------------------------------------------------- 比较
console.log('--- 比较 ---');
eqN('compare 同日期=0', DateCalc.compare(ymd(2026, 12, 12), ymd(2026, 12, 12)), 0);
eqN('compare 2024-01-01<2024-01-02', DateCalc.compare(ymd(2024, 1, 1), ymd(2024, 1, 2)), -1);
eqN('compare 2025-01-01>2024-12-31', DateCalc.compare(ymd(2025, 1, 1), ymd(2024, 12, 31)), 1);

// ---------------------------------------------------------------- 差值
console.log('--- 差值 ---');
eqDiff('diff 2026-12-12 -> 2027-01-01', DateCalc.diff(ymd(2026, 12, 12), ymd(2027, 1, 1)),
  false, 0, 0, 20, 20);
// 语义固化：2/29 按借位法拆解为 0 年 11 月 30 天（totalDays 365），并非 1 年 0 月 0 天。
eqDiff('diff 2024-02-29 -> 2025-02-28', DateCalc.diff(ymd(2024, 2, 29), ymd(2025, 2, 28)),
  false, 0, 11, 30, 365);
eqDiff('diff 2020-01-01 -> 2030-01-01', DateCalc.diff(ymd(2020, 1, 1), ymd(2030, 1, 1)),
  false, 10, 0, 0, 3653);
eqDiff('diff 2027-01-01 -> 2026-12-12 (反向)', DateCalc.diff(ymd(2027, 1, 1), ymd(2026, 12, 12)),
  true, 0, 0, 20, -20);
eqDiff('diff 同日期', DateCalc.diff(ymd(2026, 12, 12), ymd(2026, 12, 12)),
  false, 0, 0, 0, 0);
// 2 月没有 31 日：不计整月，全部落到天（Windows 借位法的结果）。
eqDiff('diff 2023-01-31 -> 2023-02-28', DateCalc.diff(ymd(2023, 1, 31), ymd(2023, 2, 28)),
  false, 0, 0, 28, 28);
eqDiff('diff 2024-01-31 -> 2024-02-29', DateCalc.diff(ymd(2024, 1, 31), ymd(2024, 2, 29)),
  false, 0, 0, 29, 29);
// 1 年 0 月 0 天：2/29 加 1 年裁剪到 2/28，再差 1 天到 3/1。
eqDiff('diff 2024-02-29 -> 2025-03-01', DateCalc.diff(ymd(2024, 2, 29), ymd(2025, 3, 1)),
  false, 1, 0, 0, 366);
eqDiff('diff 2024-01-01 -> 2024-12-31', DateCalc.diff(ymd(2024, 1, 1), ymd(2024, 12, 31)),
  false, 0, 11, 30, 365);
eqDiff('diff 2000-01-01 -> 2000-03-01', DateCalc.diff(ymd(2000, 1, 1), ymd(2000, 3, 1)),
  false, 0, 2, 0, 60);
eqDiff('diff 2024-02-28 -> 2024-03-01', DateCalc.diff(ymd(2024, 2, 28), ymd(2024, 3, 1)),
  false, 0, 0, 2, 2);
eqDiff('diff 2023-12-31 -> 2024-01-01', DateCalc.diff(ymd(2023, 12, 31), ymd(2024, 1, 1)),
  false, 0, 0, 1, 1);
eqDiff('diff 1999-12-31 -> 2000-01-01', DateCalc.diff(ymd(1999, 12, 31), ymd(2000, 1, 1)),
  false, 0, 0, 1, 1);

// 拆解结果可回代：from + y年 + m月 + d天 == to（要求用例均无月末裁剪冲突）。
const backA = DateCalc.diff(ymd(2024, 2, 29), ymd(2025, 2, 28));
eqD('diff 回代 2024-02-29 +0y11m30d = 2025-02-28',
  DateCalc.add(ymd(2024, 2, 29), backA.years, backA.months, backA.days, false),
  ymd(2025, 2, 28));
const backB = DateCalc.diff(ymd(2026, 12, 12), ymd(2027, 1, 1));
eqD('diff 回代 2026-12-12 +0y0m20d = 2027-01-01',
  DateCalc.add(ymd(2026, 12, 12), backB.years, backB.months, backB.days, false),
  ymd(2027, 1, 1));

// ---------------------------------------------------------------- 加法
console.log('--- 加 / 减 ---');
eqD('2024-01-31 +1月', DateCalc.add(ymd(2024, 1, 31), 0, 1, 0, false), ymd(2024, 2, 29));
eqD('2023-01-31 +1月', DateCalc.add(ymd(2023, 1, 31), 0, 1, 0, false), ymd(2023, 2, 28));
eqD('2024-02-29 +1年', DateCalc.add(ymd(2024, 2, 29), 1, 0, 0, false), ymd(2025, 2, 28));
eqD('2026-12-12 +20天', DateCalc.add(ymd(2026, 12, 12), 0, 0, 20, false), ymd(2027, 1, 1));
eqD('2026-01-01 -1天', DateCalc.add(ymd(2026, 1, 1), 0, 0, 1, true), ymd(2025, 12, 31));
eqD('2024-03-31 -1月', DateCalc.add(ymd(2024, 3, 31), 0, 1, 0, true), ymd(2024, 2, 29));
eqD('2026-01-31 -1月', DateCalc.add(ymd(2026, 1, 31), 0, 1, 0, true), ymd(2025, 12, 31));
eqD('2024-01-31 +1年+1月+1天', DateCalc.add(ymd(2024, 1, 31), 1, 1, 1, false),
  ymd(2025, 3, 1));
eqD('2026-12-12 -1年-1月-1天', DateCalc.add(ymd(2026, 12, 12), 1, 1, 1, true),
  ymd(2025, 11, 11));
eqD('2024-01-01 +0/0/0 不变', DateCalc.add(ymd(2024, 1, 1), 0, 0, 0, false),
  ymd(2024, 1, 1));
eqD('2000-02-29 +1年', DateCalc.add(ymd(2000, 2, 29), 1, 0, 0, false), ymd(2001, 2, 28));
eqD('2024-12-31 +1天', DateCalc.add(ymd(2024, 12, 31), 0, 0, 1, false), ymd(2025, 1, 1));
eqD('2024-02-28 +1天', DateCalc.add(ymd(2024, 2, 28), 0, 0, 1, false), ymd(2024, 2, 29));
eqD('2023-02-28 +1天', DateCalc.add(ymd(2023, 2, 28), 0, 0, 1, false), ymd(2023, 3, 1));
eqD('1970-01-01 +19723天 = 2024-01-01', DateCalc.add(ymd(1970, 1, 1), 0, 0, 19723, false),
  ymd(2024, 1, 1));
eqD('2024-01-01 -19723天 = 1970-01-01', DateCalc.add(ymd(2024, 1, 1), 0, 0, 19723, true),
  ymd(1970, 1, 1));
eqD('2024-01-15 +13月 跨年', DateCalc.add(ymd(2024, 1, 15), 0, 13, 0, false),
  ymd(2025, 2, 15));
eqD('2024-01-31 +13月 裁剪', DateCalc.add(ymd(2024, 1, 31), 0, 13, 0, false),
  ymd(2025, 2, 28));
eqD('2024-01-31 +1月+30天', DateCalc.add(ymd(2024, 1, 31), 0, 1, 30, false),
  ymd(2024, 3, 30));

// ---------------------------------------------------------------- 星期
console.log('--- 星期 / 名称 / 格式 ---');
eqN('weekday 2026-12-12=6(六)', DateCalc.weekday(ymd(2026, 12, 12)), 6);
eqN('weekday 1970-01-01=4(四)', DateCalc.weekday(ymd(1970, 1, 1)), 4);
eqN('weekday 2000-01-01=6(六)', DateCalc.weekday(ymd(2000, 1, 1)), 6);
eqN('weekday 2024-02-29=4(四)', DateCalc.weekday(ymd(2024, 2, 29)), 4);
eqN('weekday 2000-02-29=2(二)', DateCalc.weekday(ymd(2000, 2, 29)), 2);
eqN('weekday 1900-01-01=1(一)', DateCalc.weekday(ymd(1900, 1, 1)), 1);

eqS('weekdayName 2026-12-12', DateCalc.weekdayName(ymd(2026, 12, 12)), '星期六');
eqS('weekdayName 1970-01-01', DateCalc.weekdayName(ymd(1970, 1, 1)), '星期四');
eqS('weekdayName 2024-02-29', DateCalc.weekdayName(ymd(2024, 2, 29)), '星期四');

eqS('monthName(1)', DateCalc.monthName(1), '一月');
eqS('monthName(2)', DateCalc.monthName(2), '二月');
eqS('monthName(12)', DateCalc.monthName(12), '十二月');
eqS('monthName(13)=空', DateCalc.monthName(13), '');

eqS('format 2026-12-12', DateCalc.format(ymd(2026, 12, 12)), '2026年12月12日');
eqS('format 2024-01-01', DateCalc.format(ymd(2024, 1, 1)), '2024年1月1日');

// ---------------------------------------------------------------- 与 Date 交叉验证
console.log('--- 与 Date.UTC 交叉验证 ---');
function oracleDays(y: number, m: number, d: number): number {
  return Date.UTC(y, m - 1, d) / 86400000;
}

let badDays = 0;
let firstBad = '';
let seed = 123456789;
for (let i = 0; i < 400; i++) {
  seed = (seed * 1103515245 + 12345) % 2147483648;
  const y1 = 1900 + (seed % 200);
  seed = (seed * 1103515245 + 12345) % 2147483648;
  const m1 = 1 + (seed % 12);
  const d1 = 1 + (seed % DateCalc.daysInMonth(y1, m1));
  seed = (seed * 1103515245 + 12345) % 2147483648;
  const y2 = 1900 + (seed % 200);
  seed = (seed * 1103515245 + 12345) % 2147483648;
  const m2 = 1 + (seed % 12);
  const d2 = 1 + (seed % DateCalc.daysInMonth(y2, m2));
  const a = ymd(y1, m1, d1);
  const b = ymd(y2, m2, d2);
  const got = DateCalc.diff(a, b).totalDays;
  const want = oracleDays(y2, m2, d2) - oracleDays(y1, m1, d1);
  if (got !== want) {
    badDays++;
    if (firstBad === '') {
      firstBad = ds(a) + ' -> ' + ds(b) + ' got=' + got + ' expect=' + want;
    }
  }
  // 星期也必须与 Date 一致
  const wd = DateCalc.weekday(a);
  const wdWant = new Date(Date.UTC(y1, m1 - 1, d1)).getUTCDay();
  if (wd !== wdWant) {
    badDays++;
    if (firstBad === '') {
      firstBad = 'weekday ' + ds(a) + ' got=' + wd + ' expect=' + wdWant;
    }
  }
  // 纯天数回代：add(a, 0, 0, diff) 必须等于 b
  const total = got;
  const round = DateCalc.add(a, 0, 0, total, false);
  if (round.year !== y2 || round.month !== m2 || round.day !== d2) {
    badDays++;
    if (firstBad === '') {
      firstBad = 'add 回代 ' + ds(a) + ' +' + total + 'd give ' + ds(round) +
        ' expect ' + ds(b);
    }
  }
}
if (badDays === 0) { pass++; } else {
  fail++;
  console.log('FAIL 交叉验证 totalDays/weekday/add 共 ' + badDays + ' 处不一致，首个：' + firstBad);
}

// 日序数往返：闰年边界逐日巡检（1980..2050 每年 2/28、2/29、3/1、12/31）。
let badRound = 0;
let firstBadRound = '';
for (let y = 1980; y <= 2050; y++) {
  const probes: DateYmd[] = [
    ymd(y, 1, 1), ymd(y, 2, 28), ymd(y, 3, 1), ymd(y, 12, 31)
  ];
  if (DateCalc.isLeap(y)) {
    probes.push(ymd(y, 2, 29));
  }
  for (let k = 0; k < probes.length; k++) {
    const p = probes[k];
    const base = ymd(1970, 1, 1);
    const n = DateCalc.diff(base, p).totalDays;
    const back = DateCalc.add(base, 0, 0, n, false);
    if (back.year !== p.year || back.month !== p.month || back.day !== p.day) {
      badRound++;
      if (firstBadRound === '') {
        firstBadRound = ds(p) + ' -> ' + n + 'd -> ' + ds(back);
      }
    }
  }
}
if (badRound === 0) { pass++; } else {
  fail++;
  console.log('FAIL 日序数往返 ' + badRound + ' 处不一致，首个：' + firstBadRound);
}

console.log('pass=' + pass + ' fail=' + fail);
if (fail > 0) {
  process.exit(1);
}
