//
//  WeatherViewModel.swift
//  WeatheryApp
//
//  Created by Jason Yu on 3/20/25.
//

import Foundation
import CoreLocation
import Combine
import SwiftUI

class WeatherViewModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    struct AppError: Identifiable {
        let id = UUID().uuidString
        let errorString: String
    }
    
    @Published var appError: AppError? = nil
    @Published var weather: ResponseData
    @Published var isLoading: Bool = false
    @Published var location = ""
    @AppStorage("location") var storageLocation: String = ""
    @AppStorage("system") var system: Int = 0 {
        didSet {
            getWeatherForecast()
        }
    }
    
    private let locationManager = CLLocationManager()
    
    init(weather: ResponseData) {
        self.weather = weather
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.requestWhenInUseAuthorization()
        
        if location.isEmpty {
            fetchCurrentLocation()
        } else {
            getWeatherForecast()
        }
    }
    
    func fetchCurrentLocation() {
        if CLLocationManager.locationServicesEnabled() {
            locationManager.startUpdatingLocation()
        } else {
            appError = AppError(errorString: "Location services are disabled.")
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        locationManager.stopUpdatingLocation()
        getWeatherForecast(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        appError = AppError(errorString: error.localizedDescription)
    }
    
    let weeklyDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d/M E"
        return formatter
    }()
    
    func formattedTime(from string: String, timeZoneOffset: Double) -> String? {
        let inputFormatter = DateFormatter()
        inputFormatter.dateFormat = "YY/MM/dd"
        if let date = inputFormatter.date(from: string) {
            let formatter = DateFormatter()
            formatter.timeZone = TimeZone(secondsFromGMT: Int(timeZoneOffset))
            return weeklyDay.string(from: date)
        }
        return nil
    }
    
    func formatTime(unixTime: TimeInterval, timeZoneOffset: Double) -> String {
        let date = Date(timeIntervalSince1970: unixTime)
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE d, MMM"
        formatter.timeZone = TimeZone(secondsFromGMT: Int(timeZoneOffset))
        return formatter.string(from: date)
    }
    
    func formattedHourlyTime(time: Double, timeZoneOffset: Double) -> String {
        let date = Date(timeIntervalSince1970: time)
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = TimeZone(secondsFromGMT: Int(timeZoneOffset))
        return formatter.string(from: date)
    }
    
    static var numberFormatter: NumberFormatter {
        let formatter = NumberFormatter()
        formatter.maximumFractionDigits = 0
        return formatter
    }
    
    static var numberFormatter2: NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        return formatter
    }
    
    func convert(_ temp: Double) -> Double {
        let celsius = temp - 273.5
        return system == 0 ? celsius : celsius * 9 / 5 + 32
    }
    
    func weatherIcon(for condition: String) -> Image {
        switch condition {
        case "Clear":
            return Image(systemName: "sun.max.fill")
        case "Clouds":
            return Image(systemName: "cloud.fill")
        case "Rain":
            return Image(systemName: "cloud.rain.fill")
        case "Snow":
            return Image(systemName: "cloud.snow.fill")
        default:
            return Image(systemName: "questionmark")
        }
    }
    
    var name: String {
        return weather.city.name
    }
    
    var day: String {
        return weeklyDay.string(from: Date(timeIntervalSince1970: weather.list[0].dt))
    }
    
    var overview: String {
        return weather.list[0].weather[0].description.capitalized
    }
    
    var temperature: String {
        return "\(Self.numberFormatter.string(for: convert(weather.list[0].main.temp)) ?? "0")°"
    }
    
    var high: String {
        return "H: \(Self.numberFormatter.string(for: convert(weather.list[0].main.tempMax)) ?? "0")°"
    }
    
    var low: String {
        return "L: \(Self.numberFormatter.string(for: convert(weather.list[0].main.tempMin)) ?? "0")°"
    }
    
    var feels: String {
        return "\(Self.numberFormatter.string(for: convert(weather.list[0].main.feelsLike)) ?? "0")°"
    }
    
    var pop: String {
        return "\(Self.numberFormatter2.string(for: weather.list[0].pop.roundDouble()) ?? "0%")"
    }
    
    var main: String {
        return weather.list[0].weather[0].main
    }
    
    var clouds: String {
        return "\(weather.list[0].clouds)%"
    }
    
    var humidity: String {
        return "\(weather.list[0].main.humidity.roundDouble())%"
    }
    
    var wind: String {
        return "\(Self.numberFormatter.string(for: weather.list[0].wind.speed) ?? "0")m/s"
    }
    
    struct DailyForecast {
        let day: String
        let maxTemp: Double
        let minTemp: Double
        let main: String
    }
    
    var dailyForecasts: [DailyForecast] {
        let groupedData = Dictionary(grouping: weather.list) { element in
            String(element.localTime.prefix(10))
        }
        
        return groupedData.compactMap { (key, values) in
            guard let maxTemp = values.max(by: { $0.main.tempMax < $1.main.tempMax }),
                  let minTemp = values.min(by: { $0.main.tempMin < $1.main.tempMin }) else {
                return nil
            }
            return DailyForecast(day: key, maxTemp: maxTemp.main.tempMax, minTemp: minTemp.main.tempMin, main: maxTemp.weather[0].main)
        }
    }
    
    func getWeatherForecast(lat: Double? = nil, lon: Double? = nil) {
        isLoading = true
        let apiService = APIService.shared
        
        if let lat = lat, let lon = lon {
            fetchWeatherData(lat: lat, lon: lon)
            return
        }
        
        CLGeocoder().geocodeAddressString(location) { placemarks, error in
            if let placemark = placemarks?.first, let lat = placemark.location?.coordinate.latitude, let lon = placemark.location?.coordinate.longitude {
                self.fetchWeatherData(lat: lat, lon: lon)
            } else {
                self.appError = AppError(errorString: "Invalid location.")
                self.isLoading = false
            }
        }
    }
    
    private func fetchWeatherData(lat: Double, lon: Double) {
        APIService.shared.getJSON(urlString: "https://pro.openweathermap.org/data/2.5/forecast/hourly?lat=\(lat)&lon=\(lon)&appid=YOUR_API_KEY&units=metric", dateDecodingStrategy: .secondsSince1970) { (result: Result<ResponseData, APIService.APIError>) in
            DispatchQueue.main.async {
                self.isLoading = false
                if case .success(let weather) = result {
                    self.weather = weather
                } else if case .failure(let apiError) = result {
                    self.appError = AppError(errorString: apiError.localizedDescription)
                }
            }
        }
    }
}
