// Lysview - online weather (the CMA GRAPES model of the China Meteorological Administration, through Open-Meteo), town search, and built-in Changzhou fuel ceiling prices. Nothing here is seen.
//
// A site is asked for with command 41, by its number; view/online.c has the unit let it through and tells so in `granted`. What leaves the car:
// a place rounded to a tenth of a degree (some 10 km) for the weather, and the name that is typed when a town is looked for.
// Built-in Changzhou fuel prices are used locally; UK retailer feeds are disabled.
import QtQuick 2.0

Item {
    id: online
    property int granted: 0
    property string at: ""                        // the car's position, two whole numbers as the unit has them; "": not known
    property string kept: ""                      // from the last time: latitude and longitude of the town | fuel | how `at` is to be read, -1: not known yet | the town's name
    property bool awake: false                    // the dashboard or one of the pages is on the screen
    property string page: ""                      // which of them
    property bool zh: true                        // bilingual UI flag from main.qml
    property string via: "https://"
    property string selectedFuel: "95"            // synced from plane.chosen[6] so fuel grade persists even before a town is chosen
    signal command(int what, int value)
    signal fuelPicked(string code)

    // as in view/online.c, from 1 (only 1 and 2 are queried; UK fuel sites 3..9 are disabled)
    property var sites: ["api.open-meteo.com", "geocoding-api.open-meteo.com", "storelocator.asda.com", "fuelprices.esso.co.uk", "www.sgnretail.uk", "fuel.motorfuelgroup.com", "api.sainsburys.co.uk", "www.bp.com", "jetlocal.co.uk"]

    // ---- built-in Changzhou, Jiangsu ceiling fuel prices (2026-12-24) ----
    property var cnPrices: [
        { code: "92", en: "92# Gasoline",        zh: "92# 汽油",  price: 7.77,  delta: -0.22 },
        { code: "95", en: "95# Gasoline",        zh: "95# 汽油",  price: 8.26,  delta: -0.23 },
        { code: "98", en: "98# Gasoline (ref)",  zh: "98# 汽油*", price: 10.33, delta: -0.23 },
        { code: "0",  en: "0# Diesel",           zh: "0# 柴油",   price: 7.42,  delta: -0.23 },
        { code: "89", en: "89# Gasoline",        zh: "89# 汽油",  price: 7.28,  delta: -0.20 }
    ]
    function isCnFuel(code) { return code === "92" || code === "95" || code === "98" || code === "0" || code === "89" }
    property string fuel: isCnFuel(selectedFuel) ? selectedFuel : (placed && isCnFuel(part[2]) ? part[2] : "95")
    property var currentFuelObj: {
        for (var i = 0; i < cnPrices.length; i++) if (cnPrices[i].code === fuel) return cnPrices[i]
        return cnPrices[1]
    }
    function setFuel(code) {
        if (!isCnFuel(code)) return
        fuelPicked(code)
        if (placed) keep(part[0], part[1], code, how, part[4])
    }
    function nextFuel() {
        var idx = 1
        for (var i = 0; i < cnPrices.length; i++) if (cnPrices[i].code === fuel) { idx = i; break }
        setFuel(cnPrices[(idx + 1) % cnPrices.length].code)
    }

    // ---- the place ----
    property var part: kept.split("|")
    property bool placed: part.length === 5
    property int how: placed ? Number(part[3]) : -1
    property var raw: at === "" ? [0, 0] : at.split(" ").map(Number)
    property var car: how >= 0 && (raw[0] || raw[1]) ? read(how) : null
    property real lat: car ? car[0] : placed ? Number(part[0]) : 0
    property real lon: car ? car[1] : placed ? Number(part[1]) : 0
    property string where: car ? (zh ? "当前位置" : "Where the car is") : placed ? part[4] : ""
    property string townLabel: placed ? part[4] : ""

    // In which unit the car tells its position, and which number is first, is written nowhere. So each way to read it is tried, and the one that
    // puts the car into the town that was chosen is right.
    property var units: [10000000, 1000000, 3600000, 3686400, 921600, 360000, 100000, 460800]
    function read(way) { var u = units[way >> 1]; return way & 1 ? [raw[1] / u, raw[0] / u] : [raw[0] / u, raw[1] / u] }
    function learn() {
        if (!placed || how >= 0 || !raw[0] && !raw[1]) return
        var best = -1, least = 0.35
        for (var i = 0; i < units.length * 2; i++) {
            var p = read(i), far = Math.max(Math.abs(p[0] - part[0]), Math.abs(p[1] - part[1]) * 0.6)
            if (far < least) { least = far; best = i }
        }
        if (best >= 0) { command(42, best); keep(part[0], part[1], fuel, best, part[4]) }
    }
    onRawChanged: learn()
    function keep(la, lo, f, way, name) {
        var s = [la, lo, f, way, String(name).replace(/\|/g, " ").slice(0, 60)].join("|")
        command(40, 0)
        for (var i = 0; i < s.length; i++) command(40, s.charCodeAt(i))
        command(40, -1)
        kept = s
    }
    function choose(town) { keep(town.latitude, town.longitude, fuel, -1, town.name); weather = null; failed = 0; learn(); soon.restart() }

    // ---- one question at a time ----
    property var jobs: []
    property var job: null
    function fetch(site, path, done) { jobs.push({ site: site, path: path, done: done, x: null }); next() }
    function next() {
        if (job || !jobs.length) return
        job = jobs.shift(); limit.restart(); command(41, job.site); go()
    }
    onGrantedChanged: go()
    function go() {
        if (!job || job.x || granted !== job.site) return
        var j = job, x = j.x = new XMLHttpRequest()
        x.onreadystatechange = function() { if (x.readyState === 4 && job === j) finish(x.status === 200 ? x.responseText : "") }
        x.open("GET", via + sites[j.site - 1] + j.path)
        x.send()
    }
    function finish(text) {
        var j = job, o = null
        job = null; limit.stop()
        try { if (text !== "") o = JSON.parse(text) } catch (e) {}
        j.done(o)
        if (jobs.length) next(); else if (!job) command(41, 0)
    }
    Timer { id: limit; interval: 25000; onTriggered: { var j = online.job; if (!j) return; online.finish(""); if (j.x) j.x.abort() } }

    // ---- the weather ----
    property var weather: null
    property double weatherOf: 0
    property var weatherAt: [0, 0]
    property double failed: 0
    property bool asking: false
    function known(v) { return typeof v === "number" }      // the model's data has gaps: nothing is shown for one, rather than a zero
    function look() {
        var now = Date.now()
        if (!awake || !placed) return
        if (asking || now - failed < 60000) return
        if (weather && now - weatherOf < 1800000 && Math.abs(lat - weatherAt[0]) < 0.15 && Math.abs(lon - weatherAt[1]) < 0.25) return
        asking = true
        var here = [lat, lon]
        fetch(1, "/v1/forecast?models=cma_grapes_global&latitude=" + lat.toFixed(1) + "&longitude=" + lon.toFixed(1) + "&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m"
              + "&hourly=temperature_2m,weather_code,precipitation,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum"
              + "&forecast_days=4&wind_speed_unit=mph&timezone=auto", function(o) {
            asking = false
            if (o && o.current && o.hourly && o.daily && known(o.current.temperature_2m) && known(o.current.weather_code)) { weather = o; weatherOf = Date.now(); weatherAt = here; failed = 0 }
            else failed = Date.now()
        })
    }
    onAwakeChanged: soon.restart()
    onPageChanged: soon.restart()
    onLatChanged: soon.restart()
    onLonChanged: soon.restart()
    Timer { id: soon; interval: 50; onTriggered: online.look() }
    Timer { interval: 20000; repeat: true; running: online.awake; onTriggered: online.look() }

    property string degrees: weather ? Math.round(weather.current.temperature_2m) + "°" : ""
    property bool hasTemp: weather !== null && weather.current !== undefined
    property int tempValue: hasTemp ? Math.round(weather.current.temperature_2m) : 0

    function kind(code, day) {
        if (code === 0) return day ? ["sun", zh ? "晴" : "Clear"] : ["moon", zh ? "晴" : "Clear"]
        if (code <= 2) return [day ? "partly" : "moon", code === 1 ? (zh ? "晴间多云" : "Mostly clear") : (zh ? "多云" : "Partly cloudy")]
        if (code === 3) return ["cloud", zh ? "阴" : "Cloudy"]
        if (code <= 48) return ["fog", zh ? "雾" : "Fog"]
        if (code <= 57) return ["rain", zh ? "毛毛雨" : "Drizzle"]
        if (code === 66 || code === 67) return ["rain", zh ? "冻雨" : "Freezing rain"]
        if (code <= 67) return ["rain", code === 61 ? (zh ? "小雨" : "Light rain") : code === 65 ? (zh ? "大雨" : "Heavy rain") : (zh ? "雨" : "Rain")]
        if (code <= 77) return ["snow", zh ? "雪" : "Snow"]
        if (code <= 82) return ["rain", zh ? "阵雨" : "Showers"]
        if (code <= 86) return ["snow", zh ? "阵雪" : "Snow showers"]
        return ["storm", zh ? "雷暴" : "Thunderstorm"]
    }
    property var sky: weather ? kind(weather.current.weather_code, weather.current.is_day) : ["partly", ""]
    property var hours: {
        var o = []
        if (!weather) return o
        var h = weather.hourly, first = weather.current.time.slice(0, 13)
        for (var i = 0; i < h.time.length && o.length < 7; i++) if (h.time[i].slice(0, 13) > first && known(h.temperature_2m[i]) && known(h.weather_code[i]))
            o.push([h.time[i].slice(11, 13), kind(h.weather_code[i], h.is_day[i])[0], Math.round(h.temperature_2m[i]) + "°", known(h.precipitation[i]) ? h.precipitation[i].toFixed(1) + "mm" : ""])
        return o
    }
    property var zhWeek: ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
    property var days: {
        var o = [], d = weather ? weather.daily : null
        for (var i = 1; d && i < d.time.length && i < 4; i++) {
            if (!known(d.weather_code[i]) || !known(d.temperature_2m_max[i]) || !known(d.temperature_2m_min[i])) continue
            var t = d.time[i].split("-")
            var dt = new Date(t[0], t[1] - 1, t[2])
            var name = i === 1 ? (zh ? "明天" : "Tomorrow") : (zh ? zhWeek[dt.getDay()] : Qt.formatDate(dt, "dddd"))
            o.push([name, kind(d.weather_code[i], 1), known(d.precipitation_sum[i]) ? (zh ? "降水 " : "Rain ") + d.precipitation_sum[i].toFixed(1) + "mm" : "", Math.round(d.temperature_2m_max[i]) + "° / " + Math.round(d.temperature_2m_min[i]) + "°"])
        }
        return o
    }
}
