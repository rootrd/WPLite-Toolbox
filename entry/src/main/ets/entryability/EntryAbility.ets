import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x5202;
const TAG = 'MsCalc';

export default class EntryAbility extends UIAbility {
  private applyTheme(): void {
    const isDark: boolean = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate<boolean>('isDark', isDark);
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.applyTheme();
    hilog.info(DOMAIN, TAG, 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'Ability onDestroy');
  }

  private applyWindow(win: window.Window): void {
    win.setWindowLayoutFullScreen(true).then(() => {
      const props: window.SystemBarProperties = {
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: '#999999',
        navigationBarContentColor: '#999999'
      };
      win.setWindowSystemBarProperties(props).catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'bar props failed %{public}s', JSON.stringify(e));
      });
      // 全局隐藏系统状态栏：所有页面顶部统一用自绘的 WP10 WpStatusBar
      win.setWindowSystemBarEnable(['navigation']).catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'hide status bar failed %{public}s', JSON.stringify(e));
      });
      AppStorage.setOrCreate<number>('topInsetPx', 0);
      const nav: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      AppStorage.setOrCreate<number>('botInsetPx', nav.bottomRect.height);
      hilog.info(DOMAIN, TAG, 'fullscreen ok bottom=%{public}d', nav.bottomRect.height);
    }).catch((e: Error) => {
      hilog.error(DOMAIN, TAG, 'fullscreen failed %{public}s', JSON.stringify(e));
    });
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Start', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      const win: window.Window = windowStage.getMainWindowSync();
      this.applyWindow(win);
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    this.applyTheme();
  }

  onBackground(): void {
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    if (newConfig.colorMode !== undefined) {
      AppStorage.setOrCreate<boolean>('isDark', newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    }
  }
}
