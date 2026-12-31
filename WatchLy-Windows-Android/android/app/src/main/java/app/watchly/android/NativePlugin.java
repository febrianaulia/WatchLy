package app.watchly.android;

import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.net.Uri;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import java.security.GeneralSecurityException;
import java.util.Arrays;
import java.util.List;

@CapacitorPlugin(name = "WatchLyNative")
public class NativePlugin extends Plugin {

    private static final List<String> EXTERNAL_HOSTS = Arrays.asList("www.youtube.com", "www.themoviedb.org", "github.com");

    private SecretStore secrets;

    @Override
    public void load() {
        secrets = new SecretStore(getContext());
    }

    /** Streams try to replace the page with advertising. Nothing but the app itself may load in this window. */
    @Override
    public Boolean shouldOverrideLoad(Uri url) {
        return !"localhost".equals(url.getHost());
    }

    @PluginMethod
    public void getSecret(PluginCall call) {
        JSObject result = new JSObject();
        result.put("value", secrets.get(call.getString("key")));
        call.resolve(result);
    }

    @PluginMethod
    public void setSecret(PluginCall call) {
        try {
            secrets.set(call.getString("key"), call.getString("value", ""));
            call.resolve();
        } catch (GeneralSecurityException error) {
            call.reject("This device could not store the value securely.", error);
        }
    }

    @PluginMethod
    public void removeSecret(PluginCall call) {
        secrets.remove(call.getString("key"));
        call.resolve();
    }

    @PluginMethod
    public void openExternal(PluginCall call) {
        Uri url = Uri.parse(call.getString("url", ""));
        if (!"https".equals(url.getScheme()) || !EXTERNAL_HOSTS.contains(url.getHost())) {
            call.reject("This address is not allowed.");
            return;
        }
        try {
            getActivity().startActivity(new Intent(Intent.ACTION_VIEW, url));
            call.resolve();
        } catch (ActivityNotFoundException error) {
            call.reject("No app can open this link.", error);
        }
    }

    @PluginMethod
    public void setPlaying(PluginCall call) {
        boolean isPlaying = Boolean.TRUE.equals(call.getBoolean("isPlaying"));
        getActivity().runOnUiThread(() -> ((MainActivity) getActivity()).setPlaying(isPlaying));
        call.resolve();
    }

    /** Debug builds can be pointed at a test server on the computer they are connected to. */
    @PluginMethod
    public void getTestAPI(PluginCall call) {
        JSObject result = new JSObject();
        String url = getActivity().getIntent().getStringExtra("testAPI");
        boolean isAllowed = BuildConfig.DEBUG && url != null && url.startsWith("http://127.0.0.1:");
        result.put("url", isAllowed ? url : null);
        call.resolve(result);
    }
}
