package fuzzbury;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.view.KeyEvent;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import org.love2d.android.GameActivity;

/**
 * The game's window. It is LÖVE's, and hears the back button in the new way too: an app built for Android 16
 * doesn't get it as a key there any more, so it is handed on to LÖVE as the key it was.
 */
public class Game extends GameActivity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (Build.VERSION.SDK_INT >= 33) Back.listen(this);
    }

    /** Apart, because Android 12 and older don't know the class it is made of. */
    private static final class Back implements OnBackInvokedCallback {
        static void listen(Activity window) {
            window.getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    OnBackInvokedDispatcher.PRIORITY_DEFAULT, new Back());
        }

        @Override
        public void onBackInvoked() {
            onNativeKeyDown(KeyEvent.KEYCODE_BACK);
            onNativeKeyUp(KeyEvent.KEYCODE_BACK);
        }
    }
}
