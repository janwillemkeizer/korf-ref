import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class KorfRefApp extends Application.AppBase {
    const SUSPENDED_STATE_KEY = "suspendedMatch";
    private var _view as KorfRefView?;
    private var _resumeState as Lang.Dictionary?;

    public function initialize() {
        AppBase.initialize();
        _resumeState = null;
    }

    public function onStart(state as Lang.Dictionary?) as Void {
        if ((state != null) && (state has :resume) && (state[:resume] as Lang.Boolean)) {
            var saved = Application.Storage.getValue(SUSPENDED_STATE_KEY);
            if (saved != null) {
                _resumeState = saved as Lang.Dictionary;
            }
        }
    }

    public function onStop(state as Lang.Dictionary?) as Void {
        if (_view != null) {
            _view.stopTimer();
            if ((state != null) && (state has :suspend) && (state[:suspend] as Lang.Boolean)) {
                Application.Storage.setValue(SUSPENDED_STATE_KEY, _view.stateForPersistence());
            } else {
                Application.Storage.deleteValue(SUSPENDED_STATE_KEY);
                _view.finishActivityRecordingForAppStop();
            }
        }
    }

    public function getInitialView() {
        var view = new $.KorfRefView();
        _view = view;
        if (_resumeState != null) {
            view.restoreState(_resumeState as Lang.Dictionary);
            _resumeState = null;
            Application.Storage.deleteValue(SUSPENDED_STATE_KEY);
        }
        return [view, new $.KorfRefDelegate(view)];
    }
}
