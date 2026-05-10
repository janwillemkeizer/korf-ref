import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.Position;
import Toybox.WatchUi;

class KorfRefActivityRecorder {
    private var _session as Session?;
    private var _gpsActive as Lang.Boolean = false;

    public function initialize() {
        _session = null;
    }

    public function isSupported() as Lang.Boolean {
        return Toybox has :ActivityRecording;
    }

    public function hasSession() as Lang.Boolean {
        return _session != null;
    }

    public function isRecording() as Lang.Boolean {
        var session = _session;
        return (session != null) && session.isRecording();
    }

    public function start() as Lang.Boolean {
        if (!isSupported()) {
            return false;
        }

        if (isRecording()) {
            return true;
        }

        enableGps();

        _session = ActivityRecording.createSession({
            :name=>"Korf Ref",
            :sport=>Activity.SPORT_SOCCER
        });

        var session = _session;
        if (session == null) {
            disableGps();
            return false;
        }

        var started = session.start();
        if (!started) {
            _session = null;
            disableGps();
        }

        WatchUi.requestUpdate();
        return started;
    }

    public function save() as Lang.Boolean {
        var session = _session;
        if (session == null) {
            return false;
        }

        if (session.isRecording()) {
            session.stop();
        }

        var saved = session.save();
        _session = null;
        disableGps();
        WatchUi.requestUpdate();
        return saved;
    }

    public function discard() as Lang.Boolean {
        var session = _session;
        if (session == null) {
            return false;
        }

        if (session.isRecording()) {
            session.stop();
        }

        var discarded = session.discard();
        _session = null;
        disableGps();
        WatchUi.requestUpdate();
        return discarded;
    }

    private function enableGps() as Void {
        if (_gpsActive || !(Toybox has :Position)) {
            return;
        }

        try {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
            _gpsActive = true;
        } catch (ex) {
            _gpsActive = false;
        }
    }

    private function disableGps() as Void {
        if (!_gpsActive || !(Toybox has :Position)) {
            return;
        }

        try {
            Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        } catch (ex) {
        }

        _gpsActive = false;
    }

    private function onPosition(info as Position.Info) as Void {
    }
}
