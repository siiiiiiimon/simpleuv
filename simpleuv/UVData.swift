//
//  UVData.swift
//  simpleuv
//
//  Created by Simon Shea on 10/18/25.
//

// ============================================
// FILE: UVService.swift (SimpleUV target ONLY)
// ============================================
import Foundation
import WidgetKit

class UVService: ObservableObject {
    @Published var uvData: UVData?
    @Published var isLoading = false
    
    func fetchUVData(lat: Double, lon: Double) {
        isLoading = true
        let apiKey = "26a2124e4f235b60c7e3a44dcdd7fef9"
        let urlString = "https://api.openweathermap.org/data/3.0/onecall?lat=\(lat)&lon=\(lon)&exclude=minutely,alerts&appid=\(apiKey)"
        
        guard let url = URL(string: urlString) else { return }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            DispatchQueue.main.async {
                self.isLoading = false
            }
            
            guard let data = data, error == nil else {
                print("Network error: \(error?.localizedDescription ?? "Unknown")")
                self.loadCachedData()
                return
            }
            
            do {
                let result = try JSONDecoder().decode(OpenWeatherResponse.self, from: data)
                
                let hourlyForecast = result.hourly.prefix(5).map { hour in
                    HourlyUV(time: Date(timeIntervalSince1970: TimeInterval(hour.dt)), uvi: hour.uvi)
                }
                
                // Create daily forecasts (today + next 3 days)
                let dailyForecasts = (0..<min(4, result.daily.count)).map { index -> DailyForecast in
                    let daily = result.daily[index]
                    let startOfDay = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(daily.dt)))
                    
                    // Get hourly data for this specific day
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
                    dailyForecasts: dailyForecasts,
                    lastUpdated: Date()
                )
                
                DispatchQueue.main.async {
                    self.uvData = uvData
                }
                
                let defaults = UserDefaults(suiteName: "group.simpleuv.shared")
                if let encoded = try? JSONEncoder().encode(uvData) {
                    defaults?.set(encoded, forKey: "cachedUVData")
                }
                
                WidgetCenter.shared.reloadAllTimelines()
                
            } catch {
                print("Decoding error: \(error)")
                self.loadCachedData()
            }
        }.resume()
    }
    
    private func loadCachedData() {
        let defaults = UserDefaults(suiteName: "group.simpleuv.shared")
        if let data = defaults?.data(forKey: "cachedUVData"),
           let decoded = try? JSONDecoder().decode(UVData.self, from: data) {
            DispatchQueue.main.async {
                self.uvData = decoded
            }
        }
    }
}
