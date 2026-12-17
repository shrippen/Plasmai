import QtQml
import "../../code/entityPickers.js" as Pickers
import "../../code/timesheetFields.js" as Fields
import "../../code/catalogCache.js" as CatalogCache
import "../../code/platform.js" as Platform
import "../../code/timeTracker.js" as TimeTracker

/**
 * Customers, projects and activities of the active profile, and the
 * picker models built from them.
 *
 *   refresh() ─┬─ loadProjects ──────▶ projects ─┐
 *              ├─ loadCustomers ─────▶ customers ├─▶ [useCache: catalog-cache.json]
 *              └─ loadAllActivities ─▶ activities┘
 *   loadActivities(project) ─▶ activitiesByProject[project] ─▶ picker model
 *   all three answered ─▶ names filled in again (recent, timer, totals) ─▶ updated()
 *
 * The settings dialog's Favorites page reads a profile it has not opened:
 *   cached(id) │ loadFile[Text]() ─▶ keep(payload) │ fetchFor(p) ─▶ stored for the widget
 */
QtObject {
    id: catalog

    property QtObject session: null

    /**
     * Widget: keep a fresh catalog in CatalogCache (and catalog-cache.json for
     * the Favorites settings) instead of fetching it on every refresh.
     */
    property bool useCache: false

    property var projects: []
    property var customers: []
    property var customersById: ({})
    /** The whole activity catalog (loadActivities needs a project). */
    property var activities: []
    property var activitiesByProject: ({})
    /** The first answer of this profile's catalog is in (views show loading rows before). */
    property bool loaded: false

    /** SearchableCombo-shaped project items for every picker. */
    readonly property var projectPickerModel: Pickers.projectPickerItems(projects, customers)

    onProjectsChanged: session.favorites.resolve()
    onActivitiesChanged: session.favorites.resolve()
    onActivitiesByProjectChanged: session.favorites.resolve()

    /** A full catalog answer is in; the other parts show its names already. */
    signal updated()

    function refresh() {
        const c = session.connection
        const profileId = c.profile ? c.profile.id : ""
        if (useCache && CatalogCache.isFresh(profileId, c.url) && projects.length > 0) {
            loaded = true
            return
        }

        // Three answers; a cache write needs all of them from the server.
        let waiting = 3
        let fromServer = true
        function done(result) {
            fromServer = fromServer && result.ok && !result.offline
            waiting--
            if (waiting > 0) {
                return
            }
            loaded = true
            refill()
            updated()
            if (!useCache || !fromServer) {
                return
            }
            CatalogCache.storeEntities(profileId, customers, projects, activities, c.url)
            Platform.saveCatalog(session.dataSource, CatalogCache.exportPayload())
        }

        // c.current: answers for the previous profile are dropped (this load then never ends).
        c.tracker.loadProjects(c.url, c.token, c.current(function(result) {
            if (result.ok) {
                projects = result.data || []
            }
            done(result)
        }))
        c.tracker.loadCustomers(c.url, c.token, c.current(function(result) {
            if (result.ok) {
                customers = result.data || []
                customersById = indexById(customers)
            }
            done(result)
        }))
        if (typeof c.tracker.loadAllActivities !== "function") {
            done({ ok: true })
            return
        }
        c.tracker.loadAllActivities(c.url, c.token, c.current(function(result) {
            if (result.ok) {
                activities = result.data || []
            }
            done(result)
        }))
    }

    /** Another profile or account: its catalog is not the old one's (the next refresh loads it). */
    function forget() {
        projects = []
        customers = []
        customersById = ({})
        activities = []
        activitiesByProject = ({})
        loaded = false
    }

    /** The next refresh asks the server, not the cache (a reload, a new project). */
    function invalidate() {
        CatalogCache.clear()
    }

    /** Entries loaded before the catalog get their names now, not on the next refresh. */
    function refill() {
        session.recent.rehydrate()
        session.totals.rehydrate()
        if (session.timer.active) {
            session.timer.apply(hydrate([session.timer.active])[0])
        }
    }

    function projectById(projectId) {
        if (!projectId) {
            return null
        }
        for (let i = 0; i < projects.length; i++) {
            if (String(projects[i].id) === String(projectId)) {
                return projects[i]
            }
        }
        return null
    }

    /** Loads (and caches) project-scoped activities, then hands back a picker model. */
    function loadActivities(projectId, callback) {
        if (!projectId) {
            callback(Pickers.activityPickerItems(activities, null, null, customersById))
            return
        }
        const cached = activitiesByProject[String(projectId)]
        if (cached) {
            callback(Pickers.activityPickerItems(cached, projectId, projectById(projectId), customersById))
            return
        }
        const c = session.connection
        // c.current: an answer for the previous profile is dropped (the same project id may exist there).
        c.tracker.loadActivities(c.url, c.token, projectId, c.current(function(result) {
            if (!result.ok) {
                callback(Pickers.activityPickerItems(activities, projectId, projectById(projectId), customersById))
                return
            }
            const copy = Object.assign({}, activitiesByProject)
            copy[String(projectId)] = result.data || []
            activitiesByProject = copy
            callback(Pickers.activityPickerItems(result.data || [], projectId, projectById(projectId), customersById))
        }))
    }

    /** Project, activity and customer objects filled in from the catalog. */
    function hydrate(list) {
        return Fields.hydrateTimesheets(list || [], projects, activities, activitiesByProject)
    }

    /** The catalogs timerSession.js reads. */
    function catalogs() {
        return { projects: projects, activities: activities, activitiesByProject: activitiesByProject, customersById: customersById }
    }

    // ── Settings dialog (Favorites): a profile this session has not opened ──

    /** The catalog of profileId from this server kept in memory (a payload with its profileId), or null. */
    function cached(profileId, url) {
        return CatalogCache.hasCatalog(profileId, url) ? CatalogCache.exportPayload() : null
    }

    /** catalog-cache.json as text ("" when missing), for parsing off the UI thread. */
    function loadFileText() {
        return Platform.loadCatalogText(session.dataSource)
    }

    /** catalog-cache.json, parsed (null when missing). */
    function loadFile() {
        return Platform.loadCatalog(session.dataSource)
    }

    /** A stored payload ({ customers, projects, activities, … }) kept in memory. */
    function keep(payload) {
        CatalogCache.hydrate(payload)
    }

    property int fetchCount: 0

    /**
     * Customers, projects and activities of `p` with its stored token, then stored for
     * the widget. steps: noToken(), failed(), projects(customers, projects),
     * activitiesLoading(), activities(list) (stored; null: the provider has no full list).
     */
    function fetchFor(p, steps) {
        // Only the latest fetch counts: the answer of an older one is dropped (steps and store).
        const mine = ++fetchCount
        const current = function() { return mine === fetchCount }
        Platform.loadToken(session.dataSource, p.id).then(function(token) {
            if (!current()) {
                return
            }
            if (!token) {
                steps.noToken()
                return
            }
            const api = TimeTracker.applySession(p.provider || TimeTracker.PROVIDER_KIMAI, p)
            const url = TimeTracker.resolveUrl(p)
            api.loadCustomers(url, token, function(customersResult) {
                if (!current()) {
                    return
                }
                const found = customersResult.ok ? (customersResult.data || []) : []
                api.loadProjects(url, token, function(result) {
                    if (!current()) {
                        return
                    }
                    if (!result.ok) {
                        steps.failed()
                        return
                    }
                    const list = result.data || []
                    steps.projects(found, list)
                    function store(acts) {
                        if (!current()) {
                            return
                        }
                        CatalogCache.storeEntities(p.id, found, list, acts || [], url)
                        Platform.saveCatalog(session.dataSource, CatalogCache.exportPayload())
                        steps.activities(acts)
                    }
                    if (typeof api.loadAllActivities !== "function") {
                        store(null)
                        return
                    }
                    steps.activitiesLoading()
                    api.loadAllActivities(url, token, function(actResult) {
                        store(actResult.ok ? (actResult.data || []) : [])
                    })
                })
            })
        })
    }

    /** Activities of one project of `p`; callback(result), null without a token. */
    function activitiesFor(p, projectId, callback) {
        Platform.loadToken(session.dataSource, p.id).then(function(token) {
            if (!token) {
                callback(null)
                return
            }
            const api = TimeTracker.applySession(p.provider || TimeTracker.PROVIDER_KIMAI, p)
            api.loadActivities(TimeTracker.resolveUrl(p), token, projectId, callback)
        })
    }

    function indexById(list) {
        const out = {}
        for (let i = 0; i < list.length; i++) {
            out[String(list[i].id)] = list[i]
        }
        return out
    }

    Component.onCompleted: session.connection.generationChanged.connect(forget)
}
