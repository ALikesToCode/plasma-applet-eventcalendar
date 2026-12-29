import QtQuick
import QtTest
import "../package/contents/ui" as UI
import "../package/contents/ui/weather/WeatherApi.js" as WeatherApi

// Run: qmltestrunner -input tests/tst_weather_meteogram_startup.qml (Qt 6)
TestCase {
	id: testCase
	name: "WeatherMeteogramStartup"
	when: windowShown

	QtObject {
		id: logger
		function debug() {}
		function debugJSON() {}
		function log() {}
		function logJSON() {}
	}
	function i18n(text, status) { return status ? text.replace("%1", status) : text }
	function i18nc(context, text) { return text }

	property var originalDaily: WeatherApi.updateDailyWeather
	property var originalHourly: WeatherApi.updateHourlyWeather
	property int dailyCalls: 0
	property int hourlyCalls: 0
	property bool rateLimited: false
	property bool delayDaily: false
	property var pendingDaily
	property bool delayHourly: false
	property var pendingHourly
	property int temperature: 10

	function replyHourly(callback, temp) {
		const list = [temp, temp + 2, temp + 4].map(function(value, index) {
			return { dt: 1798459200 + index * 10800, temp: value, description: "Clear", precipitation: 0 }
		})
		callback(null, { list: list }, { status: 200 })
	}

	// Stub the shared API before creating Logic, whose poll timer starts immediately.
	function initTestCase() {
		WeatherApi.updateDailyWeather = function(config, callback) {
			dailyCalls++
			if (rateLimited) callback("HTTP Error 429", null, { status: 429 })
			else if (delayDaily) pendingDaily = callback
			else callback(null, { list: [] }, { status: 200 })
		}
		WeatherApi.updateHourlyWeather = function(config, callback) {
			hourlyCalls++
			if (rateLimited) callback("HTTP Error 429", null, { status: 429 })
			else if (delayHourly) pendingHourly = callback
			else replyHourly(callback, temperature)
		}
	}

	function cleanupTestCase() {
		WeatherApi.updateDailyWeather = originalDaily
		WeatherApi.updateHourlyWeather = originalHourly
	}

	function init() {
		dailyCalls = hourlyCalls = 0
		rateLimited = delayDaily = delayHourly = false
		pendingDaily = pendingHourly = null
		temperature = 10
	}

	function findItem(item, matches) {
		if (matches(item)) return item
		for (const child of item.children) {
			const found = findItem(child, matches)
			if (found) return found
		}
		return null
	}

	// Supply the applet context for the real Logic and lazily created PopupView.
	Component {
		id: harnessComponent

		Item {
			id: root
			width: 800
			height: 500

			property bool initialShowMeteogram: true
			property Item fullRepresentationItem: popupLoader.item
			property alias logic: logic
			property alias config: configObj
			property alias popupLoader: popupLoader
			property alias eventModel: eventModel
			property alias agendaModel: agendaModel

			QtObject {
				id: configObj
				property int eventsPollInterval: 60
				property string weatherService: "OpenWeatherMap"
				property string openWeatherMapAppId: "synthetic-app-id"
				property string openWeatherMapCityId: "12345"
				property string weatherCanadaCityId: ""
				property string weatherUnits: "metric"
				property bool widgetShowMeteogram: root.initialShowMeteogram
				property bool widgetShowTimer: false
				property bool widgetShowAgenda: true
				property bool widgetShowCalendar: true
				property bool twoColumns: true
				property int topRowHeight: 100
				property int bottomRowHeight: 400
				property int monthHeightSingleColumn: 250
				property int leftColumnWidth: 400
				property int rightColumnWidth: 400
				property int meteogramHours: 9
				property bool showOutlines: false
				property int firstDayOfWeek: -1
				property bool monthShowBorder: false
				property bool monthShowWeekNumbers: false
				property bool monthHighlightCurrentDayWeek: false
				property string monthDayDoubleClick: ""
				property bool agendaBreakupMultiDayEvents: true
				property bool agendaNewEventRememberCalendar: false
				property string agendaNewEventLastCalendarId: ""
				property string accessToken: ""
				property string access_token: ""
				property var calendarIdList: []
				property var enabledCalendarPlugins: []
				property var tasklistIdList: []
				property string googleAccounts: ""
				property string googleActiveAccountId: ""
				property string googleEventClickAction: ""
				property string monthEventBadgeType: "theme"
				property bool monthTodayStyle: false
				property bool timerRepeats: false
				property bool timerSfxEnabled: false
			}

			QtObject {
				id: plasmoid
				property var configuration: configObj
				property var screenGeometry: ({ width: 1920, height: 1080 })
			}

			QtObject {
				id: appletConfig
				property bool clock24h: true
				property color meteogramTextColor: "#ffffff"
				property color meteogramScaleColor: "#888888"
				property color meteogramPositiveTempColor: "#ff0000"
				property color meteogramNegativeTempColor: "#0000ff"
				property color meteogramPrecipitationRawColor: "#00aaff"
				property color meteogramPrecipitationColor: "#00aaff"
				property color meteogramPrecipitationTextColor: "#ffffff"
				property color meteogramPrecipitationTextOutlineColor: "#000000"
				property color meteogramIconColor: "#ffffff"
				property int meteogramIconSize: 24
				property int meteogramColumnWidth: 32
				property color agendaInProgressColor: "#ff0000"
				property int agendaDaySpacing: 4
				property int timerClockFontHeight: 24
			}

			QtObject {
				id: networkMonitor
				property bool isConnected: true
			}

			QtObject {
				id: timeModel
				property var currentTime: new Date(2026, 11, 28, 12, 0, 0)
				signal loaded()
				signal dateChanged()
			}

			QtObject {
				id: timerModel
				property int secondsLeft: 0
				property bool running: false
				property int defaultDuration: 60
				property bool isSetTimerViewVisible: false
				function formatTimer(seconds) {
					return "0:00"
				}
			}

			QtObject {
				id: eventModel
				property var eventsData: ({ items: [] })
				signal error(string msg, int errorType)
				signal calendarFetched(string calendarId, var data)
				signal allDataFetched()
				signal eventCreated(string calendarId, var data)
				signal eventUpdated(string calendarId, string eventId, var data)
				signal eventDeleted(string calendarId, string eventId, var data)
				function fetchAll(min, max) {}
				function getCalendarList() { return [] }
				function createEvent(calendarId, date, text) {}
			}

			ListModel {
				id: agendaModel
				property var currentMonth: new Date(2026, 11, 1)
				property var visibleDateMin: new Date(2026, 11, 1)
				property var visibleDateMax: new Date(2026, 11, 31)
				property bool showDailyWeather: false
				property bool populating: false
				function getDateRange(m) { return { min: visibleDateMin, max: visibleDateMax } }
				function parseGCalEvents(data) {}
				function parseWeatherForecast(data) {}
			}

			UI.Logic {
				id: logic
			}

			Loader {
				id: popupLoader
				active: false
				sourceComponent: UI.PopupView {
					eventModel: root.eventModel
					agendaModel: root.agendaModel
				}
			}

			function openPopup() {
				popupLoader.active = true
				logic.updateWeather()
				const graph = findItem(popupLoader.item, item => Array.isArray(item.gridData))
				verify(graph !== null, "The popup must contain the hourly chart")
				return graph
			}
		}
	}

	function start(enabled) {
		const applet = createTemporaryObject(harnessComponent, testCase, { initialShowMeteogram: enabled })
		verify(applet !== null)
		tryCompare(testCase, "dailyCalls", 1)
		compare(hourlyCalls, enabled ? 1 : 0)
		verify(applet.logic.lastForecastAt !== null)
		compare(applet.logic.popup, null)
		return applet
	}

	function verifyNoRefetch(applet, expectedHourly) {
		tryCompare(applet.logic, "weatherUpdatePending", false)
		compare(dailyCalls, 1)
		compare(hourlyCalls, expectedHourly)
	}

	function test_firstOpenAndRecreatedPopupUseCachedForecast() {
		const applet = start(true)
		const graph = applet.openPopup()
		verify(graph.parent.populated)
		compare(graph.gridData[0].y, 10)
		compare(graph.gridData[1].y, 10)
		compare(graph.gridData[2].y, 12)
		verifyNoRefetch(applet, 1)

		applet.popupLoader.active = false
		compare(applet.logic.popup, null)
		compare(applet.openPopup().gridData[0].y, 10)
		verifyNoRefetch(applet, 1)
	}

	function test_hourlyResponseAfterOpen() {
		delayHourly = true
		const applet = start(true)
		const graph = applet.openPopup()
		compare(graph.parent.populated, false)
		compare(graph.gridData.length, 0)
		verifyNoRefetch(applet, 1)

		replyHourly(pendingHourly, 18)
		verify(graph.parent.populated)
		compare(graph.gridData[0].y, 18)
		compare(graph.gridData[2].y, 20)
	}

	function test_lateReplyCannotReplaceNewCity() {
		delayHourly = true
		const applet = start(true)
		const oldHourly = pendingHourly
		delayHourly = false
		temperature = 23
		applet.config.openWeatherMapCityId = "67890"
		tryCompare(testCase, "hourlyCalls", 2)
		const refreshedAt = applet.logic.lastForecastAt

		replyHourly(oldHourly, 10)
		compare(applet.logic.currentWeatherData.temp, 23)
		compare(applet.logic.lastForecastAt, refreshedAt)
		compare(applet.openPopup().gridData[0].y, 23)
	}

	function test_changeInvalidatesRepliesBeforeNextRequest() {
		delayDaily = delayHourly = true
		const applet = createTemporaryObject(harnessComponent, testCase)
		tryCompare(testCase, "hourlyCalls", 1)
		applet.config.openWeatherMapCityId = "67890"
		pendingHourly("HTTP Error 429", null, { status: 429 })
		compare(applet.logic.lastForecastErr, null)
		pendingDaily(null, { list: [{ temp: 10 }] }, { status: 200 })
		compare(applet.logic.dailyWeatherData.list.length, 0)
		compare(applet.logic.lastForecastAt, null)
	}

	function test_disabledChartSkipsHourly() {
		const applet = start(false)
		const graph = applet.openPopup()
		verifyNoRefetch(applet, 0)
		compare(graph.parent.populated, false)
		applet.logic.lastForecastAt = Date.now() - 3600000
		applet.logic.updateWeather()
		tryCompare(testCase, "dailyCalls", 2)
		compare(hourlyCalls, 0)
		applet.logic.updateWeather(true)
		tryCompare(testCase, "dailyCalls", 3)
		compare(hourlyCalls, 0)
	}

	function test_openRespectsRateLimit() {
		rateLimited = true
		const applet = start(true)
		verify(applet.logic.lastForecastErr.includes("429"))
		compare(applet.openPopup().parent.populated, false)
		verifyNoRefetch(applet, 1)
		applet.logic.updateWeather()
		verifyNoRefetch(applet, 1)
	}

	function test_unitsChangeClearsOpenChartThroughRateLimit() {
		const applet = start(true)
		const graph = applet.openPopup()
		compare(graph.gridData[0].y, 10)
		// Populate the tooltip and icon delegates even without an onscreen paint.
		graph.updateGridItemAreas()
		const areas = findItem(graph, item => item instanceof Repeater)
		verify(areas && areas.count > 0)

		delayHourly = true
		applet.config.weatherUnits = "imperial"
		compare(applet.logic.hourlyWeatherData.list.length, 0)
		compare(graph.gridData.length, 0)
		compare(areas.count, 0)
		compare(graph.parent.populated, false)
		tryCompare(testCase, "hourlyCalls", 2)
		pendingHourly("HTTP Error 429", null, { status: 429 })
		verify(applet.logic.lastForecastErr.includes("429"))
		compare(graph.gridData.length, 0)

		applet.popupLoader.active = false
		const reopened = applet.openPopup()
		tryCompare(applet.logic, "weatherUpdatePending", false)
		compare(hourlyCalls, 2)
		compare(reopened.gridData.length, 0)

		delayHourly = false
		temperature = 50
		applet.logic.lastForecastAt = Date.now() - 3600000
		applet.logic.updateWeather()
		tryCompare(testCase, "hourlyCalls", 3)
		compare(reopened.gridData[0].y, 50)
		verify(reopened.parent.populated)
	}

	function test_scheduledAndForcedRefresh() {
		const applet = start(true)
		const graph = applet.openPopup()
		verify(graph.parent.populated)
		compare(graph.gridData[0].y, 10)

		temperature = 20
		applet.logic.lastForecastAt = Date.now() - 3600000
		applet.logic.updateWeather()
		tryCompare(testCase, "dailyCalls", 2)
		compare(hourlyCalls, 2)
		compare(graph.gridData[0].y, 20)

		temperature = 68
		applet.config.weatherUnits = "imperial"
		compare(graph.gridData.length, 0)
		tryCompare(testCase, "dailyCalls", 3)
		compare(hourlyCalls, 3)
		compare(graph.gridData[0].y, 68)
	}
}
