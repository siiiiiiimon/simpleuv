import SwiftUI
import CoreLocation
import UserNotifications
import WidgetKit

struct ContentView: View {
    @StateObject private var locationManager = LocationManager()
    @StateObject private var uvService = UVService()
    @AppStorage("widgetColor", store: UserDefaults(suiteName: "group.simpleuv.shared"))
    private var widgetColorHex: String = "B2675E"
    @State private var showingSettings = false
    @State private var selectedDayIndex = 0
    
    var body: some View {
        ZStack {
            Color(hex: "FFF8F0")
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header with settings button
                HStack {
                    Spacer()
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 24))
                            .foregroundColor(Color(hex: "2B2B2B"))
                    }
                    .padding()
                }
                
                ScrollView {
                    VStack(spacing: 30) {
                        if let uvData = uvService.uvData {
                            // Current UV Display
                            VStack(spacing: 10) {
                                Text("UV Index")
                                    .font(.custom("Georgia", size: 20))
                                    .foregroundColor(Color(hex: "2B2B2B"))
                                
                                Text(String(format: "%.1f", uvData.current))
                                    .font(.custom("Georgia", size: 72))
                                    .fontWeight(.bold)
                                    .foregroundColor(Color(hex: "2B2B2B"))
                                
                                Text(uvLevelDescription(uvData.current))
                                    .font(.custom("Georgia", size: 16))
                                    .foregroundColor(Color(hex: "2B2B2B").opacity(0.7))
                            }
                            .padding(.top, 20)
                            
                            // Today's Summary
                            summaryView(uvData: uvData)
                            
                            // Daily Forecast with Swipe
                            VStack(alignment: .leading, spacing: 16) {
                                Text("Daily Forecast")
                                    .font(.custom("Georgia", size: 22))
                                    .fontWeight(.semibold)
                                    .foregroundColor(Color(hex: "2B2B2B"))
                                    .padding(.horizontal, 30)
                                
                                TabView(selection: $selectedDayIndex) {
                                    ForEach(0..<min(uvData.dailyForecasts.count, 4), id: \.self) { index in
                                        DayForecastView(
                                            dayData: uvData.dailyForecasts[index],
                                            dayOffset: index,
                                            accentColor: Color(hex: widgetColorHex)
                                        )
                                        .tag(index)
                                    }
                                }
                                .tabViewStyle(.page(indexDisplayMode: .always))
                                .frame(height: 420)
                            }
                            .padding(.top, 10)
                            
                        } else if uvService.isLoading {
                            Spacer()
                            ProgressView()
                                .scaleEffect(1.5)
                            Spacer()
                        } else {
                            Spacer()
                            Text("Unable to load UV data")
                                .font(.custom("Georgia", size: 16))
                                .foregroundColor(Color(hex: "2B2B2B").opacity(0.7))
                            Spacer()
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView(selectedColor: $widgetColorHex)
        }
        .onAppear {
            locationManager.requestLocation()
            scheduleDailyNotification()
        }
        .onChange(of: locationManager.location) { newLocation in
            if let location = newLocation {
                uvService.fetchUVData(lat: location.coordinate.latitude,
                                     lon: location.coordinate.longitude)
            }
        }
    }
    
    private func summaryView(uvData: UVData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today's Summary")
                .font(.custom("Georgia", size: 18))
                .fontWeight(.semibold)
                .foregroundColor(Color(hex: "2B2B2B"))
            
            HStack {
                Text("Peak:")
                Spacer()
                Text("\(String(format: "%.1f", uvData.todayMax)) at \(formatTime(uvData.todayMaxTime))")
            }
            .font(.custom("Georgia", size: 16))
            .foregroundColor(Color(hex: "2B2B2B"))
            
            if Calendar.current.component(.hour, from: Date()) >= 20 {
                HStack {
                    Text("Tomorrow's Peak:")
                    Spacer()
                    Text(String(format: "%.1f", uvData.tomorrowMax))
                }
                .font(.custom("Georgia", size: 16))
                .foregroundColor(Color(hex: "2B2B2B"))
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.6))
        .cornerRadius(12)
        .padding(.horizontal, 30)
    }
    
    private func uvLevelDescription(_ uv: Double) -> String {
        switch uv {
        case 0..<3: return "Low"
        case 3..<6: return "Moderate"
        case 6..<8: return "High"
        case 8..<11: return "Very High"
        default: return "Extreme"
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func scheduleDailyNotification() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            
            center.removeAllPendingNotificationRequests()
            
            let content = UNMutableNotificationContent()
            content.title = "UV Index Update"
            content.body = "Check today's UV forecast"
            content.sound = .default
            
            var dateComponents = DateComponents()
            dateComponents.hour = 9
            dateComponents.minute = 0
            
            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(identifier: "dailyUV", content: content, trigger: trigger)
            
            center.add(request)
        }
    }
}

// DayForecastView - Bar chart for daily forecast
struct DayForecastView: View {
    let dayData: DailyForecast
    let dayOffset: Int
    let accentColor: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Day header
            VStack(alignment: .leading, spacing: 4) {
                Text(dayTitle)
                    .font(.custom("Georgia", size: 24))
                    .fontWeight(.bold)
                    .foregroundColor(Color(hex: "2B2B2B"))
                
                Text(dayDate)
                    .font(.custom("Georgia", size: 14))
                    .foregroundColor(Color(hex: "2B2B2B").opacity(0.6))
            }
            .padding(.horizontal, 30)
            
            // Bar chart
            VStack(alignment: .leading, spacing: 12) {
                Text("Hourly Outlook")
                    .font(.custom("Georgia", size: 16))
                    .fontWeight(.semibold)
                    .foregroundColor(Color(hex: "2B2B2B"))
                    .padding(.horizontal, 30)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(dayData.hourlyData) { hourData in
                            VStack(spacing: 8) {
                                // UV value on top
                                Text(String(format: "%.1f", hourData.uvi))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(Color(hex: "2B2B2B"))
                                
                                // Bar
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(
                                        LinearGradient(
                                            gradient: Gradient(colors: [
                                                accentColor.opacity(0.8),
                                                accentColor
                                            ]),
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(width: 32, height: max(20, CGFloat(hourData.uvi) * 20))
                                    .shadow(color: accentColor.opacity(0.3), radius: 4, x: 0, y: 2)
                                
                                // Time label
                                Text(formatHour(hourData.time))
                                    .font(.system(size: 11))
                                    .foregroundColor(Color(hex: "2B2B2B").opacity(0.7))
                            }
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.vertical, 10)
                }
                .frame(height: 240)
            }
            .padding(.vertical, 16)
            .background(Color.white.opacity(0.4))
            .cornerRadius(12)
            .padding(.horizontal, 20)
            
            // Peak info
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Peak UV")
                        .font(.custom("Georgia", size: 14))
                        .foregroundColor(Color(hex: "2B2B2B").opacity(0.7))
                    
                    Text(String(format: "%.1f", dayData.maxUV))
                        .font(.custom("Georgia", size: 28))
                        .fontWeight(.bold)
                        .foregroundColor(accentColor)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Peak Time")
                        .font(.custom("Georgia", size: 14))
                        .foregroundColor(Color(hex: "2B2B2B").opacity(0.7))
                    
                    Text(formatTime(dayData.maxUVTime))
                        .font(.custom("Georgia", size: 18))
                        .fontWeight(.semibold)
                        .foregroundColor(Color(hex: "2B2B2B"))
                }
            }
            .padding(20)
            .background(Color.white.opacity(0.6))
            .cornerRadius(12)
            .padding(.horizontal, 30)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private var dayTitle: String {
        switch dayOffset {
        case 0: return "Today"
        case 1: return "Tomorrow"
        default:
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE"
            return formatter.string(from: dayData.date)
        }
    }
    
    private var dayDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM d, yyyy"
        return formatter.string(from: dayData.date)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatHour(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "ha"
        return formatter.string(from: date).lowercased()
    }
}

// SettingsView
struct SettingsView: View {
    @Binding var selectedColor: String
    @Environment(\.dismiss) var dismiss
    
    let colors: [(name: String, hex: String)] = [
        ("Coral", "B2675E"),
        ("Ocean Blue", "4A90E2"),
        ("Forest Green", "5C8B6B"),
        ("Sunset Orange", "E67E22"),
        ("Lavender", "9B59B6"),
        ("Rose", "D57E8D"),
        ("Teal", "16A085"),
        ("Slate", "607D8B")
    ]
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(hex: "FFF8F0")
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Widget Color")
                            .font(.custom("Georgia", size: 22))
                            .fontWeight(.semibold)
                            .foregroundColor(Color(hex: "2B2B2B"))
                            .padding(.horizontal)
                            .padding(.top)
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                            ForEach(colors, id: \.hex) { color in
                                Button(action: {
                                    selectedColor = color.hex
                                    WidgetCenter.shared.reloadAllTimelines()
                                }) {
                                    VStack {
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(Color(hex: color.hex))
                                            .frame(height: 80)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .stroke(selectedColor == color.hex ? Color(hex: "2B2B2B") : Color.clear, lineWidth: 3)
                                            )
                                        
                                        Text(color.name)
                                            .font(.custom("Georgia", size: 14))
                                            .foregroundColor(Color(hex: "2B2B2B"))
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundColor(Color(hex: "2B2B2B"))
                }
            }
        }
    }
}
