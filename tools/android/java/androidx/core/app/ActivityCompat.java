package androidx.core.app;

import android.app.Activity;
import android.content.Context;
import android.os.Build;
import android.os.Process;

/** The three calls that LÖVE makes to Google's library of this name, so that the app does without the library. */
public final class ActivityCompat {
    public static int checkSelfPermission(Context context, String permission) {
        return context.checkPermission(permission, Process.myPid(), Process.myUid());
    }

    // Before Android 6 a permission was given when the app was installed, or never.
    public static void requestPermissions(Activity activity, String[] permissions, int code) {
        if (Build.VERSION.SDK_INT >= 23) activity.requestPermissions(permissions, code);
    }

    public static boolean shouldShowRequestPermissionRationale(Activity activity, String permission) {
        return Build.VERSION.SDK_INT >= 23 && activity.shouldShowRequestPermissionRationale(permission);
    }
}
