//
//  ContentView.swift
//  ETrack
//
//  Created by Zoltan Karaffy on 2026. 06. 23..
//

import SwiftUI
import Combine

enum CoreEmotion: String, CaseIterable, Identifiable {
    case enjoyment = "Enjoyment"
    case anger = "Anger"
    case sadness = "Sadness"
    case fear = "Fear"
    case disgust = "Disgust"
    
    var id: String { self.rawValue }
    
    var color: Color {
        switch self {
        case .enjoyment: return Color(red: 161/255, green: 105/255, blue: 0/255)
        case .anger: return Color(red: 186/255, green: 26/255, blue: 26/255)
        case .sadness: return Color(red: 92/255, green: 95/255, blue: 96/255)
        case .fear: return Color(red: 128/255, green: 82/255, blue: 0/255)
        case .disgust: return Color(red: 66/255, green: 81/255, blue: 186/255)
        }
    }
    
    var iconName: String {
        switch self {
        case .enjoyment: return "sun.max.fill"
        case .anger: return "flame.fill"
        case .sadness: return "drop.fill"
        case .fear: return "eye.fill"
        case .disgust: return "hand.thumbsdown.fill"
        }
    }
    
    var subEmotions: [String] {
        switch self {
        case .anger: return ["Annoyance", "Frustration", "Exasperation", "Argumentativeness", "Bitterness", "Vengefulness", "Fury"]
        case .fear: return ["Trepidation", "Nervousness", "Anxiety", "Dread", "Desperation", "Panic", "Horror", "Terror"]
        case .disgust: return ["Dislike", "Aversion", "Distaste", "Repugnance", "Revulsion", "Abhorrence", "Loathing"]
        case .sadness: return ["Disappointment", "Discouragement", "Dismay", "Resignation", "Helplessness", "Hopelessness", "Misery", "Despair", "Grief", "Sorrow", "Anguish"]
        case .enjoyment: return ["Sensory Pleasure", "Rejoicing", "Compassion", "Amusement", "Relief", "Peace", "Fiasche", "Pride", "Wonder", "Excitement", "Ecstasy / Bliss"]
        }
    }
}

struct EmotionLog: Identifiable {
    var id = UUID()
    var timestamp: Date
    var coreEmotion: CoreEmotion
    var subEmotion: String
    var intensity: Int // 1 to 4 per specification
    var triggerEvent: String
    var actionTaken: String
}

// Global App State to bridge views
class AppDataManager: ObservableObject {
    @Published var logs: [EmotionLog] = [] {
        didSet {
            saveToDisk()
        }
    }
    
    // Locate the private Documents folder on the user's iPhone
    private var getDocumentDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    
    private var fileURL: URL {
        getDocumentDirectory.appendingPathComponent("etrack_logs.json")
    }
    
    init() {
        loadFromDisk()
    }
    
    // Compute 24h fractional averages (0.0 to 4.0)[cite: 3]
    func averageIntensity(for emotion: CoreEmotion) -> Double {
        let relevantLogs = logs.filter { $0.coreEmotion == emotion }
        guard !relevantLogs.isEmpty else { return 0.0 }
        let total = relevantLogs.reduce(0.0) { $0 + Double($1.intensity) }
        return total / Double(relevantLogs.count)
    }
    
    // MARK: - PERSISTENCE ENGINE
    
    private func saveToDisk() {
        do {
            // Map the logs array to a codable layout structure
            let localData = logs.map { LogDTO(from: $0) }
            let data = try JSONEncoder().encode(localData)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            print("Failed to save ETrack data: \(error.localizedDescription)")
        }
    }
    
    private func loadFromDisk() {
        // If no file exists yet, seed with initial sample logs from specification framework[cite: 1]
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            self.logs = [
                EmotionLog(timestamp: Date().addingTimeInterval(-15300), coreEmotion: .enjoyment, subEmotion: "Amusement", intensity: 3, triggerEvent: "Lunch with Team", actionTaken: "Shared a joke and relaxed"),
                EmotionLog(timestamp: Date().addingTimeInterval(-28200), coreEmotion: .anger, subEmotion: "Frustration", intensity: 2, triggerEvent: "Client Feedback", actionTaken: "Took deep breaths before answering")
            ]
            return
        }
        
        do {
            let data = try Data(contentsOf: fileURL)
            let decodedData = try JSONDecoder().decode([LogDTO].self, from: data)
            self.logs = decodedData.map { $0.toEmotionLog() }
        } catch {
            print("Failed to load ETrack data, falling back to empty framework: \(error.localizedDescription)")
            self.logs = []
        }
    }
}

// MARK: - DATA TRANSFER CODES (DTO)
// Helper structures to easily convert SwiftUI types into standard disk-savable JSON formats
struct LogDTO: Codable {
    let id: UUID
    let timestamp: Date
    let coreEmotionRaw: String
    let subEmotion: String
    let intensity: Int
    let triggerEvent: String
    let actionTaken: String
    
    init(from log: EmotionLog) {
        self.id = log.id
        self.timestamp = log.timestamp
        self.coreEmotionRaw = log.coreEmotion.rawValue
        self.subEmotion = log.subEmotion
        self.intensity = log.intensity
        self.triggerEvent = log.triggerEvent
        self.actionTaken = log.actionTaken
    }
    
    func toEmotionLog() -> EmotionLog {
        let core = CoreEmotion(rawValue: coreEmotionRaw) ?? .enjoyment
        return EmotionLog(id: self.id, timestamp: self.timestamp, coreEmotion: core, subEmotion: self.subEmotion, intensity: self.intensity, triggerEvent: self.triggerEvent, actionTaken: self.actionTaken)
    }
}

// MARK: - MAIN TAB NAVIGATION

struct MainTabView: View {
    @StateObject private var dataManager = AppDataManager()
    @State private var selectedTab = 0
    @State private var isPresentingLogForm = false
    
    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(isPresentingLogForm: $isPresentingLogForm)
                .environmentObject(dataManager)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)
            
            HistoryLedgerView()
                .environmentObject(dataManager)
                .tabItem {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
                .tag(1)
            
            ExportEngineView()
                .environmentObject(dataManager)
                .tabItem {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .tag(2)
        }
        .accentColor(Color(red: 66/255, green: 81/255, blue: 186/255)) // Primary color matching HTML
        .sheet(isPresented: $isPresentingLogForm) {
            LogExperienceView()
                .environmentObject(dataManager)
        }
    }
}

// MARK: - FEATURE 2: DASHBOARD VIEW

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct DashboardView: View {
    @EnvironmentObject var dataManager: AppDataManager
    @Binding var isPresentingLogForm: Bool
    @State private var atTop = true

    var body: some View {
        NavigationView {
            ScrollView {
                GeometryReader { geo in
                    Color.clear.preference(
                        key: ScrollOffsetKey.self,
                        value: geo.frame(in: .named("dashScroll")).minY
                    )
                }
                .frame(height: 0)

                VStack(alignment: .leading, spacing: 24) {
                    
                    // Welcome Header
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Daily Insight")
                            .font(.system(size: 24, weight: .bold, design: .default))
                        Text("Your emotional landscape over the last 24 hours.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal)
                    
                    // Bento Grid-style Rings
                    VStack(spacing: 12) {
                        // Focus Metric (Enjoyment example matching dashboard mockup)
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("ENJOYMENT")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(CoreEmotion.enjoyment.color)
                                Text(String(format: "%.1f", dataManager.averageIntensity(for: .enjoyment)))
                                    .font(.system(size: 36, weight: .bold))
                            }
                            Spacer()
                            ProgressRingView(progress: dataManager.averageIntensity(for: .enjoyment) / 4.0, color: CoreEmotion.enjoyment.color, icon: CoreEmotion.enjoyment.iconName, size: 70)
                        }
                        .padding()
                        .background(Color(.systemGroupedBackground))
                        .cornerRadius(16)
                        
                        // Mini Rings Grid
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach([CoreEmotion.anger, CoreEmotion.sadness, CoreEmotion.fear, CoreEmotion.disgust]) { emotion in
                                VStack(spacing: 8) {
                                    Text(emotion.rawValue)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    
                                    VStack(spacing: 6) {
                                        ProgressRingView(progress: dataManager.averageIntensity(for: emotion) / 4.0, color: emotion.color, icon: emotion.iconName, size: 50)
                                        Text(String(format: "%.1f", dataManager.averageIntensity(for: emotion)))
                                            .font(.caption)
                                            .fontWeight(.bold)
                                            .foregroundColor(emotion.color)
                                    }
                                }
                                .padding()
                                .background(Color(.systemGroupedBackground))
                                .cornerRadius(16)
                            }
                        }
                    }
                    .padding(.horizontal)
                    
                    // Recent Logs
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recent Logs")
                            .font(.headline)
                            .padding(.top, 8)
                        
                        ForEach(dataManager.logs.prefix(3)) { log in
                            HStack(spacing: 16) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(log.coreEmotion.color)
                                    .frame(width: 5)
                                
                                Image(systemName: log.coreEmotion.iconName)
                                    .foregroundColor(log.coreEmotion.color)
                                    .frame(width: 32, height: 32)
                                    .background(log.coreEmotion.color.opacity(0.1))
                                    .cornerRadius(8)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(log.triggerEvent.isEmpty ? "Unspecified Event" : log.triggerEvent)
                                        .font(.body)
                                        .fontWeight(.semibold)
                                    Text("\(log.coreEmotion.rawValue) (Intensity: \(log.intensity))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                            }
                            .padding()
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(12)
                            .shadow(color: Color.black.opacity(0.03), radius: 2, x: 0, y: 1)
                        }
                    }
                    .padding(.horizontal)
                    
                    // Privacy Note
                    Text("All data is stored on your device. ETrack is not a medical device and does not provide medical advice.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                        .padding(.top, 8)
                }
                .padding(.vertical)
            }
            .coordinateSpace(name: "dashScroll")
            .onPreferenceChange(ScrollOffsetKey.self) { value in
                atTop = value > -50
            }
            .navigationTitle("ETrack")
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(atTop ? .hidden : .visible, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Button(action: { isPresentingLogForm = true }) {
                        HStack {
                            Image(systemName: "plus")
                            Text("Register New Experience")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 66/255, green: 81/255, blue: 186/255))
                        .foregroundColor(.white)
                        .cornerRadius(30)
                        .shadow(radius: 4, y: 2)
                        .padding(.horizontal)
                    }
                    Spacer()
                        .frame(height: 3)
                }
                .padding(.top, 10)
                .background(.ultraThinMaterial)
            }
        }
    }
}

// MARK: - FEATURE 1: LOG EXPERIENCE SCREEN

struct LogExperienceView: View {
    @Environment(\.presentationMode) var presentationMode
    @EnvironmentObject var dataManager: AppDataManager
    
    @State private var timestamp = Date()
    @State private var selectedEmotion: CoreEmotion = .enjoyment
    @State private var selectedSubEmotion: String = ""
    @State private var intensity: Int = 2
    @State private var triggerEvent: String = ""
    @State private var actionTaken: String = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("LOG DATE & TIME")) {
                    DatePicker("Select Time", selection: $timestamp)
                }
                
                Section(header: Text("CORE EMOTION")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(CoreEmotion.allCases) { emotion in
                                VStack {
                                    Image(systemName: emotion.iconName)
                                        .font(.title2)
                                        .foregroundColor(emotion.color)
                                        .frame(width: 50, height: 50)
                                        .background(selectedEmotion == emotion ? emotion.color.opacity(0.2) : Color(.secondarySystemFill))
                                        .clipShape(Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(emotion.color, lineWidth: selectedEmotion == emotion ? 2 : 0)
                                        )
                                    Text(emotion.rawValue)
                                        .font(.caption2)
                                        .fontWeight(selectedEmotion == emotion ? .bold : .regular)
                                }
                                .onTapGesture {
                                    selectedEmotion = emotion
                                    selectedSubEmotion = emotion.subEmotions.first ?? ""
                                }
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                
                Section(header: Text("SUB EMOTION")) {
                    Picker("Specific State", selection: $selectedSubEmotion) {
                        Text("Select sub-emotion").tag("")
                        ForEach(selectedEmotion.subEmotions, id: \.self) { sub in
                            Text(sub).tag(sub)
                        }
                    }
                }
                
                Section(header: Text("INTENSITY SCALE (1-4)")) {
                    Picker("Intensity Level", selection: $intensity) {
                        Text("1 - Mild").tag(1)
                        Text("2 - Moderate").tag(2)
                        Text("3 - Strong").tag(3)
                        Text("4 - Severe").tag(4)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }
                
                Section(header: Text("TRIGGER EVENT")) {
                    TextField("What happened? Contextualize here...", text: $triggerEvent)
                }
                
                Section(header: Text("ACTION TAKEN")) {
                    TextField("How did you respond?", text: $actionTaken)
                }
                
                Button(action: saveEntry) {
                    Text("Save Experience")
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 66/255, green: 81/255, blue: 186/255))
                        .cornerRadius(12)
                }
                .listRowBackground(Color.clear)
            }
            .navigationTitle("Log Experience")
            .navigationBarItems(leading: Button("Cancel") {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
    
    private func saveEntry() {
        let sub = selectedSubEmotion.isEmpty ? (selectedEmotion.subEmotions.first ?? "") : selectedSubEmotion
        let newLog = EmotionLog(timestamp: timestamp, coreEmotion: selectedEmotion, subEmotion: sub, intensity: intensity, triggerEvent: triggerEvent, actionTaken: actionTaken)
        dataManager.logs.insert(newLog, at: 0)
        presentationMode.wrappedValue.dismiss()
    }
}

// MARK: - PLACEHOLDER COMPLEMENTARY VIEWS (History Ledger & Export Engine)

struct HistoryLedgerView: View {
    @EnvironmentObject var dataManager: AppDataManager
    @State private var showClearConfirm = false
    
    private struct DayColumn: Identifiable { let id = UUID(); let _id = UUID(); let date: Date; let label: String; let segments: [Segment] }
    private struct Segment { let emotion: CoreEmotion; let ratio: CGFloat }
    
    private func startOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }
    
    private func last7DaysData() -> [DayColumn] {
        let calendar = Calendar.current
        let todayStart = startOfDay(Date())
        let days: [Date] = (0..<7).reversed().map { offset in
            calendar.date(byAdding: .day, value: -offset, to: todayStart) ?? todayStart
        }
        // Group logs by day start
        let logsByDay = Dictionary(grouping: dataManager.logs) { log in
            startOfDay(log.timestamp)
        }
        // Build columns
        return days.map { day in
            let dayLogs = logsByDay[day] ?? []
            // Sum intensities per emotion for the day
            var totals: [CoreEmotion: Int] = [:]
            for emotion in CoreEmotion.allCases { totals[emotion] = 0 }
            for log in dayLogs { totals[log.coreEmotion, default: 0] += log.intensity }
            let sum = totals.values.reduce(0, +)
            // If no data, create equal neutral gray zero; but to keep same height columns, we still fill with zero height segments
            let segments: [Segment]
            if sum > 0 {
                segments = totals
                    .filter { $0.value > 0 }
                    .sorted { $0.key.rawValue < $1.key.rawValue }
                    .map { (emotion, value) in
                        Segment(emotion: emotion, ratio: CGFloat(value) / CGFloat(sum))
                    }
            } else {
                segments = []
            }
            let formatter = DateFormatter()
            formatter.dateFormat = "E" // short weekday
            let label = formatter.string(from: day)
            return DayColumn(date: day, label: label, segments: segments)
        }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // 7-Day Stacked Column Chart
                VStack(alignment: .leading, spacing: 8) {
                    Text("Last 7 Days")
                        .font(.headline)
                        .padding(.horizontal)
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(last7DaysData(), id: \._id) { dayData in
                            VStack(spacing: 6) {
                                // Column
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Color(.systemGray6))
                                    VStack(spacing: 0) {
                                        ForEach(dayData.segments, id: \.emotion.rawValue) { seg in
                                            Rectangle()
                                                .fill(seg.emotion.color)
                                                .frame(height: max(0, seg.ratio) * 140)
                                        }
                                    }
                                }
                                .frame(width: 24, height: 140)
                                // Label
                                Text(dayData.label)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                
                // Existing list remains unchanged
                List(dataManager.logs) { log in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(log.subEmotion)
                                .font(.headline)
                            Spacer()
                            Text("Lv. \(log.intensity)")
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(log.coreEmotion.color.opacity(0.2))
                                .foregroundColor(log.coreEmotion.color)
                                .clipShape(Capsule())
                        }
                        Text("Trigger: \(log.triggerEvent)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                .listStyle(.insetGrouped)
                
            }
            .navigationTitle("History Ledger")
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Text("Clear All Logs")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.systemRed).opacity(0.1))
                            .foregroundColor(.red)
                            .cornerRadius(30)
                    }
                    .padding(.horizontal)
                    .alert("Clear All Logs?", isPresented: $showClearConfirm) {
                        Button("Delete", role: .destructive) {
                            dataManager.logs.removeAll()
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This will permanently delete all logs from this device.")
                    }
                    Spacer()
                        .frame(height: 3)
                }
                .padding(.top, 10)
                .background(.ultraThinMaterial)
            }
        }
    }
}

struct ExportEngineView: View {
    @EnvironmentObject var dataManager: AppDataManager
    @State private var exportURL: URL?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 60))
                    .foregroundColor(.secondary)
                Text("Export Engine")
                    .font(.headline)
                Text("Export your logs as a JSON file.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                if let exportURL = exportURL {
                    ShareLink(item: exportURL) {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Share JSON Export")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 66/255, green: 81/255, blue: 186/255))
                        .foregroundColor(.white)
                        .cornerRadius(30)
                        .shadow(radius: 4, y: 2)
                    }
                    .padding(.horizontal)
                } else {
                    Button(action: generateExport) {
                        HStack {
                            Image(systemName: "arrow.down.doc")
                            Text("Prepare JSON Export")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 66/255, green: 81/255, blue: 186/255))
                        .foregroundColor(.white)
                        .cornerRadius(30)
                        .shadow(radius: 4, y: 2)
                    }
                    .padding(.horizontal)
                }
                Spacer()
            }
            .navigationTitle("Export Engine")
            .safeAreaInset(edge: .bottom) {
                Color.clear
                    .frame(height: 6)
                    .background(.ultraThinMaterial)
            }
        }
    }
    
    private func generateExport() {
        do {
            let dtos = dataManager.logs.map { LogDTO(from: $0) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(dtos)
            let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("etrack_export_\(Int(Date().timeIntervalSince1970)).json")
            try data.write(to: tmpURL, options: [.atomic])
            self.exportURL = tmpURL
        } catch {
            print("Failed to generate export: \(error)")
            self.exportURL = nil
        }
    }
}

// MARK: - HELPERS & SUBVIEWS

struct ProgressRingView: View {
    var progress: Double
    var color: Color
    var icon: String
    var size: CGFloat
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(lineWidth: 6)
                .opacity(0.1)
                .foregroundColor(color)
            
            Circle()
                .trim(from: 0.0, to: CGFloat(min(progress, 1.0)))
                .stroke(style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                .foregroundColor(color)
                .rotationEffect(Angle(degrees: -90))
                .animation(.linear, value: progress)
            
            Image(systemName: icon)
                .font(.system(size: size * 0.35))
                .foregroundColor(color)
        }
        .frame(width: size, height: size)
    }
}

extension View {
    func maxWidth() -> some View {
        self.frame(maxWidth: .infinity)
    }
}

