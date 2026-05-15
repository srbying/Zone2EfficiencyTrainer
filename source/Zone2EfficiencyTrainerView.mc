// ============================================================================
//  Zone2EfficiencyTrainerView.mc
//  Main DataField view for the Zone 2 Efficiency Trainer.
//
//  Display layout (Fenix 5X, 240x240 round):
//    y= 20- 80  HR: [bpm] / [z2High]          — FONT_NUMBER_HOT
//    y= 90-135  Pace (MM:SS)  |  Cadence (spm) — FONT_MEDIUM
//    y=145-175  Efficiency [score]%  + bar      — FONT_TINY + rectangle
//    y=185-220  [Advice message]                — FONT_SMALL, colour-coded
// ============================================================================

using Toybox.WatchUi     as Ui;
using Toybox.Graphics    as Gfx;
using Toybox.Activity    as Activity;
using Toybox.Application as App;
using Toybox.Lang        as Lang;

// ── Advice state constants ────────────────────────────────────────────────────
const ADVICE_SLOW_DOWN   = 0;
const ADVICE_SPEED_UP    = 1;
const ADVICE_CADENCE_LOW = 2;
const ADVICE_GOOD_FORM   = 3;
const ADVICE_MAINTAIN    = 4;

// ── Custom colour palette (24-bit RGB integers) ───────────────────────────────
const COLOR_ALERT_RED    = 0xFF4444;
const COLOR_GOOD_GREEN   = 0x44FF44;
const COLOR_WARN_YELLOW  = 0xFFFF44;
const COLOR_DIVIDER_GRAY = 0x404040;

// ── Layout Y-coordinates for 240x240 ─────────────────────────────────────────
const HR_LABEL_Y    =  20;
const HR_VALUE_Y    =  42;
const DIVIDER_1_Y   =  85;
const PACE_LABEL_Y  =  92;
const PACE_VALUE_Y  = 108;
const DIVIDER_2_Y   = 140;
const EFF_LABEL_Y   = 145;
const EFF_BAR_Y     = 163;
const EFF_BAR_H     =  10;
const EFF_BAR_MAX_W = 180;
const DIVIDER_3_Y   = 180;
const ADVICE_Y      = 188;

// ---------------------------------------------------------------------------
class Zone2EfficiencyTrainerView extends Ui.DataField {

    // Cached sensor readings — null when sensor has no data
    hidden var mHeartRate;    // Number (bpm) or null
    hidden var mPaceSecs;     // Number (sec/mile) or null
    hidden var mCadence;      // Number (steps/min) or null

    // Computed values
    hidden var mEfficiency;   // Number 0-100
    hidden var mAdviceState;  // one of ADVICE_* constants
    hidden var mAdviceColor;  // Gfx colour integer

    // User-configurable settings
    hidden var mZone2Low;
    hidden var mZone2High;
    hidden var mTargetPace;

    // -----------------------------------------------------------------------
    function initialize() {
        DataField.initialize();

        mHeartRate   = null;
        mPaceSecs    = null;
        mCadence     = null;
        mEfficiency  = 0;
        mAdviceState = ADVICE_MAINTAIN;
        mAdviceColor = Gfx.COLOR_WHITE;
        mZone2Low    = 130;
        mZone2High   = 145;
        mTargetPace  = 540;
    }

    // -----------------------------------------------------------------------
    //  loadSettings()
    //  Re-reads all three user properties.  Safe to call from compute() on
    //  every tick since the cost is minimal (three dictionary lookups).
    // -----------------------------------------------------------------------
    function loadSettings() {
        var app = App.getApp();
        if (app == null) { return; }

        var low = app.getProperty("zone2Low");
        if (low instanceof Lang.Number) { mZone2Low = low; }

        var high = app.getProperty("zone2High");
        if (high instanceof Lang.Number) { mZone2High = high; }

        // Guard against inverted zone from a user typo
        if (mZone2Low >= mZone2High) {
            mZone2Low  = 130;
            mZone2High = 145;
        }

        var pace = app.getProperty("targetPace");
        if (pace instanceof Lang.Number && pace > 0) { mTargetPace = pace; }
    }

    // -----------------------------------------------------------------------
    //  compute(info)
    //  Called by the system at the activity data-update rate (~1 Hz).
    //  Read sensors, run the advice engine, recalculate efficiency.
    //  Never draw here — drawing is done exclusively in onUpdate().
    // -----------------------------------------------------------------------
    function compute(info) {
        loadSettings();

        // ── Heart Rate ───────────────────────────────────────────────────────
        if ((info has :heartRate) && (info.heartRate != null)) {
            mHeartRate = info.heartRate;
        } else {
            mHeartRate = null;
        }

        // ── Pace — convert currentSpeed (m/s) to seconds/mile ────────────────
        if ((info has :currentSpeed) &&
            (info.currentSpeed != null) &&
            (info.currentSpeed > 0.0)) {
            mPaceSecs = (1609.344 / info.currentSpeed.toFloat()).toNumber();
        } else {
            mPaceSecs = null;
        }

        // ── Cadence (steps/min)
        if ((info has :currentCadence) && (info.currentCadence != null)) {
            mCadence = info.currentCadence;
        } else {
            mCadence = null;
        }

        _updateAdvice();
        _updateEfficiency();
    }

    // -----------------------------------------------------------------------
    //  _updateAdvice()
    //  Priority-ordered decision tree — sets mAdviceState and mAdviceColor.
    //
    //  1. HR > zone2High            → Slow Down         (RED)
    //  2. HR < zone2Low && moving   → Speed Up          (GREEN)
    //  3. In zone && cadence < 170  → Increase Cadence  (YELLOW)
    //  4. In zone && cadence >= 170 → Good Form!        (GREEN)
    //  5. Default                   → Maintain Pace     (WHITE)
    // -----------------------------------------------------------------------
    hidden function _updateAdvice() {
        var hr  = mHeartRate;
        var cad = mCadence;

        if (hr != null && hr > mZone2High) {
            mAdviceState = ADVICE_SLOW_DOWN;
            mAdviceColor = COLOR_ALERT_RED;
            return;
        }

        if (hr != null && hr < mZone2Low && mPaceSecs != null) {
            mAdviceState = ADVICE_SPEED_UP;
            mAdviceColor = COLOR_GOOD_GREEN;
            return;
        }

        if (hr != null && hr >= mZone2Low && hr <= mZone2High &&
            cad != null && cad < 170) {
            mAdviceState = ADVICE_CADENCE_LOW;
            mAdviceColor = COLOR_WARN_YELLOW;
            return;
        }

        if (hr != null && hr >= mZone2Low && hr <= mZone2High &&
            cad != null && cad >= 170) {
            mAdviceState = ADVICE_GOOD_FORM;
            mAdviceColor = COLOR_GOOD_GREEN;
            return;
        }

        mAdviceState = ADVICE_MAINTAIN;
        mAdviceColor = Gfx.COLOR_WHITE;
    }

    // -----------------------------------------------------------------------
    //  _updateEfficiency()
    //  Composite Efficiency Score (0-100):
    //
    //    hrScore      = (hr / zone2High) * 0.5
    //    cadenceScore = (cadence / 180.0) * 0.3
    //    paceScore    = clamp(targetPace / currentPace, 0.0, 1.0) * 0.2
    //    score        = clamp((hrScore + cadenceScore + paceScore) * 100, 0, 100)
    // -----------------------------------------------------------------------
    hidden function _updateEfficiency() {
        var hrScore   = 0.0;
        var cadScore  = 0.0;
        var paceScore = 0.0;

        if (mHeartRate != null) {
            hrScore = (mHeartRate.toFloat() / mZone2High.toFloat()) * 0.5;
        }

        if (mCadence != null) {
            cadScore = (mCadence.toFloat() / 180.0) * 0.3;
        }

        if (mPaceSecs != null && mPaceSecs > 0) {
            var ps = mTargetPace.toFloat() / mPaceSecs.toFloat();
            if (ps > 1.0) { ps = 1.0; }
            if (ps < 0.0) { ps = 0.0; }
            paceScore = ps * 0.2;
        }

        var raw = (hrScore + cadScore + paceScore) * 100.0;
        if (raw > 100.0) { raw = 100.0; }
        if (raw <   0.0) { raw =   0.0; }

        mEfficiency = raw.toNumber();
    }

    // -----------------------------------------------------------------------
    //  onUpdate(dc)
    //  Full-screen draw of all data sections.  Called by the UI framework
    //  whenever a display refresh is needed.
    // -----------------------------------------------------------------------
    function onUpdate(dc) {
        var w  = dc.getWidth();
        var cx = w / 2;

        // Clear to solid black
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_BLACK);
        dc.clear();

        // ════════════════════════════════════════════════════════════════════
        //  TOP — HR: [bpm] / [zone2High]
        // ════════════════════════════════════════════════════════════════════
        var hrColor;
        if (mHeartRate != null && mHeartRate > mZone2High) {
            hrColor = COLOR_ALERT_RED;
        } else if (mHeartRate != null && mHeartRate < mZone2Low) {
            hrColor = COLOR_WARN_YELLOW;
        } else {
            hrColor = Gfx.COLOR_WHITE;
        }

        // "HR" small label
        dc.setColor(Gfx.COLOR_LT_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, HR_LABEL_Y, Gfx.FONT_TINY,
                    Ui.loadResource(Rez.Strings.label_hr),
                    Gfx.TEXT_JUSTIFY_CENTER);

        // Large HR value
        var hrValStr;
        if (mHeartRate != null) {
            hrValStr = mHeartRate.toString() + "/" + mZone2High.toString();
        } else {
            hrValStr = Ui.loadResource(Rez.Strings.no_data) +
                       "/" + mZone2High.toString();
        }
        dc.setColor(hrColor, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, HR_VALUE_Y, Gfx.FONT_NUMBER_HOT,
                    hrValStr, Gfx.TEXT_JUSTIFY_CENTER);

        _drawDivider(dc, DIVIDER_1_Y, w);

        // ════════════════════════════════════════════════════════════════════
        //  MIDDLE — Pace (left) | Cadence (right)
        // ════════════════════════════════════════════════════════════════════
        var leftCX  = cx / 2;
        var rightCX = cx + cx / 2;

        // Vertical separator
        dc.setColor(COLOR_DIVIDER_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx, DIVIDER_1_Y + 4, cx, DIVIDER_2_Y - 4);

        // Pace label
        dc.setColor(Gfx.COLOR_LT_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(leftCX, PACE_LABEL_Y, Gfx.FONT_TINY,
                    Ui.loadResource(Rez.Strings.label_pace),
                    Gfx.TEXT_JUSTIFY_CENTER);

        // Pace value (MM:SS)
        var paceStr;
        if (mPaceSecs != null) {
            var mins = mPaceSecs / 60;
            var secs = mPaceSecs % 60;
            paceStr  = mins.toString() + ":" + secs.format("%02d");
        } else {
            paceStr = Ui.loadResource(Rez.Strings.no_pace);
        }
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(leftCX, PACE_VALUE_Y, Gfx.FONT_MEDIUM,
                    paceStr, Gfx.TEXT_JUSTIFY_CENTER);

        // Cadence label
        dc.setColor(Gfx.COLOR_LT_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(rightCX, PACE_LABEL_Y, Gfx.FONT_TINY,
                    Ui.loadResource(Rez.Strings.label_cadence),
                    Gfx.TEXT_JUSTIFY_CENTER);

        // Cadence value — yellow when it is the active advice target
        var cadStr;
        var cadColor;
        if (mCadence != null) {
            cadStr   = mCadence.toString();
            cadColor = (mAdviceState == ADVICE_CADENCE_LOW)
                       ? COLOR_WARN_YELLOW
                       : Gfx.COLOR_WHITE;
        } else {
            cadStr   = Ui.loadResource(Rez.Strings.no_data);
            cadColor = Gfx.COLOR_WHITE;
        }
        dc.setColor(cadColor, Gfx.COLOR_TRANSPARENT);
        dc.drawText(rightCX, PACE_VALUE_Y, Gfx.FONT_MEDIUM,
                    cadStr, Gfx.TEXT_JUSTIFY_CENTER);

        _drawDivider(dc, DIVIDER_2_Y, w);

        // ════════════════════════════════════════════════════════════════════
        //  LOWER — Efficiency score + colour-coded progress bar
        // ════════════════════════════════════════════════════════════════════
        var effLabel = Ui.loadResource(Rez.Strings.label_efficiency) +
                       ": " + mEfficiency.toString() + "%";
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, EFF_LABEL_Y, Gfx.FONT_TINY,
                    effLabel, Gfx.TEXT_JUSTIFY_CENTER);

        var barX    = (w - EFF_BAR_MAX_W) / 2;
        var barFill = mEfficiency * EFF_BAR_MAX_W / 100;

        // Background track
        dc.setColor(COLOR_DIVIDER_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(barX, EFF_BAR_Y, EFF_BAR_MAX_W, EFF_BAR_H);

        // Fill — green >= 80%, yellow >= 50%, red < 50%
        var fillColor;
        if (mEfficiency >= 80) {
            fillColor = COLOR_GOOD_GREEN;
        } else if (mEfficiency >= 50) {
            fillColor = COLOR_WARN_YELLOW;
        } else {
            fillColor = COLOR_ALERT_RED;
        }
        if (barFill > 0) {
            dc.setColor(fillColor, Gfx.COLOR_TRANSPARENT);
            dc.fillRectangle(barX, EFF_BAR_Y, barFill, EFF_BAR_H);
        }

        // White outline
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawRectangle(barX, EFF_BAR_Y, EFF_BAR_MAX_W, EFF_BAR_H);

        _drawDivider(dc, DIVIDER_3_Y, w);

        // ════════════════════════════════════════════════════════════════════
        //  BOTTOM — Advice message, colour-coded
        // ════════════════════════════════════════════════════════════════════
        dc.setColor(mAdviceColor, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, ADVICE_Y, Gfx.FONT_SMALL,
                    _getAdviceString(), Gfx.TEXT_JUSTIFY_CENTER);
    }

    // -----------------------------------------------------------------------
    //  _drawDivider — single-pixel horizontal rule, inset 10 px each side
    // -----------------------------------------------------------------------
    hidden function _drawDivider(dc, y, w) {
        dc.setColor(COLOR_DIVIDER_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(10, y, w - 10, y);
    }

    // -----------------------------------------------------------------------
    //  _getAdviceString — returns the localised string for mAdviceState
    // -----------------------------------------------------------------------
    hidden function _getAdviceString() {
        if (mAdviceState == ADVICE_SLOW_DOWN) {
            return Ui.loadResource(Rez.Strings.advice_slow_down);
        }
        if (mAdviceState == ADVICE_SPEED_UP) {
            return Ui.loadResource(Rez.Strings.advice_speed_up);
        }
        if (mAdviceState == ADVICE_CADENCE_LOW) {
            return Ui.loadResource(Rez.Strings.advice_increase_cadence);
        }
        if (mAdviceState == ADVICE_GOOD_FORM) {
            return Ui.loadResource(Rez.Strings.advice_good_form);
        }
        return Ui.loadResource(Rez.Strings.advice_maintain);
    }

} // class Zone2EfficiencyTrainerView
