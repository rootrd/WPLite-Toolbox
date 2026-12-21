/**
 * Microsoft Calculator - HarmonyOS port
 * 单位换算引擎（纯计算模块，不依赖 UI / 系统库，只依赖同目录 Dec）。
 *
 * 统一换算模型（所有类别一致）：
 *   base   = value * factor + offset
 *   result = (base - offsetTo) / factorTo
 * 每个类别选一个基准单位（factor '1'、offset '0'）；温度以摄氏度为基准：
 *   摄氏度 C : factor '1'        offset '0'
 *   华氏度 F : factor 5/9        offset -160/9（即 -32 * factor，见下方说明）
 *   开尔文 K : factor '1'        offset '-273.15'
 * 全部运算走 Dec 任意精度核心，绝不使用二进制浮点；结果四舍五入到 40 位有效数字，
 * 去掉多余尾零，输出 toPlainString 风格（无分组、无科学计数）。
 *
 * 导出 API：
 *   export interface UnitDef { id: string; name: string; symbol: string; factor: string; offset: string }
 *   export interface UnitCategory { id: string; name: string; units: UnitDef[] }
 *   export class UnitConverter {
 *     static categories(): UnitCategory[]
 *     static findCategory(id: string): UnitCategory | null
 *     static convert(valueText: string, fromId: string, toId: string, categoryId: string): string
 *   }
 */
import { Dec, decAdd, decSub, decMul, decDiv, decRound } from './Dec';

/** UnitDef: 一个单位。factor / offset 为十进制字符串（精确），base = v*factor + offset。 */
export interface UnitDef {
  id: string;
  name: string;
  symbol: string;
  factor: string;
  offset: string;
}

/** UnitCategory: 一个换算类别，units[0] 不一定是基准单位，基准由 factor '1' + offset '0' 决定。 */
export interface UnitCategory {
  id: string;
  name: string;
  units: UnitDef[];
}

/** decAdd/decSub 的对齐窗口：足够覆盖温度 offset 与极大数值的组合。 */
const CONV_ALIGN: number = 90;
/** 内部除法保留的有效位数（比输出多 20 位保护位）。 */
const CONV_WORK: number = 60;
/** 对外输出的有效位数。 */
const CONV_OUT: number = 40;

function mkUnit(id: string, name: string, symbol: string, factor: string, offset: string): UnitDef {
  const u: UnitDef = { id: id, name: name, symbol: symbol, factor: factor, offset: offset };
  return u;
}

function mkCat(id: string, name: string, units: UnitDef[]): UnitCategory {
  const c: UnitCategory = { id: id, name: name, units: units };
  return c;
}

/**
 * 温度：华氏度系数取 5/9 的 70 位截断值，offset 取 -32 * factor（与 -160/9 相差 < 1e-70）。
 * 这样 (32 * factor + offset) 精确抵消为 0，32F -> 0C 没有残差；
 * 若 factor / offset 各自独立取 34 位近似，32F 会残留 ~1e-33 的误差，
 * 在 40 位输出下会变成 0.0000000000000000000000000000000002 之类的脏值。
 */
const F_FACTOR: string = '0.5555555555555555555555555555555555555555555555555555555555555555555555';
const F_OFFSET: string = '-17.777777777777777777777777777777777777777777777777777777777777777777776';

const LENGTH_UNITS: UnitDef[] = [
  mkUnit('mm', '毫米', 'mm', '0.001', '0'),
  mkUnit('cm', '厘米', 'cm', '0.01', '0'),
  mkUnit('m', '米', 'm', '1', '0'),
  mkUnit('km', '千米', 'km', '1000', '0'),
  mkUnit('in', '英寸', 'in', '0.0254', '0'),
  mkUnit('ft', '英尺', 'ft', '0.3048', '0'),
  mkUnit('yd', '码', 'yd', '0.9144', '0'),
  mkUnit('mi', '英里', 'mi', '1609.344', '0'),
  mkUnit('nmi', '海里', 'nmi', '1852', '0')
];

const AREA_UNITS: UnitDef[] = [
  mkUnit('mm2', '平方毫米', 'mm²', '0.000001', '0'),
  mkUnit('cm2', '平方厘米', 'cm²', '0.0001', '0'),
  mkUnit('m2', '平方米', 'm²', '1', '0'),
  mkUnit('km2', '平方千米', 'km²', '1000000', '0'),
  mkUnit('in2', '平方英寸', 'in²', '0.00064516', '0'),
  mkUnit('ft2', '平方英尺', 'ft²', '0.09290304', '0'),
  mkUnit('yd2', '平方码', 'yd²', '0.83612736', '0'),
  mkUnit('acre', '英亩', 'acre', '4046.8564224', '0'),
  mkUnit('ha', '公顷', 'ha', '10000', '0')
];

const VOLUME_UNITS: UnitDef[] = [
  mkUnit('ml', '毫升', 'mL', '0.000001', '0'),
  mkUnit('l', '升', 'L', '0.001', '0'),
  mkUnit('m3', '立方米', 'm³', '1', '0'),
  mkUnit('cm3', '立方厘米', 'cm³', '0.000001', '0'),
  mkUnit('in3', '立方英寸', 'in³', '0.000016387064', '0'),
  mkUnit('ft3', '立方英尺', 'ft³', '0.028316846592', '0'),
  mkUnit('gal', '美制加仑', 'gal', '0.003785411784', '0'),
  mkUnit('qt', '美制夸脱', 'qt', '0.000946352946', '0'),
  mkUnit('pt', '美制品脱', 'pt', '0.000473176473', '0'),
  mkUnit('floz', '液量盎司', 'fl oz', '0.0000295735295625', '0')
];

const MASS_UNITS: UnitDef[] = [
  mkUnit('ug', '微克', 'µg', '0.000000001', '0'),
  mkUnit('mg', '毫克', 'mg', '0.000001', '0'),
  mkUnit('g', '克', 'g', '0.001', '0'),
  mkUnit('kg', '千克', 'kg', '1', '0'),
  mkUnit('t', '公吨', 't', '1000', '0'),
  mkUnit('oz', '盎司', 'oz', '0.028349523125', '0'),
  mkUnit('lb', '磅', 'lb', '0.45359237', '0'),
  mkUnit('st', '英石', 'st', '6.35029318', '0'),
  mkUnit('ton', '短吨', 'ton', '907.18474', '0')
];

const TEMPERATURE_UNITS: UnitDef[] = [
  mkUnit('c', '摄氏度', '°C', '1', '0'),
  mkUnit('f', '华氏度', '°F', F_FACTOR, F_OFFSET),
  mkUnit('k', '开尔文', 'K', '1', '-273.15')
];

const TIME_UNITS: UnitDef[] = [
  mkUnit('ms', '毫秒', 'ms', '0.001', '0'),
  mkUnit('s', '秒', 's', '1', '0'),
  mkUnit('min', '分钟', 'min', '60', '0'),
  mkUnit('h', '小时', 'h', '3600', '0'),
  mkUnit('d', '天', 'd', '86400', '0'),
  mkUnit('wk', '周', 'wk', '604800', '0'),
  mkUnit('yr', '年(365天)', 'yr', '31536000', '0')
];

const SPEED_UNITS: UnitDef[] = [
  mkUnit('mps', '米/秒', 'm/s', '1', '0'),
  mkUnit('kmh', '千米/小时', 'km/h', '0.2777777777777777777777777777777777777777777777777777777777777777777777', '0'),
  mkUnit('mph', '英里/小时', 'mph', '0.44704', '0'),
  mkUnit('fps', '英尺/秒', 'ft/s', '0.3048', '0'),
  mkUnit('kn', '节', 'kn', '0.5144444444444444444444444444444444444444444444444444444444444444444444', '0')
];

const DATA_UNITS: UnitDef[] = [
  mkUnit('bit', '位', 'bit', '0.125', '0'),
  mkUnit('byte', '字节', 'B', '1', '0'),
  mkUnit('kb', 'KB', 'KB', '1000', '0'),
  mkUnit('mb', 'MB', 'MB', '1000000', '0'),
  mkUnit('gb', 'GB', 'GB', '1000000000', '0'),
  mkUnit('tb', 'TB', 'TB', '1000000000000', '0'),
  mkUnit('kib', 'KiB', 'KiB', '1024', '0'),
  mkUnit('mib', 'MiB', 'MiB', '1048576', '0'),
  mkUnit('gib', 'GiB', 'GiB', '1073741824', '0')
];

const ENERGY_UNITS: UnitDef[] = [
  mkUnit('j', '焦耳', 'J', '1', '0'),
  mkUnit('kj', '千焦', 'kJ', '1000', '0'),
  mkUnit('cal', '卡', 'cal', '4.184', '0'),
  mkUnit('kcal', '千卡', 'kcal', '4184', '0'),
  mkUnit('wh', '瓦时', 'Wh', '3600', '0'),
  mkUnit('kwh', '千瓦时', 'kWh', '3600000', '0'),
  mkUnit('ev', '电子伏', 'eV', '0.0000000000000000001602176634', '0'),
  mkUnit('btu', '英热单位', 'BTU', '1055.05585262', '0')
];

const POWER_UNITS: UnitDef[] = [
  mkUnit('w', '瓦', 'W', '1', '0'),
  mkUnit('kw', '千瓦', 'kW', '1000', '0'),
  mkUnit('mw', '兆瓦', 'MW', '1000000', '0'),
  mkUnit('hpm', '马力(公制)', 'hp(M)', '735.49875', '0'),
  mkUnit('hpi', '英制马力', 'hp(I)', '745.69987158227022', '0')
];

const PRESSURE_UNITS: UnitDef[] = [
  mkUnit('pa', '帕', 'Pa', '1', '0'),
  mkUnit('kpa', '千帕', 'kPa', '1000', '0'),
  mkUnit('mpa', '兆帕', 'MPa', '1000000', '0'),
  mkUnit('bar', '巴', 'bar', '100000', '0'),
  mkUnit('mbar', '毫巴', 'mbar', '100', '0'),
  mkUnit('atm', '标准大气压', 'atm', '101325', '0'),
  mkUnit('psi', '磅力/平方英寸', 'psi', '6894.757293168', '0')
];

const ANGLE_UNITS: UnitDef[] = [
  mkUnit('deg', '度', '°', '1', '0'),
  mkUnit('rad', '弧度', 'rad', '57.29577951308232087679815481410517', '0'),
  mkUnit('grad', '百分度', 'grad', '0.9', '0')
];

/** 顺序即 UI 显示顺序。 */
const CATEGORIES: UnitCategory[] = [
  mkCat('length', '长度', LENGTH_UNITS),
  mkCat('area', '面积', AREA_UNITS),
  mkCat('volume', '体积', VOLUME_UNITS),
  mkCat('mass', '质量', MASS_UNITS),
  mkCat('temperature', '温度', TEMPERATURE_UNITS),
  mkCat('time', '时间', TIME_UNITS),
  mkCat('speed', '速度', SPEED_UNITS),
  mkCat('data', '数据', DATA_UNITS),
  mkCat('energy', '能量', ENERGY_UNITS),
  mkCat('power', '功率', POWER_UNITS),
  mkCat('pressure', '压力', PRESSURE_UNITS),
  mkCat('angle', '角度', ANGLE_UNITS)
];

function findUnit(cat: UnitCategory, unitId: string): UnitDef | null {
  const list: UnitDef[] = cat.units;
  for (let i = 0; i < list.length; i++) {
    if (list[i].id === unitId) {
      return list[i];
    }
  }
  return null;
}

/**
 * 输入校验：允许可选正负号、数字、最多一个小数点，且至少要有一位数字。
 * ''、'-'、'.'、'-.'、'1.2.3'、'1e5'、'abc' 等一律非法。
 */
function isValidDecimalText(text: string): boolean {
  const t: string = text.trim();
  if (t.length === 0) {
    return false;
  }
  let i: number = 0;
  const first: string = t.charAt(0);
  if (first === '-' || first === '+') {
    i = 1;
  }
  let digits: number = 0;
  let dots: number = 0;
  while (i < t.length) {
    const code: number = t.charCodeAt(i);
    if (code >= 48 && code <= 57) {
      digits = digits + 1;
    } else if (code === 46) {
      dots = dots + 1;
      if (dots > 1) {
        return false;
      }
    } else {
      return false;
    }
    i = i + 1;
  }
  return digits > 0;
}

/**
 * 单位换算引擎。
 */
export class UnitConverter {
  /** 全部类别，顺序即 UI 顺序。 */
  static categories(): UnitCategory[] {
    return CATEGORIES;
  }

  /** 按 id 找类别，未找到返回 null。 */
  static findCategory(id: string): UnitCategory | null {
    for (let i = 0; i < CATEGORIES.length; i++) {
      if (CATEGORIES[i].id === id) {
        return CATEGORIES[i];
      }
    }
    return null;
  }

  /**
   * 换算：valueText 为十进制字符串，fromId/toId 必须属于 categoryId。
   * 成功返回 40 位有效数字、无多余尾零的十进制字符串；失败（非法输入 /
   * 未知类别 / 未知单位 / 单位不属于该类别）返回 ''。
   */
  static convert(valueText: string, fromId: string, toId: string, categoryId: string): string {
    if (!isValidDecimalText(valueText)) {
      return '';
    }
    const cat: UnitCategory | null = UnitConverter.findCategory(categoryId);
    if (cat === null) {
      return '';
    }
    const from: UnitDef | null = findUnit(cat, fromId);
    const to: UnitDef | null = findUnit(cat, toId);
    if (from === null || to === null) {
      return '';
    }
    const factorTo: Dec = Dec.parse(to.factor);
    if (factorTo.isZero()) {
      return '';
    }
    const value: Dec = Dec.parse(valueText.trim());
    const base: Dec = decAdd(decMul(value, Dec.parse(from.factor)), Dec.parse(from.offset), CONV_ALIGN);
    const moved: Dec = decSub(base, Dec.parse(to.offset), CONV_ALIGN);
    const result: Dec = decRound(decDiv(moved, factorTo, CONV_WORK), CONV_OUT);
    return result.toPlainString();
  }
}
