import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

function pushKorfRefMenu(view as KorfRefView) as Void {
    var menu = new WatchUi.Menu2({:title=>"Korf Ref"});

    if (view.isInMatch()) {
        menu.addItem(new WatchUi.MenuItem("Time-outs", view.timeoutsSummary(), :timeouts, null));
        menu.addItem(new WatchUi.MenuItem("Wissels", view.substitutionsSummary(), :substitutions, null));
        menu.addItem(new WatchUi.MenuItem("Instellingen", view.setupLabel(), :setup, null));
    } else {
        menu.addItem(new WatchUi.MenuItem("Instellingen", view.setupLabel(), :setup, null));
        menu.addItem(new WatchUi.MenuItem("Time-outs", view.timeoutsSummary(), :timeouts, null));
        menu.addItem(new WatchUi.MenuItem("Wissels", view.substitutionsSummary(), :substitutions, null));
    }

    menu.addItem(new WatchUi.MenuItem("Activiteit", view.activitySummary(), :activity, null));
    menu.addItem(new WatchUi.MenuItem("Herstel laatste", null, :undoLast, null));
    menu.addItem(new WatchUi.MenuItem("Nieuwe wedstrijd", view.setupLabel(), :newMatch, null));
    menu.addItem(new WatchUi.MenuItem("Afsluiten", null, :exit, null));

    WatchUi.pushView(menu, new $.KorfRefMenuDelegate(view), WatchUi.SLIDE_UP);
}

function pushTimeoutsMenu(view as KorfRefView) as Void {
    var menu = new WatchUi.Menu2({:title=>"Time-outs"});
    menu.addItem(new WatchUi.MenuItem("+ Thuis", view.timeoutLabel($.TEAM_HOME), :homeTimeout, null));
    menu.addItem(new WatchUi.MenuItem("+ Uit", view.timeoutLabel($.TEAM_AWAY), :awayTimeout, null));
    menu.addItem(new WatchUi.MenuItem("- Thuis", view.timeoutLabel($.TEAM_HOME), :homeTimeoutMinus, null));
    menu.addItem(new WatchUi.MenuItem("- Uit", view.timeoutLabel($.TEAM_AWAY), :awayTimeoutMinus, null));

    WatchUi.pushView(menu, new $.KorfRefTimeoutsMenuDelegate(view), WatchUi.SLIDE_UP);
}

function pushSubstitutionsMenu(view as KorfRefView) as Void {
    var menu = new WatchUi.Menu2({:title=>"Wissels"});
    menu.addItem(new WatchUi.MenuItem("+ Thuis", view.substitutionLabel($.TEAM_HOME), :homeSubstitution, null));
    menu.addItem(new WatchUi.MenuItem("+ Uit", view.substitutionLabel($.TEAM_AWAY), :awaySubstitution, null));
    menu.addItem(new WatchUi.MenuItem("- Thuis", view.substitutionLabel($.TEAM_HOME), :homeSubstitutionMinus, null));
    menu.addItem(new WatchUi.MenuItem("- Uit", view.substitutionLabel($.TEAM_AWAY), :awaySubstitutionMinus, null));

    WatchUi.pushView(menu, new $.KorfRefSubstitutionsMenuDelegate(view), WatchUi.SLIDE_UP);
}

function pushSetupMenu(view as KorfRefView) as Void {
    var menu = new WatchUi.Menu2({:title=>"Instellingen"});
    menu.addItem(new WatchUi.MenuItem("2 x 30 min", "Standaard", :preset2x30, null));
    menu.addItem(new WatchUi.MenuItem("2 x 25 min", null, :preset2x25, null));
    menu.addItem(new WatchUi.MenuItem("4 x 10 min", null, :preset4x10, null));

    WatchUi.pushView(menu, new $.KorfRefSetupMenuDelegate(view), WatchUi.SLIDE_UP);
}

function pushActivityMenu(view as KorfRefView) as Void {
    var menu = new WatchUi.Menu2({:title=>"Activiteit"});

    if (view.hasActivityRecording()) {
        menu.addItem(new WatchUi.MenuItem("Opslaan", view.activitySummary(), :saveActivity, null));
        menu.addItem(new WatchUi.MenuItem("Weggooien", null, :discardActivity, null));
    } else {
        menu.addItem(new WatchUi.MenuItem("Status", view.activitySummary(), :activityStatus, null));
    }

    WatchUi.pushView(menu, new $.KorfRefActivityMenuDelegate(view), WatchUi.SLIDE_UP);
}

function popToMatch(view as KorfRefView) as Void {
    view.ignoreNextStartRelease();
    WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    WatchUi.popView(WatchUi.SLIDE_DOWN);
}

class KorfRefMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as KorfRefView;

    public function initialize(view as KorfRefView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Lang.Symbol;

        if (id == :timeouts) {
            $.pushTimeoutsMenu(_view);
        } else if (id == :substitutions) {
            $.pushSubstitutionsMenu(_view);
        } else if (id == :setup) {
            $.pushSetupMenu(_view);
        } else if (id == :activity) {
            $.pushActivityMenu(_view);
        } else if (id == :undoLast) {
            _view.undoLast();
            _view.ignoreNextStartRelease();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :newMatch) {
            _view.newMatch();
            _view.ignoreNextStartRelease();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :exit) {
            _view.finishActivityRecordingForAppStop();
            System.exit();
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class KorfRefActivityMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as KorfRefView;

    public function initialize(view as KorfRefView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Lang.Symbol;

        if (id == :saveActivity) {
            _view.saveActivityRecording();
        } else if (id == :discardActivity) {
            _view.discardActivityRecording();
        }

        $.popToMatch(_view);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class KorfRefTimeoutsMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as KorfRefView;

    public function initialize(view as KorfRefView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Lang.Symbol;

        if (id == :homeTimeout) {
            _view.addTimeout($.TEAM_HOME);
        } else if (id == :homeTimeoutMinus) {
            _view.subtractTimeout($.TEAM_HOME);
        } else if (id == :awayTimeout) {
            _view.addTimeout($.TEAM_AWAY);
        } else if (id == :awayTimeoutMinus) {
            _view.subtractTimeout($.TEAM_AWAY);
        }

        $.popToMatch(_view);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class KorfRefSubstitutionsMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as KorfRefView;

    public function initialize(view as KorfRefView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Lang.Symbol;

        if (id == :homeSubstitution) {
            _view.addSubstitution($.TEAM_HOME);
        } else if (id == :homeSubstitutionMinus) {
            _view.subtractSubstitution($.TEAM_HOME);
        } else if (id == :awaySubstitution) {
            _view.addSubstitution($.TEAM_AWAY);
        } else if (id == :awaySubstitutionMinus) {
            _view.subtractSubstitution($.TEAM_AWAY);
        }

        $.popToMatch(_view);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class KorfRefSetupMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as KorfRefView;

    public function initialize(view as KorfRefView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Lang.Symbol;

        if (id == :preset4x10) {
            _view.applyPreset(4, 10);
        } else if (id == :preset2x25) {
            _view.applyPreset(2, 25);
        } else if (id == :preset2x30) {
            _view.applyPreset(2, 30);
        }

        $.popToMatch(_view);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
