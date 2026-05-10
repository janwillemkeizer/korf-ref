import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class KorfRefApp extends Application.AppBase {
    private var _view as KorfRefView?;

    public function initialize() {
        AppBase.initialize();
    }

    public function onStart(state as Lang.Dictionary?) as Void {
    }

    public function onStop(state as Lang.Dictionary?) as Void {
        if (_view != null) {
            _view.stopTimer();
            _view.finishActivityRecordingForAppStop();
        }
    }

    public function getInitialView() {
        var view = new $.KorfRefView();
        _view = view;
        return [view, new $.KorfRefDelegate(view)];
    }
}
