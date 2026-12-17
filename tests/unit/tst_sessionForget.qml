import QtQuick
import QtTest
import "../../contents/ui/session" as Parts
import "../../contents/code/kimaiApi.js" as KimaiApi
import "../../contents/code/filmDaySync.js" as FilmDaySync

/**
 * Another profile or account (generation changes): what a part holds for the old one is
 * gone, and an answer asked before is dropped. Fake sessions with a tracker that answers on command.
 */
TestCase {
    name: "SessionForget"

    property var held: []

    Component {
        id: fixture
        QtObject {
            id: fake
            property var tracker: QtObject {
                function hold(args) { held.push(args[args.length - 1]) }
                function loadActivities(url, token, projectId, cb) { hold([cb]) }
                function fetchRecentTimesheets(url, token, count, cb) { hold([cb]) }
                function detectMileage(url, token, options, cb) { hold([cb]) }
                function fetchMileageMeta(url, token, cb) { hold([cb]) }
                function fetchVehicles(url, token, cb) { hold([cb]) }
                function fetchTripSuggestions(url, token, range, cb) { hold([cb]) }
                function detectDrehzettel(url, token, options, cb) { hold([cb]) }
                function fetchTimesheetsRange(url, token, begin, end, cb) { }
                function patchTimesheet(url, token, id, fields, cb) { hold([cb]) }
                function putFilmDay(url, token, projectId, date, patch, cb) { hold([cb]) }
            }
            function entriesWritten() { }
            property var connection: QtObject {
                property bool configured: true
                property int generation: 0
                property var capabilities: ({ mileage: true, drehzettelApi: true, filmDays: true })
                property string url: "https://k"
                property string token: "t"
                property var profile: ({ id: "p1" })
                property var tracker: fake.tracker
                function current(cb) { const g = generation; return function(r) { if (g === generation) { cb(r) } } }
            }
            property var settings: QtObject {
                property bool showTrips: true
                property int recentCount: 5
                property string pluginProbesJson: ""
                function mergeMaps(map) { }
            }
            property var favorites: QtObject { function resolve() { } }
            property var recent: QtObject { function rehydrate() { } }
            property var totals: QtObject { function rehydrate() { } }
            property var timer: QtObject { property bool tracking: false; property var active: null; property real elapsedSeconds: 0 }
            property var sync: QtObject { property bool offline: false; property int unsynced: 0 }
            property var catalog: Parts.SessionCatalog { session: fake }
            property var recentPart: Parts.SessionRecent { session: fake }
            property var totalsPart: Parts.SessionTotals { session: fake }
            property var trips: Parts.SessionTrips { session: fake }
            property var filmDay: Parts.SessionFilmDay { session: fake }
        }
    }

    function init() {
        held = []
    }

    function make() {
        return createTemporaryObject(fixture, this)
    }

    function test_catalog_forgets_the_old_profile() {
        const f = make()
        const cat = f.catalog
        cat.projects = [{ id: 1, name: "Old" }]
        cat.customers = [{ id: 2 }]
        cat.customersById = { "2": { id: 2 } }
        cat.activities = [{ id: 3 }]
        cat.activitiesByProject = { "1": [{ id: 3, name: "Old" }] }
        cat.loaded = true
        f.connection.generation++
        compare(cat.projects.length, 0)
        compare(cat.customers.length, 0)
        compare(Object.keys(cat.customersById).length, 0)
        compare(cat.activities.length, 0)
        compare(Object.keys(cat.activitiesByProject).length, 0)
        verify(!cat.loaded)
    }

    // The project has the same id in the new profile: its picker must not show the old activities.
    function test_late_project_activities_are_dropped() {
        const f = make()
        let model = null
        f.catalog.loadActivities(1, function(m) { model = m })
        f.connection.generation++
        held[0]({ ok: true, data: [{ id: 3, name: "Old" }] })
        compare(Object.keys(f.catalog.activitiesByProject).length, 0)
        compare(model, null)
    }

    function test_recent_forgets_the_old_profile() {
        const f = make()
        f.recentPart.list = [{ id: 1 }]
        f.recentPart.loaded = true
        f.connection.generation++
        compare(f.recentPart.list.length, 0)
        verify(!f.recentPart.loaded)
    }

    function test_totals_forget_the_old_profile() {
        const f = make()
        const t = f.totalsPart
        t.todaySeconds = 60
        t.weekSeconds = 600
        t.weekTargetSeconds = 1000
        t.hasWorkContract = true
        t.todayEntries = [{ id: 1 }]
        t.weekEntries = [{ id: 1 }]
        t.absences = [{ id: 1 }]
        t.memo = { user: { id: 9 }, key: "old" }
        f.connection.generation++
        compare(t.todaySeconds, 0)
        compare(t.weekSeconds, 0)
        compare(t.weekTargetSeconds, 0)
        verify(!t.hasWorkContract)
        compare(t.todayEntries.length, 0)
        compare(t.weekEntries.length, 0)
        compare(t.absences.length, 0)
        compare(t.memo.user, undefined)
    }

    function test_trips_forget_the_old_profile() {
        const f = make()
        f.trips.state = KimaiApi.PluginState.PRESENT
        f.trips.ping = { permissions: { view: true } }
        f.trips.meta = { a: 1 }
        f.trips.vehicles = [{ id: 1 }]
        f.connection.generation++
        compare(f.trips.state, KimaiApi.PluginState.UNKNOWN)
        compare(f.trips.ping, null)
        compare(f.trips.meta, null)
        compare(f.trips.vehicles.length, 0)
    }

    function test_late_trip_probe_is_dropped() {
        const f = make()
        f.trips.resolve(0)
        f.connection.generation++
        held[0]({ state: KimaiApi.PluginState.PRESENT, data: { permissions: { view: true } }, cacheEntry: null })
        compare(f.trips.state, KimaiApi.PluginState.UNKNOWN)
        compare(f.trips.ping, null)
    }

    function test_late_trip_suggestions_are_dropped() {
        const f = make()
        let got = null
        f.trips.fetchSuggestions(function(r) { got = r })
        f.connection.generation++
        held[0]({ ok: true, data: [{ id: 1 }] })
        compare(got, null)
    }

    function test_film_day_forgets_the_old_profile() {
        const f = make()
        const fd = f.filmDay
        fd.mode = FilmDaySync.Mode.SERVER
        fd.ping = { a: 1 }
        fd.dayTimesheet = { id: 1 }
        fd.dayServer = { id: 2 }
        fd.dayMode = FilmDaySync.Mode.SERVER
        fd.noteEntry = { id: 1 }
        fd.savedNote = "old"
        fd.loading = true
        f.connection.generation++
        compare(fd.mode, FilmDaySync.Mode.NO_PLUGIN)
        compare(fd.ping, null)
        compare(fd.dayTimesheet, null)
        compare(fd.dayServer, null)
        compare(fd.dayMode, "")
        compare(fd.noteEntry, null)
        compare(fd.savedNote, "")
        verify(!fd.loading)
    }

    // The probe the view waits for never answers for the new profile: no loading state stays.
    function test_late_film_probe_is_dropped_and_loading_ends() {
        const f = make()
        let opened = false
        f.filmDay.openView(0, new Date(), function() { return null }, false, function() { opened = true }, null)
        verify(f.filmDay.loading)
        f.connection.generation++
        held[0]({ state: KimaiApi.PluginState.FORBIDDEN, data: null, cacheEntry: null })
        compare(f.filmDay.mode, FilmDaySync.Mode.NO_PLUGIN)
        verify(!f.filmDay.loading)
        verify(!opened)
    }

    // A save answered after the switch must not become what the new profile's next save compares with.
    function test_late_film_day_saves_leave_no_state() {
        const f = make()
        const fd = f.filmDay
        fd.mode = FilmDaySync.Mode.SERVER
        fd.dayMode = FilmDaySync.Mode.SERVER
        fd.dayServer = { id: 2, breakMinutes: 30 }
        fd.noteEntry = { id: 1 }
        let answered = 0
        fd.saveNote("old note", function() { answered++ })
        fd.saveExtras({ projectId: 1, date: new Date(), fields: { breakMinutes: 45 } }, function() { answered++ }, function() { })
        compare(held.length, 2)
        f.connection.generation++
        held[0]({ ok: true, data: { id: 1, description: "old note" } })
        held[1]({ ok: true, data: { id: 2 } })
        compare(answered, 2, "the view still hears of its save")
        compare(fd.savedNote, "")
        compare(fd.dayServer, null)
    }
}
