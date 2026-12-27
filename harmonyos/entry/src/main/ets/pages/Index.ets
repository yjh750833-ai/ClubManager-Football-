import { webview } from '@kit.ArkWeb';
import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';

class ClubManagerHarmonyBridge {
  private controller: webview.WebviewController;
  private ctx: common.UIAbilityContext;

  constructor(controller: webview.WebviewController, ctx: common.UIAbilityContext) {
    this.controller = controller;
    this.ctx = ctx;
  }

  private getOtaPath(): string {
    const dir = `${this.ctx.filesDir}/ota`;
    if (!fs.accessSync(dir)) {
      fs.mkdirSync(dir);
    }
    return `${dir}/index.html`;
  }

  isNativeApp(): boolean {
    return true;
  }

  isUsingOta(): boolean {
    try {
      const p = this.getOtaPath();
      return fs.accessSync(p) && fs.statSync(p).size > 100000;
    } catch (_) {
      return false;
    }
  }

  exportSaveFile(filename: string, jsonContent: string): void {
    try {
      const safeName = (filename || 'club_manager_save.json').replace(/[^a-zA-Z0-9._-]/g, '_');
      const outPath = `${this.ctx.filesDir}/${safeName}`;
      const f = fs.openSync(outPath, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      fs.writeSync(f.fd, jsonContent || '{}');
      fs.closeSync(f);
      this.controller.runJavaScript('window.__onNativeExportDone && window.__onNativeExportDone(true)');
    } catch (_) {
      this.controller.runJavaScript('window.__onNativeExportDone && window.__onNativeExportDone(false)');
    }
  }

  applyOtaUpdate(htmlUrl: string): void {
    const client = http.createHttp();
    client.request(htmlUrl, {
      method: http.RequestMethod.GET,
      header: { 'Cache-Control': 'no-cache' },
      connectTimeout: 15000,
      readTimeout: 30000
    }).then((resp) => {
      if (resp.responseCode !== 200 || typeof resp.result !== 'string' || resp.result.length < 100000 || !resp.result.includes('<!DOCTYPE html>')) {
        this.notifyOta(false, `HTTP ${resp.responseCode}`);
        return;
      }
      const p = this.getOtaPath();
      const f = fs.openSync(p, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
      fs.writeSync(f.fd, resp.result);
      fs.closeSync(f);
      this.notifyOta(true, 'OK');
    }).catch((err: Error) => {
      this.notifyOta(false, err?.message || 'Network error');
    }).finally(() => {
      client.destroy();
    });
  }

  resetOtaUpdate(): void {
    try {
      const p = this.getOtaPath();
      if (fs.accessSync(p)) fs.unlinkSync(p);
    } catch (_) {}
    this.controller.loadUrl($rawfile('index.html'));
  }

  reloadOtaApp(): void {
    if (this.isUsingOta()) {
      this.controller.loadUrl(`file://${this.getOtaPath()}`);
    } else {
      this.controller.loadUrl($rawfile('index.html'));
    }
  }

  private notifyOta(ok: boolean, msg: string): void {
    const safe = msg.replace(/'/g, "\\'").replace(/\n/g, ' ');
    this.controller.runJavaScript(`window.__onOtaUpdateResult && window.__onOtaUpdateResult(${ok}, '${safe}')`);
  }
}

@Entry
@Component
struct Index {
  private controller: webview.WebviewController = new webview.WebviewController();
  private ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private bridge: ClubManagerHarmonyBridge = new ClubManagerHarmonyBridge(this.controller, this.ctx);

  private getEntrySrc(): string | Resource {
    if (this.bridge.isUsingOta()) {
      return `file://${this.ctx.filesDir}/ota/index.html`;
    }
    return $rawfile('index.html');
  }

  build() {
    Column() {
      Web({ src: this.getEntrySrc(), controller: this.controller })
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .databaseAccess(true)
        .fileAccess(true)
        .mixedMode(MixedMode.All)
        .zoomAccess(false)
        .textZoomRatio(100)
        .mediaPlayGestureAccess(false)
        .backgroundColor('#050814')
        .javaScriptProxy({
          object: this.bridge,
          name: 'ClubManagerNative',
          methodList: ['isNativeApp', 'isUsingOta', 'exportSaveFile', 'applyOtaUpdate', 'resetOtaUpdate', 'reloadOtaApp'],
          controller: this.controller
        })
        .width('100%')
        .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#050814')
  }
}
