// ============================================================================
//  Zone2EfficiencyTrainerDelegate.mc
//  Input delegate — passes all events through to the activity UI.
// ============================================================================

using Toybox.WatchUi as Ui;

class Zone2EfficiencyTrainerDelegate extends Ui.BehaviorDelegate {

    hidden var mView;

    function initialize(view) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    // Return false to pass the key event up to the activity / firmware.
    function onKey(keyEvent) {
        return false;
    }

    function onBack() {
        return false;
    }

    // Fenix 5X has no touch screen, but included for forward-compatibility.
    function onTap(clickEvent) {
        return false;
    }

} // class Zone2EfficiencyTrainerDelegate
