package com.clubmanager.football;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.view.View;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import androidx.appcompat.app.AppCompatActivity;

import java.io.BufferedInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

public class MainActivity extends AppCompatActivity {
    private static final int FILE_CHOOSER_REQ = 1001;
    private static final int SAVE_EXPORT_REQ = 1002;

    private WebView webView;
    private ValueCallback<Uri[]> filePathCallback;
    private String pendingExportJson = null;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);

        // Edge-to-edge immersive landscape experience
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowManager.LayoutParams lp = getWindow().getAttributes();
            lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(lp);
        }
        applyImmersiveUi();

        webView = new WebView(this);
        webView.setOverScrollMode(View.OVER_SCROLL_NEVER);
        WebSettings ws = webView.getSettings();
        ws.setJavaScriptEnabled(true);
        ws.setDomStorageEnabled(true);
        ws.setDatabaseEnabled(true);
        ws.setAllowFileAccess(true);
        ws.setAllowContentAccess(true);
        ws.setAllowFileAccessFromFileURLs(true);
        ws.setAllowUniversalAccessFromFileURLs(true);
        ws.setUseWideViewPort(true);
        ws.setLoadWithOverviewMode(true);
        ws.setTextZoom(100);
        ws.setDefaultFontSize(16);
        ws.setMinimumFontSize(1);
        ws.setSupportZoom(false);
        ws.setBuiltInZoomControls(false);
        ws.setDisplayZoomControls(false);
        ws.setMediaPlaybackRequiresUserGesture(false);
        ws.setCacheMode(WebSettings.LOAD_NO_CACHE);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            ws.setMixedContentMode(WebSettings.MIXED_CONTENT_ALWAYS_ALLOW);
        }

        webView.addJavascriptInterface(new ClubManagerBridge(), "ClubManagerNative");

        webView.setWebViewClient(new WebViewClient());
        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onShowFileChooser(WebView webView, ValueCallback<Uri[]> filePathCallback, FileChooserParams fileChooserParams) {
                if (MainActivity.this.filePathCallback != null) {
                    MainActivity.this.filePathCallback.onReceiveValue(null);
                }
                MainActivity.this.filePathCallback = filePathCallback;
                Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("*/*");
                startActivityForResult(Intent.createChooser(intent, "选择存档文件 (.json)"), FILE_CHOOSER_REQ);
                return true;
            }
        });

        webView.setBackgroundColor(0xFF050814);
        setContentView(webView);
        loadGameEntry();
    }

    private void applyImmersiveUi() {
        getWindow().getDecorView().setSystemUiVisibility(
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                        | View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                        | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                        | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                        | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                        | View.SYSTEM_UI_FLAG_FULLSCREEN);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) applyImmersiveUi();
    }

    private File getOtaIndexFile() {
        File dir = new File(getFilesDir(), "ota");
        if (!dir.exists()) dir.mkdirs();
        return new File(dir, "index.html");
    }

    private long getInstalledVersionCode() {
        try {
            android.content.pm.PackageInfo pi = getPackageManager().getPackageInfo(getPackageName(), 0);
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                return pi.getLongVersionCode();
            }
            return pi.versionCode;
        } catch (Exception e) {
            return 0;
        }
    }

    private long readOtaVersionCode(File ota) {
        if (ota == null || !ota.exists()) return -1;
        try (java.io.BufferedReader br = new java.io.BufferedReader(
                new java.io.InputStreamReader(new java.io.FileInputStream(ota), StandardCharsets.UTF_8))) {
            String line;
            while ((line = br.readLine()) != null) {
                int idx = line.indexOf("APP_VERSION_CODE");
                if (idx >= 0) {
                    int eq = line.indexOf('=', idx);
                    if (eq >= 0) {
                        String tail = line.substring(eq + 1).replaceAll("[^0-9]", "");
                        if (!tail.isEmpty()) return Long.parseLong(tail);
                    }
                }
            }
        } catch (Exception ignored) {
        }
        return 0;
    }

    private void loadGameEntry() {
        long apkVer = getInstalledVersionCode();
        android.content.SharedPreferences prefs = getSharedPreferences("club_manager_meta", MODE_PRIVATE);
        long lastApkVer = prefs.getLong("last_apk_version_code", -1);
        File ota = getOtaIndexFile();

        // Whenever a newer APK is installed over an old one, purge any stale OTA bundle & WebView cache!
        if (apkVer > 0 && apkVer != lastApkVer) {
            if (ota.exists()) ota.delete();
            webView.clearCache(true);
            prefs.edit().putLong("last_apk_version_code", apkVer).apply();
        }

        // Only load OTA bundle if its embedded APP_VERSION_CODE is STRICTLY newer than the installed APK!
        if (ota.exists() && ota.length() > 100000) {
            long otaVer = readOtaVersionCode(ota);
            if (otaVer > apkVer) {
                webView.loadUrl("file://" + ota.getAbsolutePath());
                return;
            } else {
                ota.delete();
                webView.clearCache(true);
            }
        }
        webView.loadUrl("file:///android_asset/index.html");
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == FILE_CHOOSER_REQ) {
            Uri[] results = null;
            if (resultCode == Activity.RESULT_OK && data != null && data.getData() != null) {
                results = new Uri[]{data.getData()};
            }
            if (filePathCallback != null) {
                filePathCallback.onReceiveValue(results);
                filePathCallback = null;
            }
        } else if (requestCode == SAVE_EXPORT_REQ) {
            if (resultCode == Activity.RESULT_OK && data != null && data.getData() != null && pendingExportJson != null) {
                try (OutputStream os = getContentResolver().openOutputStream(data.getData())) {
                    if (os != null) {
                        os.write(pendingExportJson.getBytes(StandardCharsets.UTF_8));
                        os.flush();
                    }
                    runOnUiThread(() -> webView.evaluateJavascript("window.__onNativeExportDone && window.__onNativeExportDone(true)", null));
                } catch (Exception e) {
                    runOnUiThread(() -> webView.evaluateJavascript("window.__onNativeExportDone && window.__onNativeExportDone(false)", null));
                }
            }
            pendingExportJson = null;
        }
    }

    private class ClubManagerBridge {
        @JavascriptInterface
        public boolean isNativeApp() {
            return true;
        }

        @JavascriptInterface
        public boolean isUsingOta() {
            File ota = getOtaIndexFile();
            return ota.exists() && ota.length() > 100000;
        }

        @JavascriptInterface
        public void exportSaveFile(String filename, String jsonContent) {
            pendingExportJson = jsonContent;
            runOnUiThread(() -> {
                Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("application/json");
                intent.putExtra(Intent.EXTRA_TITLE, filename != null ? filename : "club_manager_save.json");
                startActivityForResult(intent, SAVE_EXPORT_REQ);
            });
        }

        @JavascriptInterface
        public void applyOtaUpdate(String htmlUrl) {
            new Thread(() -> {
                try {
                    URL url = new URL(htmlUrl);
                    HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                    conn.setConnectTimeout(15000);
                    conn.setReadTimeout(30000);
                    conn.setRequestProperty("Cache-Control", "no-cache");
                    int code = conn.getResponseCode();
                    if (code != 200) {
                        notifyOtaResult(false, "HTTP " + code);
                        return;
                    }
                    InputStream in = new BufferedInputStream(conn.getInputStream());
                    ByteArrayOutputStream baos = new ByteArrayOutputStream();
                    byte[] buf = new byte[16384];
                    int n;
                    while ((n = in.read(buf)) != -1) {
                        baos.write(buf, 0, n);
                    }
                    in.close();
                    byte[] data = baos.toByteArray();
                    String preview = new String(data, 0, Math.min(data.length, 512), StandardCharsets.UTF_8);
                    if (data.length < 100000 || !preview.contains("<!DOCTYPE html>")) {
                        notifyOtaResult(false, "Invalid bundle");
                        return;
                    }
                    File tmp = new File(getOtaIndexFile().getParentFile(), "index.html.tmp");
                    try (FileOutputStream fos = new FileOutputStream(tmp)) {
                        fos.write(data);
                    }
                    File target = getOtaIndexFile();
                    if (target.exists()) target.delete();
                    tmp.renameTo(target);
                    notifyOtaResult(true, "OK");
                } catch (Exception e) {
                    notifyOtaResult(false, e.getMessage() != null ? e.getMessage() : "Network error");
                }
            }).start();
        }

        @JavascriptInterface
        public void resetOtaUpdate() {
            File ota = getOtaIndexFile();
            if (ota.exists()) ota.delete();
            runOnUiThread(() -> webView.loadUrl("file:///android_asset/index.html"));
        }

        @JavascriptInterface
        public void reloadOtaApp() {
            runOnUiThread(MainActivity.this::loadGameEntry);
        }

        private void notifyOtaResult(boolean ok, String msg) {
            String safeMsg = msg.replace("'", "\\'").replace("\n", " ");
            runOnUiThread(() -> webView.evaluateJavascript(
                    "window.__onOtaUpdateResult && window.__onOtaUpdateResult(" + ok + ", '" + safeMsg + "')", null));
        }
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            super.onBackPressed();
        }
    }
}
