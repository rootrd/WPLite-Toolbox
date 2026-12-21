/**
 * Units.ets (UnitConverter) 单元测试 / regression suite —— 共 183 条断言。
 *
 * 运行方式（Node >= 22，原生 TS 类型擦除；本目录下已有 Dec.ts，缺的是 Units.ts）：
 *   $c = '..\\..\\entry\\src\\main\\ets\\core'
 *   (Get-Content "$c\\Units.ets" -Raw -Encoding utf8) -replace "'./Dec'","'./Dec.ts'" |
 *     Set-Content Units.ts -Encoding utf8      # 必须先 -Encoding utf8，否则中文乱码
 *   node units_test.ts
 *
 * 断言失败会打印实际/期望，末尾打印 pass=N fail=M，有 fail 时 process.exit(1)。
 */
import { UnitConverter } from './Units.ts';
import { Dec, decSub } from './Dec.ts';

let pass = 0;
let fail = 0;

function convert(v: string, f: string, t: string, c: string): string {
  return UnitConverter.convert(v, f, t, c);
}

function eq(name: string, got: string, expect: string): void {
  if (got === expect) {
    pass++;
  } else {
    fail++;
    console.log('FAIL ' + name + ' got=[' + got + '] expect=[' + expect + ']');
  }
}

function empty(name: string, got: string): void {
  if (got === '') {
    pass++;
  } else {
    fail++;
    console.log('FAIL ' + name + ' expected empty string, got=[' + got + ']');
  }
}

function close(name: string, got: string, expect: string, tol: string): void {
  if (got === '') {
    fail++;
    console.log('FAIL ' + name + ' got empty, expect~[' + expect + ']');
    return;
  }
  const diff = decSub(Dec.parse(got), Dec.parse(expect), 80).abs();
  const lim = Dec.parse(tol);
  if (diff.cmp(lim) <= 0) {
    pass++;
  } else {
    fail++;
    console.log('FAIL ' + name + ' got=[' + got + '] expect~[' + expect + '] tol=' + tol + ' diff=[' + diff.toPlainString() + ']');
  }
}

function rt(name: string, value: string, from: string, to: string, cat: string): void {
  const mid = convert(value, from, to, cat);
  const back = convert(mid, to, from, cat);
  if (mid !== '' && back === value) {
    pass++;
  } else {
    fail++;
    console.log('FAIL rt ' + name + ' value=[' + value + '] mid=[' + mid + '] back=[' + back + ']');
  }
}

// ---------------------------------------------------------------- 结构
function structureProblems(): string {
  const problems: string[] = [];
  const cats = UnitConverter.categories();
  if (cats.length !== 12) {
    problems.push('category count ' + cats.length);
  }
  const ids: string[] = [];
  for (let i = 0; i < cats.length; i++) {
    ids.push(cats[i].id);
  }
  const order = 'length,area,volume,mass,temperature,time,speed,data,energy,power,pressure,angle';
  if (ids.join(',') !== order) {
    problems.push('category order ' + ids.join(','));
  }
  for (let i = 0; i < cats.length; i++) {
    const c = cats[i];
    if (c.name === '') {
      problems.push('empty category name ' + c.id);
    }
    if (c.units.length < 3) {
      problems.push('too few units ' + c.id);
    }
    let base = 0;
    const seen: string[] = [];
    for (let j = 0; j < c.units.length; j++) {
      const u = c.units[j];
      if (u.id === '' || u.name === '' || u.symbol === '') {
        problems.push('empty field ' + c.id + '/' + u.id);
      }
      if (seen.indexOf(u.id) >= 0) {
        problems.push('duplicate unit id ' + c.id + '/' + u.id);
      }
      seen.push(u.id);
      if (Dec.parse(u.factor).sign() <= 0) {
        problems.push('non positive factor ' + c.id + '/' + u.id);
      }
      if (u.offset === '') {
        problems.push('empty offset ' + c.id + '/' + u.id);
      }
      if (u.factor === '1' && u.offset === '0') {
        base++;
      }
    }
    if (base === 0) {
      problems.push('no base unit ' + c.id);
    }
  }
  return problems.join('; ');
}

eq('structure', structureProblems(), '');

// 每个单位 <-> 基准单位 往返（中转值可能是循环小数，允许 1e-38 的尾数误差）
function unitRoundTripProblems(): string {
  const cats = UnitConverter.categories();
  const problems: string[] = [];
  const tol = Dec.parse('1e-38');
  for (let i = 0; i < cats.length; i++) {
    const c = cats[i];
    let baseId = '';
    for (let j = 0; j < c.units.length; j++) {
      if (c.units[j].factor === '1' && c.units[j].offset === '0') {
        baseId = c.units[j].id;
        break;
      }
    }
    for (let j = 0; j < c.units.length; j++) {
      const mid = convert('1', c.units[j].id, baseId, c.id);
      const back = convert(mid, baseId, c.units[j].id, c.id);
      if (back === '') {
        problems.push('empty ' + c.id + '/' + c.units[j].id);
        continue;
      }
      const diff = decSub(Dec.parse(back), Dec.one(), 80).abs();
      if (diff.cmp(tol) > 0) {
        problems.push(c.id + '/' + c.units[j].id + '=' + back);
      }
    }
  }
  return problems.join('; ');
}

eq('unit_roundtrip', unitRoundTripProblems(), '');

// ---------------------------------------------------------------- 长度
eq('len_m_cm', convert('1', 'm', 'cm', 'length'), '100');
eq('len_m_mm', convert('1', 'm', 'mm', 'length'), '1000');
eq('len_m_km', convert('1', 'm', 'km', 'length'), '0.001');
eq('len_km_m', convert('1', 'km', 'm', 'length'), '1000');
eq('len_m_in', convert('1', 'm', 'in', 'length'), '39.37007874015748031496062992125984251969');
const specInch = '39.37007874015748031496062992125984';
eq('len_m_in_spec_prefix', convert('1', 'm', 'in', 'length').substring(0, specInch.length), specInch);
eq('len_mi_km', convert('1', 'mi', 'km', 'length'), '1.609344');
eq('len_nmi_km', convert('1', 'nmi', 'km', 'length'), '1.852');
eq('len_in_m', convert('1', 'in', 'm', 'length'), '0.0254');
eq('len_ft_in', convert('1', 'ft', 'in', 'length'), '12');
eq('len_yd_ft', convert('1', 'yd', 'ft', 'length'), '3');
eq('len_mi_ft', convert('1', 'mi', 'ft', 'length'), '5280');
eq('len_mi_yd', convert('1', 'mi', 'yd', 'length'), '1760');
rt('rt_len_m_cm', '1', 'm', 'cm', 'length');
rt('rt_len_mi_km', '1', 'mi', 'km', 'length');
rt('rt_len_in_m', '2.5', 'in', 'm', 'length');
rt('rt_len_nmi_m', '3', 'nmi', 'm', 'length');
rt('rt_len_ft_mm', '1', 'ft', 'mm', 'length');

// ---------------------------------------------------------------- 面积
eq('area_m2_cm2', convert('1', 'm2', 'cm2', 'area'), '10000');
eq('area_m2_mm2', convert('1', 'm2', 'mm2', 'area'), '1000000');
eq('area_km2_m2', convert('1', 'km2', 'm2', 'area'), '1000000');
eq('area_ha_m2', convert('1', 'ha', 'm2', 'area'), '10000');
eq('area_acre_ft2', convert('1', 'acre', 'ft2', 'area'), '43560');
eq('area_acre_yd2', convert('1', 'acre', 'yd2', 'area'), '4840');
eq('area_yd2_ft2', convert('1', 'yd2', 'ft2', 'area'), '9');
rt('rt_area_acre_ft2', '1', 'acre', 'ft2', 'area');
rt('rt_area_ha_m2', '2.5', 'ha', 'm2', 'area');
rt('rt_area_km2_m2', '1', 'km2', 'm2', 'area');

// ---------------------------------------------------------------- 体积
eq('vol_l_ml', convert('1', 'l', 'ml', 'volume'), '1000');
eq('vol_m3_l', convert('1', 'm3', 'l', 'volume'), '1000');
eq('vol_gal_qt', convert('1', 'gal', 'qt', 'volume'), '4');
eq('vol_gal_pt', convert('1', 'gal', 'pt', 'volume'), '8');
eq('vol_gal_floz', convert('1', 'gal', 'floz', 'volume'), '128');
eq('vol_ft3_in3', convert('1', 'ft3', 'in3', 'volume'), '1728');
eq('vol_qt_pt', convert('1', 'qt', 'pt', 'volume'), '2');
eq('vol_pt_floz', convert('1', 'pt', 'floz', 'volume'), '16');
eq('vol_m3_cm3', convert('1', 'm3', 'cm3', 'volume'), '1000000');
rt('rt_vol_gal_qt', '1', 'gal', 'qt', 'volume');
rt('rt_vol_l_ml', '3.75', 'l', 'ml', 'volume');
rt('rt_vol_ft3_in3', '1', 'ft3', 'in3', 'volume');

// ---------------------------------------------------------------- 质量
eq('mass_kg_g', convert('1', 'kg', 'g', 'mass'), '1000');
eq('mass_lb_oz', convert('1', 'lb', 'oz', 'mass'), '16');
eq('mass_st_lb', convert('1', 'st', 'lb', 'mass'), '14');
eq('mass_t_kg', convert('1', 't', 'kg', 'mass'), '1000');
eq('mass_lb_g', convert('1', 'lb', 'g', 'mass'), '453.59237');
eq('mass_oz_g', convert('1', 'oz', 'g', 'mass'), '28.349523125');
// 任务书给的 2.2046226218487758072297384097341 从第 25 位起与精确值不符；
// 精确值 1/0.45359237 = 2.204622621848775807229738013450270338542070273...
// （用大整数长除法核对），这里断言精确值 + 前 24 位前缀。
eq('mass_kg_lb', convert('1', 'kg', 'lb', 'mass'), '2.204622621848775807229738013450270338542');
eq('mass_kg_lb_prefix', convert('1', 'kg', 'lb', 'mass').substring(0, 26), '2.204622621848775807229738');
rt('rt_mass_kg_g', '2.5', 'kg', 'g', 'mass');
rt('rt_mass_lb_oz', '1', 'lb', 'oz', 'mass');
rt('rt_mass_st_lb', '1', 'st', 'lb', 'mass');
rt('rt_mass_t_kg', '7', 't', 'kg', 'mass');

// ---------------------------------------------------------------- 温度
eq('temp_0c_f', convert('0', 'c', 'f', 'temperature'), '32');
eq('temp_100c_f', convert('100', 'c', 'f', 'temperature'), '212');
eq('temp_-40c_f', convert('-40', 'c', 'f', 'temperature'), '-40');
eq('temp_32f_c', convert('32', 'f', 'c', 'temperature'), '0');
eq('temp_212f_c', convert('212', 'f', 'c', 'temperature'), '100');
eq('temp_0f_c', convert('0', 'f', 'c', 'temperature'), '-17.77777777777777777777777777777777777778');
eq('temp_0k_c', convert('0', 'k', 'c', 'temperature'), '-273.15');
eq('temp_273_15k_c', convert('273.15', 'k', 'c', 'temperature'), '0');
eq('temp_0c_k', convert('0', 'c', 'k', 'temperature'), '273.15');
eq('temp_100c_k', convert('100', 'c', 'k', 'temperature'), '373.15');
eq('temp_37c_f', convert('37', 'c', 'f', 'temperature'), '98.6');
eq('temp_98_6f_c', convert('98.6', 'f', 'c', 'temperature'), '37');
eq('temp_-5c_f', convert('-5', 'c', 'f', 'temperature'), '23');
eq('temp_300k_f', convert('300', 'k', 'f', 'temperature'), '80.33');
eq('temp_32f_k', convert('32', 'f', 'k', 'temperature'), '273.15');
rt('rt_temp_c_f', '37', 'c', 'f', 'temperature');
rt('rt_temp_f_c', '98.6', 'f', 'c', 'temperature');
rt('rt_temp_c_k', '36.6', 'c', 'k', 'temperature');
rt('rt_temp_k_c', '300', 'k', 'c', 'temperature');
rt('rt_temp_f_k', '451', 'f', 'k', 'temperature');

// ---------------------------------------------------------------- 时间
eq('time_min_s', convert('1', 'min', 's', 'time'), '60');
eq('time_h_s', convert('1', 'h', 's', 'time'), '3600');
eq('time_h_min', convert('1', 'h', 'min', 'time'), '60');
eq('time_d_h', convert('1', 'd', 'h', 'time'), '24');
eq('time_d_min', convert('1', 'd', 'min', 'time'), '1440');
eq('time_wk_d', convert('1', 'wk', 'd', 'time'), '7');
eq('time_wk_h', convert('1', 'wk', 'h', 'time'), '168');
eq('time_yr_d', convert('1', 'yr', 'd', 'time'), '365');
eq('time_ms_s', convert('1000', 'ms', 's', 'time'), '1');
rt('rt_time_h_min', '1', 'h', 'min', 'time');
rt('rt_time_yr_d', '1', 'yr', 'd', 'time');
rt('rt_time_s_ms', '2.5', 's', 'ms', 'time');

// ---------------------------------------------------------------- 速度
eq('speed_mps_kmh', convert('1', 'mps', 'kmh', 'speed'), '3.6');
eq('speed_kn_kmh', convert('1', 'kn', 'kmh', 'speed'), '1.852');
eq('speed_mph_mps', convert('1', 'mph', 'mps', 'speed'), '0.44704');
eq('speed_fps_mps', convert('1', 'fps', 'mps', 'speed'), '0.3048');
eq('speed_kmh_mps', convert('1', 'kmh', 'mps', 'speed'), '0.2777777777777777777777777777777777777778');
eq('speed_100kmh_mps', convert('100', 'kmh', 'mps', 'speed'), '27.77777777777777777777777777777777777778');
eq('speed_60mph_kmh', convert('60', 'mph', 'kmh', 'speed'), '96.56064');
rt('rt_speed_mps_fps', '1', 'mps', 'fps', 'speed');
rt('rt_speed_kn_kmh', '1', 'kn', 'kmh', 'speed');
rt('rt_speed_mph_mps', '60', 'mph', 'mps', 'speed');

// ---------------------------------------------------------------- 数据
eq('data_gb_byte', convert('1', 'gb', 'byte', 'data'), '1000000000');
eq('data_gib_byte', convert('1', 'gib', 'byte', 'data'), '1073741824');
eq('data_gb_gib', convert('1', 'gb', 'gib', 'data'), '0.931322574615478515625');
eq('data_gib_mb', convert('1', 'gib', 'mb', 'data'), '1073.741824');
eq('data_byte_bit', convert('1', 'byte', 'bit', 'data'), '8');
eq('data_bit_byte', convert('1', 'bit', 'byte', 'data'), '0.125');
eq('data_tb_gb', convert('1', 'tb', 'gb', 'data'), '1000');
eq('data_kib_byte', convert('1', 'kib', 'byte', 'data'), '1024');
eq('data_kib_kb', convert('1', 'kib', 'kb', 'data'), '1.024');
eq('data_mib_kib', convert('1', 'mib', 'kib', 'data'), '1024');
eq('data_kb_gib', convert('1', 'kb', 'gib', 'data'), '0.000000931322574615478515625');
rt('rt_data_tb_gb', '2.5', 'tb', 'gb', 'data');
rt('rt_data_gib_mib', '1', 'gib', 'mib', 'data');
rt('rt_data_gb_mb', '1', 'gb', 'mb', 'data');

// ---------------------------------------------------------------- 能量
eq('energy_kj_j', convert('1', 'kj', 'j', 'energy'), '1000');
eq('energy_cal_j', convert('1', 'cal', 'j', 'energy'), '4.184');
eq('energy_kcal_j', convert('1', 'kcal', 'j', 'energy'), '4184');
eq('energy_kcal_cal', convert('1', 'kcal', 'cal', 'energy'), '1000');
eq('energy_kwh_j', convert('1', 'kwh', 'j', 'energy'), '3600000');
eq('energy_kwh_wh', convert('1', 'kwh', 'wh', 'energy'), '1000');
eq('energy_ev_j', convert('1', 'ev', 'j', 'energy'), '0.0000000000000000001602176634');
eq('energy_btu_j', convert('1', 'btu', 'j', 'energy'), '1055.05585262');
rt('rt_energy_kwh_j', '1', 'kwh', 'j', 'energy');
rt('rt_energy_kcal_j', '1', 'kcal', 'j', 'energy');
rt('rt_energy_cal_j', '1', 'cal', 'j', 'energy');

// ---------------------------------------------------------------- 功率
eq('power_kw_w', convert('1', 'kw', 'w', 'power'), '1000');
eq('power_mw_w', convert('1', 'mw', 'w', 'power'), '1000000');
eq('power_hpi_w', convert('1', 'hpi', 'w', 'power'), '745.69987158227022');
eq('power_hpm_w', convert('1', 'hpm', 'w', 'power'), '735.49875');
close('power_hpi_kw', convert('1', 'hpi', 'kw', 'power'), '0.74569987158227022', '1e-38');
rt('rt_power_w_kw', '1', 'w', 'kw', 'power');
rt('rt_power_hpi_w', '1', 'hpi', 'w', 'power');
rt('rt_power_hpm_w', '2', 'hpm', 'w', 'power');

// ---------------------------------------------------------------- 压力
eq('press_bar_kpa', convert('1', 'bar', 'kpa', 'pressure'), '100');
eq('press_mpa_bar', convert('1', 'mpa', 'bar', 'pressure'), '10');
eq('press_atm_pa', convert('1', 'atm', 'pa', 'pressure'), '101325');
eq('press_atm_kpa', convert('1', 'atm', 'kpa', 'pressure'), '101.325');
eq('press_mbar_pa', convert('1', 'mbar', 'pa', 'pressure'), '100');
eq('press_psi_pa', convert('1', 'psi', 'pa', 'pressure'), '6894.757293168');
rt('rt_press_kpa_pa', '1', 'kpa', 'pa', 'pressure');
rt('rt_press_atm_kpa', '1', 'atm', 'kpa', 'pressure');
rt('rt_press_bar_mpa', '1', 'bar', 'mpa', 'pressure');

// ---------------------------------------------------------------- 角度
eq('angle_180deg_grad', convert('180', 'deg', 'grad', 'angle'), '200');
eq('angle_90deg_grad', convert('90', 'deg', 'grad', 'angle'), '100');
eq('angle_360deg_grad', convert('360', 'deg', 'grad', 'angle'), '400');
eq('angle_1grad_deg', convert('1', 'grad', 'deg', 'angle'), '0.9');
eq('angle_1rad_deg', convert('1', 'rad', 'deg', 'angle'), '57.29577951308232087679815481410517');
close('angle_90deg_rad', convert('90', 'deg', 'rad', 'angle'), '1.570796326794896619231321691639751442099', '1e-33');
rt('rt_angle_grad_deg', '0.9', 'grad', 'deg', 'angle');
rt('rt_angle_deg_grad', '90', 'deg', 'grad', 'angle');
rt('rt_angle_rad_deg', '1', 'rad', 'deg', 'angle');

// ---------------------------------------------------------------- 输出格式
eq('fmt_no_trailing_zeros', convert('2.50', 'm', 'm', 'length'), '2.5');
eq('fmt_zero', convert('0', 'm', 'cm', 'length'), '0');
eq('fmt_neg_zero', convert('-0', 'm', 'cm', 'length'), '0');
eq('fmt_small', convert('1', 'ev', 'j', 'energy'), '0.0000000000000000001602176634');
eq('fmt_big_plain', convert('1', 'tb', 'bit', 'data'), '8000000000000');
eq('fmt_space_padded', convert('  12  ', 'm', 'cm', 'length'), '1200');
eq('fmt_plus_sign', convert('+5', 'm', 'cm', 'length'), '500');
eq('fmt_leading_dot', convert('.5', 'm', 'cm', 'length'), '50');
eq('fmt_trailing_dot', convert('1.', 'm', 'cm', 'length'), '100');
eq('fmt_same_unit', convert('1.500', 'm', 'm', 'length'), '1.5');
eq('fmt_negative', convert('-2.5', 'h', 'min', 'time'), '-150');
eq('fmt_no_grouping', convert('1234.5', 'm', 'cm', 'length'), '123450');

// ---------------------------------------------------------------- 非法输入
empty('inv_empty', convert('', 'm', 'cm', 'length'));
empty('inv_spaces', convert('   ', 'm', 'cm', 'length'));
empty('inv_minus', convert('-', 'm', 'cm', 'length'));
empty('inv_plus', convert('+', 'm', 'cm', 'length'));
empty('inv_dot', convert('.', 'm', 'cm', 'length'));
empty('inv_dash_dot', convert('-.', 'm', 'cm', 'length'));
empty('inv_two_dots', convert('1.2.3', 'm', 'cm', 'length'));
empty('inv_alpha', convert('abc', 'm', 'cm', 'length'));
empty('inv_exponent', convert('1e5', 'm', 'cm', 'length'));
empty('inv_hex', convert('0x10', 'm', 'cm', 'length'));
empty('inv_nan', convert('NaN', 'm', 'cm', 'length'));
empty('inv_inf', convert('Infinity', 'm', 'cm', 'length'));
empty('inv_comma', convert('1,5', 'm', 'cm', 'length'));
empty('inv_unknown_category', convert('1', 'm', 'cm', 'bogus'));
empty('inv_empty_category', convert('1', 'm', 'cm', ''));
empty('inv_unknown_from', convert('1', 'bogus', 'cm', 'length'));
empty('inv_unknown_to', convert('1', 'm', 'bogus', 'length'));
empty('inv_cross_category', convert('1', 'm', 'kg', 'length'));
empty('inv_cross_temp', convert('1', 'c', 'm', 'temperature'));

// ---------------------------------------------------------------- 查找 API
eq('find_category_temp', UnitConverter.findCategory('temperature') === null ? 'null' : String(UnitConverter.findCategory('temperature').units.length), '3');
eq('find_category_none', UnitConverter.findCategory('nope') === null ? 'null' : 'found', 'null');
eq('find_category_empty', UnitConverter.findCategory('') === null ? 'null' : 'found', 'null');
eq('categories_count', String(UnitConverter.categories().length), '12');
eq('categories_shared_ref', UnitConverter.categories() === UnitConverter.categories() ? 'same' : 'diff', 'same');

console.log('pass=' + pass + ' fail=' + fail);
if (fail > 0) {
  process.exit(1);
}
