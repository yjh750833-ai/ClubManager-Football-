import { hapTasks } from '@ohos/hvigor-ohos-plugin';
import * as fs from 'fs';
import * as path from 'path';

// Auto-sync the single-source compiled game bundle from Android assets into HarmonyOS rawfile before build
try {
  const srcHtml = path.resolve(__dirname, '../../app/src/main/assets/index.html');
  const rawDir = path.resolve(__dirname, 'src/main/resources/rawfile');
  const dstHtml = path.join(rawDir, 'index.html');
  if (fs.existsSync(srcHtml)) {
    fs.mkdirSync(rawDir, { recursive: true });
    fs.copyFileSync(srcHtml, dstHtml);
  }
} catch (_) {
  // Ignore if building outside mono-repo layout
}

export default {
  system: hapTasks,
  plugins: []
}
