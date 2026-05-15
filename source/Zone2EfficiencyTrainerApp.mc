// ============================================================================
//  Zone2EfficiencyTrainerApp.mc
//  Application entry point for the Zone 2 Efficiency Trainer data field.
// ============================================================================

using Toybox.Application as App;
using Toybox.WatchUi    as Ui;

class Zone2EfficiencyTrainerApp extends App.AppBase {

    // Reference to the live view so onSettingsChanged() can reach it
    hidden var mView;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        // Nothing to restore; the view loads settings in initialize()
    }

    function onStop(state) {
        // No persistent state to save
    }

    // Returns the initial view array.  For a data field the first element
    // must extend Ui.DataField.
    function getInitialView() {
        mView = new Zone2EfficiencyTrainerView();
        return [mView];
    }

    // Called by the system when the user changes app settings in Garmin Connect.
    // Propagate to the view so it re-reads properties immediately.
    function onSettingsChanged() {
        if (mView != null) {
            mView.loadSettings();
        }
    }

} // class Zone2EfficiencyTrainerApp
