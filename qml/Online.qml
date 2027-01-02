// Lysview - online weather (the CMA GRAPES model of the China Meteorological Administration, through Open-Meteo), town search, and the fuel ceiling prices of the town's province (Eastmoney's table). Nothing here is seen.
//
// A site is asked for with command 41, by its number; view/online.c has the unit let it through and tells so in `granted`. What leaves the car:
// a place rounded to a tenth of a degree (some 10 km) for the weather, and the name that is typed when a town is looked for.
// The fuel question carries nothing about the car.
import QtQuick 2.0

Item {
    id: online
    property int granted: 0
    property string at: ""                        // the car's position, two whole numbers as the unit has them; "": not known
    property string kept: ""                      // from the last time: latitude and longitude of the town | fuel | how `at` is to be read, -1: not known yet | the town's name | its province
    property bool awake: false                    // the dashboard or one of the pages is on the screen
    property string page: ""                      // which of them
    property bool zh: true                        // bilingual UI flag from main.qml
    property string via: "https://"
    property string selectedFuel: "95"            // synced from plane.chosen[6] so fuel grade persists even before a town is chosen
    signal command(int what, int value)
    signal fuelPicked(string code)

    // as in view/online.c, from 1
    property var sites: ["api.open-meteo.com", "geocoding-api.open-meteo.com", "datacenter-web.eastmoney.com"]

    // ---- fuel prices: the ceiling prices of the province of the chosen town. Shown: the newest that has come, now or on an earlier start ----
    // by the number that the town search has for a province; the names are those of Eastmoney's table
    property var provinces: ({
        2038349: ["北京", "Beijing"], 1796231: ["上海", "Shanghai"], 1792943: ["天津", "Tianjin"], 1814905: ["重庆", "Chongqing"], 1808773: ["河北", "Hebei"],
        1795912: ["山西", "Shanxi"], 2035607: ["内蒙古", "Inner Mongolia"], 2036115: ["辽宁", "Liaoning"], 2036500: ["吉林", "Jilin"], 2036965: ["黑龙江", "Heilongjiang"],
        1806260: ["江苏", "Jiangsu"], 1784764: ["浙江", "Zhejiang"], 1818058: ["安徽", "Anhui"], 1811017: ["福建", "Fujian"], 1806222: ["江西", "Jiangxi"],
        1796328: ["山东", "Shandong"], 1808520: ["河南", "Henan"], 1806949: ["湖北", "Hubei"], 1806691: ["湖南", "Hunan"], 1809935: ["广东", "Guangdong"],
        1809867: ["广西", "Guangxi"], 1809054: ["海南", "Hainan"], 1794299: ["四川", "Sichuan"], 1809445: ["贵州", "Guizhou"], 1785694: ["云南", "Yunnan"],
        1279685: ["西藏", "Tibet"], 1796480: ["陕西", "Shaanxi"], 1810676: ["甘肃", "Gansu"], 1280239: ["青海", "Qinghai"], 1799355: ["宁夏", "Ningxia"], 1529047: ["新疆", "Xinjiang"]
    })
    property var jiangsu: ["南京", "无锡", "徐州", "常州", "苏州", "南通", "连云港", "淮安", "盐城", "扬州", "镇江", "泰州", "宿迁",
                           "Nanjing", "Wuxi", "Xuzhou", "Changzhou", "Suzhou", "Nantong", "Lianyungang", "Huai", "Yancheng", "Yangzhou", "Zhenjiang", "Suqian"]
    // the table's name for it; "": a place it has no prices for, or a town that was chosen before provinces were kept
    property string province: {
        if (!placed) return "江苏"
        if (part.length > 5) return part[5]
        for (var i = 0; i < jiangsu.length; i++) if (part[4].indexOf(jiangsu[i]) === 0) return "江苏"
        return ""
    }
    property string provinceName: {                       // as it is shown
        if (zh) return province
        for (var id in provinces) if (provinces[id][0] === province) return provinces[id][1]
        return ""
    }
    property string fuelPlace: zh ? (townLabel.indexOf(province) === 0 ? townLabel : province + townLabel) || "未知地区"
                                  : [townLabel, townLabel.indexOf(provinceName) === 0 ? "" : provinceName].filter(Boolean).join(", ")

    property var grades: ["92", "95", "0", "89"]
    property var gradeNames: ({ "92": ["92# Gasoline", "92# 汽油"], "95": ["95# Gasoline", "95# 汽油"], "0": ["0# Diesel", "0# 柴油"], "89": ["89# Gasoline", "89# 汽油"] })
    // a date, and of each grade the price and its change; a grade that a province does not have is left out
    property var fuelFirst: ({ "江苏": { date: "2026-12-25", p: { "89": [7.28, -0.20], "92": [7.77, -0.22], "95": [8.26, -0.23], "0": [7.42, -0.23] } } })
    property var fuelSaved: ({})                          // of one province, by its name, as the two others
    property var fuelTable: ({})                          // all that came
    property var fuelData: {                              // null: nothing for this province yet
        var all = [fuelFirst[province], fuelSaved[province], fuelTable[province]], best = null
        for (var i = 0; i < 3; i++) if (all[i] && (!best || all[i].date >= best.date)) best = all[i]
        return best
    }
    property var cnPrices: {
        var o = []
        for (var i = 0; i < grades.length; i++) {
            var g = grades[i], has = fuelData ? fuelData.p[g] : g === "89" ? null : [NaN, NaN]
            if (has) o.push({ code: g, en: gradeNames[g][0], zh: gradeNames[g][1], price: has[0], delta: has[1] })
        }
        return o
    }
    function money(price) { return isNaN(price) ? "--" : price.toFixed(2) }
    function isCnFuel(code) { return code === "92" || code === "95" || code === "0" || code === "89" }
    property string fuelWish: isCnFuel(selectedFuel) ? selectedFuel : (placed && isCnFuel(part[2]) ? part[2] : "95")
    property var currentFuelObj: {
        var usual = cnPrices[0]
        for (var i = 0; i < cnPrices.length; i++) { if (cnPrices[i].code === fuelWish) return cnPrices[i]; if (cnPrices[i].code === "95") usual = cnPrices[i] }
        return usual
    }
    property string fuel: currentFuelObj.code             // some provinces have no 89

    function sensible(price) { return price > 3 && price < 20 }
    function readFuel(o) {                                // Eastmoney's answer, newest first: by province; null: not to be used
        var rows = o && o.result ? o.result.data : null, seen = {}, all = {}, n = 0
        for (var i = 0; rows && i < rows.length; i++) {
            var r = rows[i], name = String(r.CITYNAME), date = String(r.DIM_DATE).slice(0, 10), p = {}
            if (seen[name]) continue
            seen[name] = true
            for (var g = 0; g < grades.length; g++) {
                var price = r["V" + grades[g]], change = r["ZDE" + grades[g]]
                if (typeof price === "number" && sensible(price)) p[grades[g]] = [price, typeof change === "number" ? change : 0]
            }
            if (!/^\d{4}-\d\d-\d\d$/.test(date) || !p["92"] || !p["95"] || p["92"][0] >= p["95"][0]) continue
            all[name] = { date: date, p: p }; n++
        }
        return n ? all : null
    }

    // kept on the car: date|89|92|95|0|province, each "price,change" or "-"; before 2.4.0 without the province, which was Jiangsu
    property var keptOrder: ["89", "92", "95", "0"]
    property string fuelKept: ""
    onFuelKeptChanged: {
        var a = fuelKept.split("|"), p = {}, o = {}
        if (a.length !== 5 && a.length !== 6) return
        for (var g = 0; g < 4; g++) {
            if (a[g + 1] === "-") continue
            var q = a[g + 1].split(",")
            if (!sensible(Number(q[0])) || isNaN(Number(q[1]))) return
            p[keptOrder[g]] = [Number(q[0]), Number(q[1])]
        }
        o[a.length === 6 ? a[5] : "江苏"] = { date: a[0], p: p }
        fuelSaved = o
    }
    function keepFuel() {                                 // what has come for this province, for the next start
        var d = fuelTable[province]
        if (!d) return
        var s = d.date
        for (var g = 0; g < 4; g++) { var v = d.p[keptOrder[g]]; s += "|" + (v ? v[0].toFixed(2) + "," + v[1].toFixed(2) : "-") }
        s += "|" + province
        command(46, 0)
        for (var i = 0; i < s.length; i++) command(46, s.charCodeAt(i))
        command(46, -1)
    }
    onProvinceChanged: keepFuel()

    property double fuelOf: 0                             // when it last came
    property double fuelFailed: 0
    property bool fuelAsking: false
    property bool fuelWanted: true                        // the tile is on the home page
    function lookFuel() {
        var now = Date.now()
        if (!awake || !(fuelWanted || page === "fuel") || fuelAsking || now - fuelFailed < 120000 || now - fuelOf < 10800000) return
        fuelAsking = true
        fetch(3, "/api/data/v1/get?reportName=RPTA_WEB_YJ_JH&columns=ALL&sortColumns=DIM_DATE&sortTypes=-1&pageNumber=1&pageSize=100&source=WEB", function(o) {
            fuelAsking = false
            var d = readFuel(o)
            if (d) { fuelTable = d; keepFuel(); fuelOf = Date.now(); fuelFailed = 0 }
            else fuelFailed = Date.now()
        })
    }
    function setFuel(code) {
        if (!isCnFuel(code)) return
        fuelPicked(code)
        if (placed) keep(part[0], part[1], code, how, part[4], province)
    }
    function nextFuel() {
        var idx = 1
        for (var i = 0; i < cnPrices.length; i++) if (cnPrices[i].code === fuel) { idx = i; break }
        setFuel(cnPrices[(idx + 1) % cnPrices.length].code)
    }

    // ---- the place ----
    property var part: kept.split("|")
    property bool placed: part.length === 5 || part.length === 6      // the province is there since 2.4.0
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
        if (best >= 0) { command(42, best); keep(part[0], part[1], fuelWish, best, part[4], province) }
    }
    onRawChanged: learn()
    function keep(la, lo, f, way, name, prov) {
        var s = [la, lo, f, way, String(name).replace(/\|/g, " ").slice(0, 60), prov].join("|")
        command(40, 0)
        for (var i = 0; i < s.length; i++) command(40, s.charCodeAt(i))
        command(40, -1)
        kept = s
    }
    function choose(town) { var its = provinces[town.admin1_id]; keep(town.latitude, town.longitude, fuelWish, -1, town.name, its ? its[0] : ""); weather = null; failed = 0; fuelFailed = 0; learn(); soon.restart() }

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
              + "&forecast_days=4&wind_speed_unit=kmh&timezone=auto", function(o) {
            asking = false
            if (o && o.current && o.hourly && o.daily && known(o.current.temperature_2m) && known(o.current.weather_code)) { weather = o; weatherOf = Date.now(); weatherAt = here; failed = 0 }
            else failed = Date.now()
        })
    }
    onAwakeChanged: soon.restart()
    onPageChanged: soon.restart()
    onLatChanged: soon.restart()
    onLonChanged: soon.restart()
    Timer { id: soon; interval: 50; onTriggered: { online.look(); online.lookFuel() } }
    Timer { interval: 20000; repeat: true; running: online.awake; onTriggered: { online.look(); online.lookFuel() } }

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
