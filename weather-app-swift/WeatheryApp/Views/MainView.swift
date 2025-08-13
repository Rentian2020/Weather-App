//
//  MainView.swift
//  WeatheryApp
//
//  Created by Jason Yu on 3/20/25.
//

import SwiftUI

struct MainView: View {
    @State var weather: ResponseData
    @StateObject var viewModel: WeatherViewModel
    @EnvironmentObject var colorSchemeManager: ColorSchemeManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                VStack {
                    WeatherView(weather: weather, viewModel: viewModel)
                        .environmentObject(colorSchemeManager)
                        .navigationBarItems(
                            leading:
                                Button(viewModel.formatTime(unixTime: Date().timeIntervalSince1970, timeZoneOffset: Double(viewModel.weather.city.timezone))) {
                                }
                                .foregroundColor(.primary)
                                .bold()
                        )
                }
            }
            .background(Color(.systemBackground).opacity(0.8))
            .environment(\.colorScheme, colorSchemeManager.currentScheme)
            .toolbarBackground(Color(.systemBackground), for: .navigationBar)
        }
    }
}
    
struct MainView_Previews: PreviewProvider {
    
    static var previews: some View {
        MainView(weather: previewData, viewModel: WeatherViewModel(weather: previewData))
            .environmentObject(ColorSchemeManager())
            .environment(\.colorScheme, ColorSchemeManager().currentScheme)
    }
}
