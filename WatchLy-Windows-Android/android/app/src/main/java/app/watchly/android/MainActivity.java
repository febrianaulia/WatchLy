package app.watchly.android;

import android.content.pm.ActivityInfo;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import androidx.activity.OnBackPressedCallback;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {

    private static final long TOUCH_REPORT_GAP = 300;
    private static final long MARGINS_AFTER_TURN = 600;

    private boolean isPlaying;
    private long lastTouchReport;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        registerPlugin(NativePlugin.class);
        super.onCreate(savedInstanceState);
        // Streams open advertising windows. With this on and no onCreateWindow handler, WebView drops them.
        bridge.getWebView().getSettings().setSupportMultipleWindows(true);
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                bridge.getWebView().evaluateJavascript("Boolean(window.watchlyBack?.())", (handled) -> {
                    if (!"true".equals(handled)) moveTaskToBack(true);
                });
            }
        });
    }

    /** The video frame keeps touches to itself, so the page is told about them here to show the player bar. */
    @Override
    public boolean dispatchTouchEvent(MotionEvent event) {
        long now = SystemClock.uptimeMillis();
        if (isPlaying && now - lastTouchReport > TOUCH_REPORT_GAP) {
            lastTouchReport = now;
            bridge.getWebView().evaluateJavascript("window.watchlyActivity?.()", null);
        }
        return super.dispatchTouchEvent(event);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus && isPlaying) hideBars();
    }

    void setPlaying(boolean playing) {
        isPlaying = playing;
        if (playing) {
            setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            hideBars();
        } else {
            setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
            getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            View root = getWindow().getDecorView();
            WindowCompat.getInsetsController(getWindow(), root).show(WindowInsetsCompat.Type.systemBars());
            // The bars return while the screen is still turning, and that turn can drop the page's new margins
            root.postDelayed(() -> ViewCompat.requestApplyInsets(root), MARGINS_AFTER_TURN);
        }
    }

    private void hideBars() {
        WindowInsetsControllerCompat bars = WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
        bars.setSystemBarsBehavior(WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
        bars.hide(WindowInsetsCompat.Type.systemBars());
    }
}
