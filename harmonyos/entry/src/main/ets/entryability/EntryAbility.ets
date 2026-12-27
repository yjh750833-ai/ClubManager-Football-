import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) return;
      try {
        const win = windowStage.getMainWindowSync();
        win.setPreferredOrientation(window.Orientation.AUTO_ROTATION_LANDSCAPE);
        win.setWindowLayoutFullScreen(true);
        win.setWindowSystemBarEnable([]);
        win.setWindowBackgroundColor('#050814');
      } catch (_) {
        // Fallback safely if window property unsupported on emulator
      }
    });
  }
}
