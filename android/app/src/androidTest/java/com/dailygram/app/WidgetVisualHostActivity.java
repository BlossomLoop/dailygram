package com.dailygram.app;

import android.app.Activity;
import android.appwidget.AppWidgetHost;
import android.appwidget.AppWidgetHostView;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProviderInfo;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.res.Configuration;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.util.Locale;

public abstract class WidgetVisualHostActivity extends Activity {
    public static final int HOST_ID = 0xD624;
    public static final String EXTRA_PHASE = "dailygram_widget_visual_phase";
    public static final String EXTRA_SCENARIO = "scenario";
    public static final String EXTRA_WIDTH_DP = "width_dp";
    public static final String EXTRA_HEIGHT_DP = "height_dp";
    public static final String EXTRA_NIGHT = "night";
    public static final String EXTRA_FONT_SCALE = "font_scale";
    public static final String PHASE_CAPTURE = "capture";
    public static final String SCENARIO_SINGLE_NARROW = "single-narrow";
    public static final String SCENARIO_CLEANUP = "cleanup";
    public static final String STATE_FILE = "widget-visual-state.txt";

    private static final String PRODUCTION_PACKAGE = "com.dailygram.app";
    private static final String TODAY_PROVIDER =
            "com.dailygram.reminder.widget.TodayWidgetProvider";
    private static final String SINGLE_PROVIDER =
            "com.dailygram.reminder.widget.SingleHabitWidgetProvider";
    private static final String PREFERENCES = "widget-visual-host";
    private static final String TODAY_ID = "today_id";
    private static final String SINGLE_ID = "single_id";

    private AppWidgetHost host;
    private Context visualContext;

    @Override
    protected final void attachBaseContext(Context base) {
        Configuration override = new Configuration(base.getResources().getConfiguration());
        override.fontScale = visualFontScale();
        override.screenWidthDp = visualWidthDp();
        override.screenHeightDp = visualHeightDp();
        override.uiMode = (override.uiMode & ~Configuration.UI_MODE_NIGHT_MASK)
                | (visualNightMode()
                ? Configuration.UI_MODE_NIGHT_YES
                : Configuration.UI_MODE_NIGHT_NO);
        super.attachBaseContext(base.createConfigurationContext(override));
    }

    @Override
    protected final void onCreate(Bundle savedInstanceState) {
        boolean authorized = isAuthorized(
                getIntent().getStringExtra(EXTRA_PHASE),
                Build.MODEL,
                Build.HARDWARE,
                Build.PRODUCT);
        super.onCreate(savedInstanceState);
        if (!authorized) {
            finish();
            return;
        }
        visualContext = this;

        host = new AppWidgetHost(visualContext, HOST_ID);
        if (SCENARIO_CLEANUP.equals(getIntent().getStringExtra(EXTRA_SCENARIO))) {
            cleanup();
            finish();
            return;
        }
        int[] widgetIds = ensureBoundWidgets();
        writeState(widgetIds[0], widgetIds[1]);
        String scenario = getIntent().getStringExtra(EXTRA_SCENARIO);
        int widgetId = SCENARIO_SINGLE_NARROW.equals(scenario) ? widgetIds[1] : widgetIds[0];
        int width = getIntent().getIntExtra(EXTRA_WIDTH_DP, 320);
        int height = getIntent().getIntExtra(EXTRA_HEIGHT_DP, 220);
        AppWidgetManager manager = AppWidgetManager.getInstance(this);
        Bundle options = new Bundle();
        options.putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, width);
        options.putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, height);
        options.putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, width);
        options.putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, height);
        manager.updateAppWidgetOptions(widgetId, options);
        AppWidgetProviderInfo providerInfo = manager.getAppWidgetInfo(widgetId);
        if (providerInfo == null) throw new IllegalStateException("Missing bound provider");
        host.startListening();
        AppWidgetHostView hostView = host.createView(visualContext, widgetId, providerInfo);
        hostView.setAppWidget(widgetId, providerInfo);
        FrameLayout root = new FrameLayout(this);
        boolean night = (visualContext.getResources().getConfiguration().uiMode
                & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        root.setBackgroundColor(night ? Color.rgb(18, 18, 18) : Color.rgb(245, 245, 245));
        root.addView(hostView, new FrameLayout.LayoutParams(dp(width), dp(height), Gravity.CENTER));
        setContentView(root, new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT));
    }

    @Override
    protected void onDestroy() {
        if (host != null) host.stopListening();
        super.onDestroy();
    }

    private int[] ensureBoundWidgets() {
        SharedPreferences preferences = getSharedPreferences(PREFERENCES, MODE_PRIVATE);
        AppWidgetManager manager = AppWidgetManager.getInstance(this);
        int todayId = preferences.getInt(TODAY_ID, 0);
        int singleId = preferences.getInt(SINGLE_ID, 0);
        if (todayId <= 0 || manager.getAppWidgetInfo(todayId) == null) {
            todayId = bind(manager, TODAY_PROVIDER);
        }
        if (singleId <= 0 || manager.getAppWidgetInfo(singleId) == null) {
            singleId = bind(manager, SINGLE_PROVIDER);
        }
        if (!preferences.edit().putInt(TODAY_ID, todayId).putInt(SINGLE_ID, singleId).commit()) {
            throw new IllegalStateException("Unable to persist visual host ids");
        }
        return new int[]{todayId, singleId};
    }

    private int bind(AppWidgetManager manager, String providerClassName) {
        int widgetId = host.allocateAppWidgetId();
        if (!manager.bindAppWidgetIdIfAllowed(
                widgetId,
                new ComponentName(PRODUCTION_PACKAGE, providerClassName))) {
            throw new IllegalStateException("Widget bind was not allowed");
        }
        return widgetId;
    }

    private void cleanup() {
        SharedPreferences preferences = getSharedPreferences(PREFERENCES, MODE_PRIVATE);
        int todayId = preferences.getInt(TODAY_ID, 0);
        int singleId = preferences.getInt(SINGLE_ID, 0);
        if (todayId > 0) host.deleteAppWidgetId(todayId);
        if (singleId > 0) host.deleteAppWidgetId(singleId);
        host.deleteHost();
        preferences.edit().clear().commit();
        stateFile().delete();
    }

    private void writeState(int todayId, int singleId) {
        try (FileWriter writer = new FileWriter(stateFile(), false)) {
            writer.write("today=" + todayId + "\nsingle=" + singleId + "\n");
        } catch (IOException error) {
            throw new IllegalStateException("Unable to write visual state", error);
        }
    }

    private File stateFile() {
        return new File(getFilesDir(), STATE_FILE);
    }

    private int dp(int value) {
        return (int) (value * visualContext.getResources().getDisplayMetrics().density);
    }

    protected abstract int visualWidthDp();

    protected abstract int visualHeightDp();

    protected abstract float visualFontScale();

    protected abstract boolean visualNightMode();

    public static boolean isAuthorized(
            String phase,
            String model,
            String hardware,
            String product) {
        if (!PHASE_CAPTURE.equals(phase)) return false;
        String normalizedModel = model.toLowerCase(Locale.ROOT);
        String normalizedHardware = hardware.toLowerCase(Locale.ROOT);
        String normalizedProduct = product.toLowerCase(Locale.ROOT);
        boolean emulatorHardware = normalizedHardware.equals("goldfish")
                || normalizedHardware.equals("ranchu")
                || normalizedHardware.equals("cuttlefish");
        boolean emulatorProduct = normalizedProduct.startsWith("sdk_")
                || normalizedProduct.contains("emulator")
                || normalizedProduct.contains("generic");
        boolean emulatorModel = normalizedModel.contains("sdk_gphone")
                || normalizedModel.contains("android sdk built for");
        return emulatorHardware && emulatorProduct && emulatorModel;
    }
}
