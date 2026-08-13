package com.dailygram.app;

public final class WidgetVisualSingleNarrowActivity extends WidgetVisualHostActivity {
    @Override protected int visualWidthDp() { return 240; }
    @Override protected int visualHeightDp() { return 160; }
    @Override protected float visualFontScale() { return 1.0f; }
    @Override protected boolean visualNightMode() { return false; }
}
