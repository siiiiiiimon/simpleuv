// ============================================
// FILE: simpleuvwidget.swift (Replace entire file)
// TARGET: simpleuvwidgetExtension ONLY
// ============================================
import WidgetKit
import SwiftUI

// MARK: - Timeline Provider
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> UVEntry {
        UVEntry(date: Date(), uvData: nil)
    }
    
    func getSnapshot(in context: Context, completion: @escaping (UVEntry) -> ()) {
        loadUVData { uvData in
            let entry = UVEntry(date: Date(), uvData: uvData)
            completion(entry)
        }
    }
    
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        loadUVData { uvData in
            let currentDate = Date()
            let entry = UVEntry(date: currentDate, uvData: uvData)
            
            // Refresh every 15 minutes
            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate)!
            let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
            
            completion(timeline)
        }
    }
    
    private func loadUVData(completion: @escaping (UVData?) -> Void) {
        let defaults = UserDefaults(suiteName: "group.simpleuv.shared")
        
        // Try to load cached data first
        if let data = defaults?.data(forKey: "cachedUVData"),
           let uvData = try? JSONDecoder().decode(UVData.self, from: data) {
            completion(uvData)
        } else {
            completion(nil)
        }
        
        // Fetch fresh data
        guard let locationData = defaults?.dictionary(forKey: "cachedLocation"),
              let lat = locationData["lat"] as? Double,
              let lon = locationData["lon"] as? Double else {
            return
        }
        
        fetchUVData(lat: lat, lon: lon) { newData in
            if let newData = newData {
                if let encoded = try? JSONEncoder().encode(newData) {
                    defaults?.set(encoded, forKey: "cachedUVData")
                }
            }
        }
    }
    
    private func fetchUVData(lat: Double, lon: Double, completion: @escaping (UVData?) -> Void) {
        let apiKey = "26a2124e4f235b60c7e3a44dcdd7fef9"
        let urlString = "https://api.openweathermap.org/data/3.0/onecall?lat=\(lat)&lon=\(lon)&exclude=minutely,alerts&appid=\(apiKey)"
        
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data, error == nil else {
                completion(nil)
                return
            }
            
            do {
                let result = try JSONDecoder().decode(OpenWeatherResponse.self, from: data)
                
                let hourlyForecast = result.hourly.prefix(5).map { hour in
                    HourlyUV(time: Date(timeIntervalSince1970: TimeInterval(hour.dt)), uvi: hour.uvi)
                }
                
                // Create daily forecasts for the widget
                let dailyForecasts = (0..<min(4, result.daily.count)).map { index -> DailyForecast in
                    let daily = result.daily[index]
                    let startOfDay = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(daily.dt)))
                    
                    // Get hourly data for this day
                    let dayHourly = result.hourly.filter { hour in
                        let hourDate = Date(timeIntervalSince1970: TimeInterval(hour.dt))
                        return Calendar.current.isDate(hourDate, inSameDayAs: startOfDay)
                    }.map { hour in
                        HourlyUV(time: Date(timeIntervalSince1970: TimeInterval(hour.dt)), uvi: hour.uvi)
                    }
                    
                    return DailyForecast(
                        date: startOfDay,
                        maxUV: daily.uvi,
                        maxUVTime: Date(timeIntervalSince1970: TimeInterval(daily.dt)),
                        hourlyData: dayHourly
                    )
                }

                let uvData = UVData(
                    current: result.current.uvi,
                    todayMax: result.daily[0].uvi,
                    tomorrowMax: result.daily[1].uvi,
                    todayMaxTime: Date(timeIntervalSince1970: TimeInterval(result.daily[0].dt)),
                    tomorrowMaxTime: Date(timeIntervalSince1970: TimeInterval(result.daily[1].dt)),
                    hourlyForecast: hourlyForecast,
                    dailyForecasts: dailyForecasts,  // <-- Added this
                    lastUpdated: Date()
                )
                
                completion(uvData)
            } catch {
                completion(nil)
            }
        }.resume()
    }
}

// MARK: - Timeline Entry
struct UVEntry: TimelineEntry {
    let date: Date
    let uvData: UVData?
}

// MARK: - Widget Views
struct SimpleUVWidgetEntryView: View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family
    @AppStorage("widgetColor", store: UserDefaults(suiteName: "group.simpleuv.shared"))
    var widgetColorHex: String = "B2675E"
    
    var body: some View {
        if let uvData = entry.uvData {
            switch family {
            case .systemSmall:
                SmallWidgetView(uvData: uvData)
                    .containerBackground(Color(hex: widgetColorHex), for: .widget)
            case .systemMedium:
                MediumWidgetView(uvData: uvData)
                    .containerBackground(Color(hex: widgetColorHex), for: .widget)
            case .systemLarge:
                LargeWidgetView(uvData: uvData)
                    .containerBackground(Color(hex: widgetColorHex), for: .widget)
            default:
                MediumWidgetView(uvData: uvData)
                    .containerBackground(Color(hex: widgetColorHex), for: .widget)
            }
        } else {
            Text("No Data")
                .foregroundColor(.white)
                .font(.system(size: 16))
                .containerBackground(Color(hex: widgetColorHex), for: .widget)
        }
    }
}

struct SmallWidgetView: View {
    let uvData: UVData
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("UV Index ☀️")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
            
            Spacer()
            
            Text(String(format: "%.1f", uvData.current))
                .font(.system(size: 36))
                .foregroundColor(.white)
            
            Spacer()
            
            let isEvening = Calendar.current.component(.hour, from: Date()) >= 20
            let maxUV = isEvening ? uvData.tomorrowMax : uvData.todayMax
            let label = isEvening ? "Tomorrow" : "Today"
            
            Text("Max \(label): \(String(format: "%.1f", maxUV))")
                .font(.system(size: 11))
                .foregroundColor(.white)
        }
        .padding(12)
    }
}

struct MediumWidgetView: View {
    let uvData: UVData
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("UV Index ☀️")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
            
            Spacer().frame(height: 0)
            
            Text(String(format: "%.1f", uvData.current))
                .font(.system(size: 36))
                .foregroundColor(.white)
            
            Spacer().frame(height: 30)
            
            let isEvening = Calendar.current.component(.hour, from: Date()) >= 20
            let maxUV = isEvening ? uvData.tomorrowMax : uvData.todayMax
            let maxTime = isEvening ? uvData.tomorrowMaxTime : uvData.todayMaxTime
            let label = isEvening ? "Tomorrow's Max" : "Today's Max"
            
            Text("\(label): \(String(format: "%.1f", maxUV))")
                .font(.system(size: 14))
                .foregroundColor(.white)
            
            Text("(around \(formatTime(maxTime)))")
                .font(.system(size: 12))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct LargeWidgetView: View {
    let uvData: UVData
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("UV Index ☀️")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
            
            Text(String(format: "%.1f", uvData.current))
                .font(.system(size: 48))
                .foregroundColor(.white)
            
            let isEvening = Calendar.current.component(.hour, from: Date()) >= 20
            let maxUV = isEvening ? uvData.tomorrowMax : uvData.todayMax
            let maxTime = isEvening ? uvData.tomorrowMaxTime : uvData.todayMaxTime
            let label = isEvening ? "Tomorrow's Max" : "Today's Max"
            
            VStack(alignment: .leading, spacing: 4) {
                Text("\(label): \(String(format: "%.1f", maxUV))")
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                
                Text("(around \(formatTime(maxTime)))")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.9))
            }
            
            Divider()
                .background(Color.white.opacity(0.5))
                .padding(.vertical, 8)
            
            Text("Next 5 Hours")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
            
            VStack(alignment: .leading, spacing: 8) {
                ForEach(uvData.hourlyForecast) { hour in
                    HStack {
                        Text(formatHourTime(hour.time))
                            .font(.system(size: 13))
                            .foregroundColor(.white)
                            .frame(width: 60, alignment: .leading)
                        
                        Text(String(format: "%.1f", hour.uvi))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        Rectangle()
                            .fill(Color.white.opacity(0.7))
                            .frame(width: CGFloat(hour.uvi) * 15, height: 4)
                            .cornerRadius(2)
                    }
                }
            }
            
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatHourTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}

// MARK: - Widget Configuration
@main
struct SimpleUVWidget: Widget {
    let kind: String = "SimpleUVWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            SimpleUVWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("UV Index")
        .description("Track the UV index throughout the day")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
