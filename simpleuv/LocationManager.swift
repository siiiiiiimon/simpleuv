//
//  LocationManager.swift
//  simpleuv
//
//  Created by Simon Shea on 10/18/25.
//


// MARK: - LocationManager.swift
import SwiftUI
import CoreLocation
import UserNotifications

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }
    
    func requestLocation() {
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.first
        
        // Cache location
        if let loc = location {
            let defaults = UserDefaults(suiteName: "group.simpleuv.shared")
            let locationData = ["lat": loc.coordinate.latitude, "lon": loc.coordinate.longitude]
            defaults?.set(locationData, forKey: "cachedLocation")
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
        
        // Try cached location
        let defaults = UserDefaults(suiteName: "group.simpleuv.shared")
        if let locationData = defaults?.dictionary(forKey: "cachedLocation"),
           let lat = locationData["lat"] as? Double,
           let lon = locationData["lon"] as? Double {
            location = CLLocation(latitude: lat, longitude: lon)
        }
    }
}
