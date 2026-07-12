import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.WatchUi;

class KorfRefActivityRecorder {
    private var _session as Session?;
    private var _gpsActive as Lang.Boolean = false;
    private var _sensorActive as Lang.Boolean = false;

    public function initialize() {
        _session = null;
        _gpsActive = false;
        _sensorActive = false;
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
        enableSensors();

        try {
            _session = ActivityRecording.createSession({
                :name=>"Korf Ref",
                // Connect IQ has no korfball sport type on the Fenix 6s API.
                :sport=>ActivityRecording.SPORT_GENERIC
            });
        } catch (ex) {
            disableGps();
            disableSensors();
            return false;
        }

        var session = _session;
        if (session == null) {
            disableGps();
            disableSensors();
            return false;
        }

        var started = false;
        try {
            started = session.start();
        } catch (ex) {
            started = false;
        }

        if (!started) {
            _session = null;
            disableGps();
            disableSensors();
        }

        WatchUi.requestUpdate();
        return started;
    }

    public function resumeExpectedSession() as Lang.Boolean {
        if (!isSupported()) {
            return false;
        }

        enableGps();
        enableSensors();

        try {
            _session = ActivityRecording.createSession({
                :name=>"Korf Ref",
                :sport=>ActivityRecording.SPORT_GENERIC
            });
        } catch (ex) {
            _session = null;
        }

        var session = _session;
        if (session == null) {
            disableGps();
            disableSensors();
            return false;
        }

        if (!session.isRecording()) {
            try {
                if (!session.start()) {
                    return false;
                }
            } catch (ex) {
                return false;
            }
        }

        return true;
    }

    public function save() as Lang.Boolean {
        var session = _session;
        if (session == null) {
            return false;
        }

        var saved = false;
        try {
            if (session.isRecording()) {
                session.stop();
            }
            saved = session.save();
        } catch (ex) {
            saved = false;
        }

        if (saved) {
            _session = null;
            disableGps();
            disableSensors();
            WatchUi.requestUpdate();
        }
        return saved;
    }

    public function discard() as Lang.Boolean {
        var session = _session;
        if (session == null) {
            return false;
        }

        var discarded = false;
        try {
            if (session.isRecording()) {
                session.stop();
            }
            discarded = session.discard();
        } catch (ex) {
            discarded = false;
        }

        if (discarded) {
            _session = null;
            disableGps();
            disableSensors();
            WatchUi.requestUpdate();
        }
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

    public function onPosition(info as Position.Info) as Void {
    }

    private function enableSensors() as Void {
        if (_sensorActive || !(Toybox has :Sensor) || !(Sensor has :SENSOR_HEARTRATE)) {
            return;
        }

        try {
            Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE]);
            Sensor.enableSensorEvents(method(:onSensor));
            _sensorActive = true;
        } catch (ex) {
            _sensorActive = false;
        }
    }

    private function disableSensors() as Void {
        if (!_sensorActive || !(Toybox has :Sensor)) {
            return;
        }

        try {
            Sensor.enableSensorEvents(null);
            Sensor.setEnabledSensors([]);
        } catch (ex) {
        }

        _sensorActive = false;
    }

    public function onSensor(info as Sensor.Info) as Void {
    }
}
