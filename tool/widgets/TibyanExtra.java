package __PKG__;

import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
import android.app.SearchManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.net.http.SslError;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.Message;
import android.view.KeyEvent;
import android.webkit.ClientCertRequest;
import android.webkit.HttpAuthHandler;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.SslErrorHandler;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import androidx.annotation.RequiresApi;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi;

/**
 * Three small things of the phone's own: the web page of the editor is kept from taking the whole app down with
 * it when its process ends; the reason the app ended last time; and what was asked of the app by voice.
 */
public final class TibyanExtra {
    private static MethodChannel say;
    private static String pending;

    private TibyanExtra() {}

    public static void wire(final Context ctx, final FlutterEngine engine) {
        final MethodChannel web = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "tibyan/web");
        web.setMethodCallHandler((call, result) -> {
            if ("guard".equals(call.method)) {
                boolean ok = false;
                try {
                    if (Build.VERSION.SDK_INT >= 26) ok = guard(engine, web, ((Number) call.arguments).longValue());
                } catch (Throwable t) {
                    ok = false;
                }
                result.success(ok);
            } else if ("why".equals(call.method)) {
                String w = "";
                try {
                    if (Build.VERSION.SDK_INT >= 30) w = why(ctx);
                } catch (Throwable t) {
                    w = "";
                }
                result.success(w);
            } else {
                result.notImplemented();
            }
        });
        say = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "tibyan/say");
        say.setMethodCallHandler((call, result) -> {
            if ("take".equals(call.method)) {
                final String q = pending;
                pending = null;
                result.success(q == null ? null : words(q));
            } else {
                result.notImplemented();
            }
        });
    }

    private static Map<String, Object> words(String q) {
        final Map<String, Object> m = new HashMap<>();
        m.put("q", q);
        return m;
    }

    /** Google's assistant asked for something to be played. */
    public static void heard(Intent i, boolean running) {
        if (i == null || !"android.media.action.MEDIA_PLAY_FROM_SEARCH".equals(i.getAction())) return;
        final String q = i.getStringExtra(SearchManager.QUERY);
        i.setAction(Intent.ACTION_MAIN);
        final String s = q == null ? "" : q;
        if (running && say != null) say.invokeMethod("say", words(s));
        else pending = s;
    }

    @SuppressWarnings("deprecation")
    @RequiresApi(26)
    private static boolean guard(FlutterEngine engine, MethodChannel ch, long id) {
        final WebView w = WebViewFlutterAndroidExternalApi.getWebView(engine, id);
        if (w == null) return false;
        final WebViewClient was = w.getWebViewClient();
        if (was instanceof Guarded) return true;
        w.setWebViewClient(new Guarded(was, ch, id));
        return true;
    }

    @RequiresApi(30)
    private static String why(Context ctx) {
        final ActivityManager am = (ActivityManager) ctx.getSystemService(Context.ACTIVITY_SERVICE);
        final List<ApplicationExitInfo> l = am.getHistoricalProcessExitReasons(ctx.getPackageName(), 0, 6);
        for (ApplicationExitInfo e : l) {
            if (!ctx.getPackageName().equals(e.getProcessName())) continue;
            final String d = e.getDescription();
            return e.getReason() + "|" + (d == null ? "" : d.replace('|', ' ')) + "|" + e.getPss() / 1024 + "|" + e.getImportance();
        }
        return "";
    }

    /** All that the page's own client did, and one thing more: when the page's process ends, the app stays. */
    @RequiresApi(26)
    private static final class Guarded extends WebViewClient {
        private final WebViewClient in;
        private final MethodChannel ch;
        private final long id;

        Guarded(WebViewClient in, MethodChannel ch, long id) {
            this.in = in;
            this.ch = ch;
            this.id = id;
        }

        @Override public boolean onRenderProcessGone(final WebView v, RenderProcessGoneDetail d) {
            final Map<String, Object> m = new HashMap<>();
            m.put("id", id);
            m.put("crash", d != null && d.didCrash());
            ch.invokeMethod("gone", m);
            // the dead view is taken off the page first, then let go
            new Handler(Looper.getMainLooper()).postDelayed(() -> {
                try {
                    v.destroy();
                } catch (Throwable t) {
                    // it was let go already
                }
            }, 2500);
            return true;
        }

        @Override public void onPageStarted(WebView v, String u, Bitmap f) { in.onPageStarted(v, u, f); }
        @Override public void onPageFinished(WebView v, String u) { in.onPageFinished(v, u); }
        @Override public void onLoadResource(WebView v, String u) { in.onLoadResource(v, u); }
        @Override public void onPageCommitVisible(WebView v, String u) { in.onPageCommitVisible(v, u); }
        @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return in.shouldOverrideUrlLoading(v, r); }
        @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return in.shouldInterceptRequest(v, r); }
        @Override public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) { in.onReceivedError(v, r, e); }
        @Override public void onReceivedHttpError(WebView v, WebResourceRequest r, WebResourceResponse e) { in.onReceivedHttpError(v, r, e); }
        @Override public void onReceivedSslError(WebView v, SslErrorHandler h, SslError e) { in.onReceivedSslError(v, h, e); }
        @Override public void onReceivedHttpAuthRequest(WebView v, HttpAuthHandler h, String a, String b) { in.onReceivedHttpAuthRequest(v, h, a, b); }
        @Override public void onReceivedClientCertRequest(WebView v, ClientCertRequest r) { in.onReceivedClientCertRequest(v, r); }
        @Override public void onReceivedLoginRequest(WebView v, String a, String b, String c) { in.onReceivedLoginRequest(v, a, b, c); }
        @Override public void onFormResubmission(WebView v, Message a, Message b) { in.onFormResubmission(v, a, b); }
        @Override public void doUpdateVisitedHistory(WebView v, String u, boolean r) { in.doUpdateVisitedHistory(v, u, r); }
        @Override public boolean shouldOverrideKeyEvent(WebView v, KeyEvent e) { return in.shouldOverrideKeyEvent(v, e); }
        @Override public void onUnhandledKeyEvent(WebView v, KeyEvent e) { in.onUnhandledKeyEvent(v, e); }
        @Override public void onScaleChanged(WebView v, float a, float b) { in.onScaleChanged(v, a, b); }
    }
}
