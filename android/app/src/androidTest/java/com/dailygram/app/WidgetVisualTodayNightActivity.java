package com.dailygram.app;

public final class WidgetVisualTodayNightActivity extends WidgetVisualHostActivity {
    @Override protected int visualWidthDp() { return 360; }
    @Override protected int visualHeightDp() { return 260; }
    @Override protected float visualFontScale() { return 1.0f; }
    @Override protected boolean visualNightMode() { return true; }
}
