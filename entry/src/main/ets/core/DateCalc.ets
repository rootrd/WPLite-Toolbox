/**
 * Microsoft Calculator - HarmonyOS port
 * 日期计算引擎（纯计算模块，不含 UI，无时区/时分秒）。
 *
 * 导出 API：
 *   export interface DateYmd { year: number; month: number; day: number }
 *   export interface DateDiff {
 *     negative: boolean; years: number; months: number; days: number; totalDays: number;
 *   }
 *   export class DateCalc {
 *     static isLeap(y: number): boolean
 *     static daysInMonth(y: number, m: number): number
 *     static isValid(d: DateYmd): boolean
 *     static compare(a: DateYmd, b: DateYmd): number
 *     static diff(from: DateYmd, to: DateYmd): DateDiff
 *     static add(from: DateYmd, years: number, months: number, days: number,
 *                subtract: boolean): DateYmd
 *     static weekday(from: DateYmd): number
 *     static weekdayName(from: DateYmd): string
 *     static monthName(m: number): string
 *     static format(d: DateYmd): string
 *   }
 *
 * 语义（对齐 Windows 计算器「日期计算」）：
 *   - 全部运算走「日序数」：以 1970-01-01 为第 0 天（Hinnant civil_from_days /
 *     days_from_civil，Math.floor 处理负数），纯整数，不依赖 Date 对象与时区。
 *   - diff：先算 totalDays = 后 - 前（带符号），再用 Windows 的「向前借位」法把
 *     |前→后| 拆成年/月/日：日不足时向月借（借结束日期前一个月的实际天数，可连续借），
 *     月为负时向年借 12 个月。因此：
 *       2023-01-31 → 2023-02-28 = 0 年 0 月 28 天；
 *       2024-02-29 → 2025-02-28 = 0 年 11 月 30 天（不是 1 年 0 月 0 天）；
 *       2026-12-12 → 2027-01-01 = 0 年 0 月 20 天，totalDays = 20。
 *     negative 为 true 时 years/months/days 仍是非负的绝对值，只有 totalDays 带符号。
 *   - add：顺序固定为 年 → 月 → 日；加年/加月后若日溢出则裁剪到当月最后一天
 *     （2024-01-31 + 1 月 = 2024-02-29，2024-02-29 + 1 年 = 2025-02-28），最后加天
 *     可跨月跨年；subtract = true 时三项都取负（先减年、再减月、最后减天）。
 *   - 有效日期范围为 1..9999 年（isValid 校验）；add 不做年份夹取，但保证返回的
 *     月/日合法（会被裁剪到月末）。
 */

import { Dec } from './Dec';

/** 年月日。month 为 1..12；不含时区、时分秒。 */
export interface DateYmd {
  year: number;
  month: number;
  day: number;
}

/**
 * 日期差。
 * negative：to < from 时为 true；years/months/days 是绝对值方向的拆解结果；
 * totalDays：带符号的总天数（to - from）。
 */
export interface DateDiff {
  negative: boolean;
  years: number;
  months: number;
  days: number;
  totalDays: number;
}

const DATE_MONTH_NAMES: string[] = [
  '一月', '二月', '三月', '四月', '五月', '六月',
  '七月', '八月', '九月', '十月', '十一月', '十二月'
];

const DATE_WEEKDAY_NAMES: string[] = [
  '星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'
];

const DATE_MONTH_DAYS: number[] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

/** 0000-03-01 到 1970-01-01 的天数（Hinnant 算法常数）。 */
const DATE_EPOCH_SHIFT: number = 719468;

/** 把任意 number 规整成整数；非有限值按 0 处理，避免 NaN 传播。 */
function dateTrunc(v: number): number {
  if (!isFinite(v)) {
    return 0;
  }
  return Math.trunc(v);
}

function dateIsLeapYear(y: number): boolean {
  const yy = dateTrunc(y);
  if (yy % 4 !== 0) {
    return false;
  }
  if (yy % 100 !== 0) {
    return true;
  }
  return yy % 400 === 0;
}

function dateDaysInMonth(y: number, m: number): number {
  const mm = dateTrunc(m);
  if (mm < 1 || mm > 12) {
    return 0;
  }
  if (mm === 2 && dateIsLeapYear(y)) {
    return 29;
  }
  return DATE_MONTH_DAYS[mm - 1];
}

/** 公历年月日 -> 日序数（1970-01-01 为 0），对答案数范围内全部整数精确。 */
function dateCivilToDays(y: number, m: number, d: number): number {
  let yy = y;
  if (m <= 2) {
    yy = yy - 1;
  }
  const era = Math.floor(yy / 400);
  const yoe = yy - era * 400;
  const mp = (m + 9) % 12;
  const doy = Math.floor((153 * mp + 2) / 5) + d - 1;
  const doe = yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy;
  return era * 146097 + doe - DATE_EPOCH_SHIFT;
}

/** 日序数 -> 公历年月日（dateCivilToDays 的逆运算）。 */
function dateDaysToCivil(z0: number): DateYmd {
  const z = z0 + DATE_EPOCH_SHIFT;
  const era = Math.floor(z / 146097);
  const doe = z - era * 146097;
  const yoe = Math.floor(
    (doe - Math.floor(doe / 1460) + Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365
  );
  const y0 = yoe + era * 400;
  const doy = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
  const mp = Math.floor((5 * doy + 2) / 153);
  const day = doy - Math.floor((153 * mp + 2) / 5) + 1;
  const month = mp < 10 ? mp + 3 : mp - 9;
  let year = y0;
  if (month <= 2) {
    year = year + 1;
  }
  const out: DateYmd = { year: year, month: month, day: day };
  return out;
}

export class DateCalc {
  /** 是否为闰年（格里高利历）。 */
  static isLeap(y: number): boolean {
    return dateIsLeapYear(y);
  }

  /** 某年某月的天数；m 取 1..12，越界返回 0。 */
  static daysInMonth(y: number, m: number): number {
    return dateDaysInMonth(y, m);
  }

  /** 校验：年 1..9999、月 1..12、日为当月合法日，且三项均为整数。 */
  static isValid(d: DateYmd): boolean {
    if (!isFinite(d.year) || !isFinite(d.month) || !isFinite(d.day)) {
      return false;
    }
    const y = Math.trunc(d.year);
    const m = Math.trunc(d.month);
    const day = Math.trunc(d.day);
    if (y !== d.year || m !== d.month || day !== d.day) {
      return false;
    }
    if (y < 1 || y > 9999) {
      return false;
    }
    if (m < 1 || m > 12) {
      return false;
    }
    if (day < 1) {
      return false;
    }
    return day <= dateDaysInMonth(y, m);
  }

  /** 比较：a < b 返回 -1，a === b 返回 0，a > b 返回 1。 */
  static compare(a: DateYmd, b: DateYmd): number {
    if (a.year !== b.year) {
      return a.year < b.year ? -1 : 1;
    }
    if (a.month !== b.month) {
      return a.month < b.month ? -1 : 1;
    }
    if (a.day !== b.day) {
      return a.day < b.day ? -1 : 1;
    }
    return 0;
  }

  /**
   * 日期差：totalDays 带符号（to - from），年/月/日按 Windows 计算器的
   * 「向前借位」法拆解（绝对值方向）。两日期相同时全部为 0。
   */
  static diff(from: DateYmd, to: DateYmd): DateDiff {
    const fromDays = DateCalc.dayNumber(from);
    const toDays = DateCalc.dayNumber(to);
    const totalDays = toDays - fromDays;

    let negative = false;
    let sY = from.year;
    let sM = from.month;
    let sD = from.day;
    let eY = to.year;
    let eM = to.month;
    let eD = to.day;
    if (totalDays < 0) {
      negative = true;
      sY = to.year;
      sM = to.month;
      sD = to.day;
      eY = from.year;
      eM = from.month;
      eD = from.day;
    }

    let years = eY - sY;
    let months = eM - sM;
    let days = eD - sD;

    // 日不足：向结束日期前一个月借实际天数，可连续借（最多两次足够）。
    let borrow = 0;
    while (days < 0 && borrow < 12) {
      const monthIndex = eY * 12 + (eM - 1) - 1 - borrow;
      const by = Math.floor(monthIndex / 12);
      const bm = monthIndex - by * 12 + 1;
      days = days + dateDaysInMonth(by, bm);
      months = months - 1;
      borrow = borrow + 1;
    }
    while (months < 0) {
      months = months + 12;
      years = years - 1;
    }
    if (years < 0) {
      years = 0;
    }
    if (days < 0) {
      days = 0;
    }

    const out: DateDiff = {
      negative: negative,
      years: years,
      months: months,
      days: days,
      totalDays: totalDays
    };
    return out;
  }

  /**
   * 日期加减：年 -> 月 -> 日，逐段裁剪到月末；subtract 为 true 时三项都取负。
   */
  static add(from: DateYmd, years: number, months: number, days: number,
    subtract: boolean): DateYmd {
    const sign = subtract ? -1 : 1;
    const dy = dateTrunc(years);
    const dm = dateTrunc(months);
    const dd = dateTrunc(days);

    // 1) 年：日裁剪到该年该月的最后一天（2/29 + 1 年 -> 2/28）。
    let y = dateTrunc(from.year) + sign * dy;
    let m = dateTrunc(from.month);
    let d = DateCalc.clampDay(y, m, dateTrunc(from.day));

    // 2) 月：按月份序号推进，再裁剪到月末（1/31 + 1 月 -> 2/28 或 2/29）。
    let monthIndex = y * 12 + (m - 1) + sign * dm;
    y = Math.floor(monthIndex / 12);
    m = monthIndex - y * 12 + 1;
    d = DateCalc.clampDay(y, m, d);

    // 3) 日：直接按日序数推进，可跨月跨年。
    const total = dateCivilToDays(y, m, d) + sign * dd;
    return dateDaysToCivil(total);
  }

  /** 星期：0 = 周日 .. 6 = 周六（1970-01-01 为周四 = 4）。 */
  static weekday(from: DateYmd): number {
    const n = dateCivilToDays(from.year, from.month, from.day);
    return ((n + 4) % 7 + 7) % 7;
  }

  /** 星期名：'星期日' .. '星期六'。 */
  static weekdayName(from: DateYmd): string {
    const wd = DateCalc.weekday(from);
    if (wd < 0 || wd > 6) {
      return '';
    }
    return DATE_WEEKDAY_NAMES[wd];
  }

  /** 月份名：'一月' .. '十二月'；越界返回空串。 */
  static monthName(m: number): string {
    const mm = dateTrunc(m);
    if (mm < 1 || mm > 12) {
      return '';
    }
    return DATE_MONTH_NAMES[mm - 1];
  }

  /** 格式化为 '2026年12月12日'（不补零）。 */
  static format(d: DateYmd): string {
    return Dec.numberToString(dateTrunc(d.year)) + '年' +
      Dec.numberToString(dateTrunc(d.month)) + '月' +
      Dec.numberToString(dateTrunc(d.day)) + '日';
  }

  /** 年月日 -> 日序数（1970-01-01 = 0）。 */
  private static dayNumber(d: DateYmd): number {
    return dateCivilToDays(d.year, d.month, d.day);
  }

  /** 把日裁剪到 y-m 当月的合法范围 [1, daysInMonth]。 */
  private static clampDay(y: number, m: number, day: number): number {
    const dim = dateDaysInMonth(y, m);
    if (dim <= 0) {
      return 1;
    }
    if (day < 1) {
      return 1;
    }
    if (day > dim) {
      return dim;
    }
    return day;
  }
}
