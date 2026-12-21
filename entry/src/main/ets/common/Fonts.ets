import { font } from '@kit.ArkUI';

// Segoe UI 字体族常量（字体文件随包放在 rawfile/fonts，由 Index.aboutToAppear 注册）
// 与 Windows 计算器保持一致：正文 Segoe UI，标题 Semibold，显示数字 Semilight，符号回退 Segoe UI Symbol
export const UI_FONT: string = 'SegoeUI,SegoeUISymbol';
export const MDL2_FONT: string = 'SegoeMDL2';
export const UI_FONT_SEMIBOLD: string = 'SegoeUI-Semibold,SegoeUISymbol';
export const UI_FONT_SEMILIGHT: string = 'SegoeUI-Semilight,SegoeUISymbol';

export function registerCalcFonts(): void {
  font.registerFont({ familyName: 'SegoeUI', familySrc: $rawfile('fonts/segoeui.ttf') });
  font.registerFont({ familyName: 'SegoeUI-Semibold', familySrc: $rawfile('fonts/seguisb.ttf') });
  font.registerFont({ familyName: 'SegoeUI-Semilight', familySrc: $rawfile('fonts/seguisli.ttf') });
  font.registerFont({ familyName: 'SegoeUISymbol', familySrc: $rawfile('fonts/seguisym.ttf') });
  font.registerFont({ familyName: 'SegoeMDL2', familySrc: $rawfile('fonts/segmdl2.ttf') });
}
