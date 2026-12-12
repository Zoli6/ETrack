//
//  ETrackApp.swift
//  ETrack
//
//  Created by Zoltan Karaffy on 2026. 06. 23..
//

import SwiftUI
import Combine

@main
struct ETrackApp: App {
    var body: some Scene {
            WindowGroup {
                MainTabView() // Updates the execution hierarchy entry window
            }
        }
    }
