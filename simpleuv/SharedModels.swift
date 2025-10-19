// ============================================
// FILE: SharedModels.swift
// TARGET MEMBERSHIP: ✅ SimpleUV AND ✅ simpleuvwidgetExtension
// ============================================
import Foundation

struct UVData: Codable {
    let current: Double
    let todayMax: Double
    let tomorrowMax: Double
    let todayMaxTime: Date
    let tomorrowMaxTime: Date
    let hourlyForecast: [HourlyUV]
    let dailyForecasts: [DailyForecast]
    let lastUpdated: Date
}

struct HourlyUV: Codable, Identifiable {
    var id: String {
        return "\(time.timeIntervalSince1970)-\(uvi)"
    }
    let time: Date
    let uvi: Double
}

struct DailyForecast: Codable, Identifiable {
    var id: String {
        return date.timeIntervalSince1970.description
    }
    let date: Date
    let maxUV: Double
    let maxUVTime: Date
    let hourlyData: [HourlyUV]
}

// MARK: - OpenWeather API Response Models
struct OpenWeatherResponse: Codable {
    let current: CurrentWeather
    let hourly: [HourlyWeather]
    let daily: [DailyWeather]
}

struct CurrentWeather: Codable {
    let dt: Int
    let uvi: Double
}

struct HourlyWeather: Codable {
    let dt: Int
    let uvi: Double
}

struct DailyWeather: Codable {
    let dt: Int
    let uvi: Double
}

// ============================================
// FILE: ColorExtension.swift
// TARGET MEMBERSHIP: ✅ SimpleUV AND ✅ simpleuvwidgetExtension
// ============================================
import SwiftUI
