import SwiftUI
import AppIntents

@main
struct KhanaTallyApp: App {
    var body: some Scene {
        WindowGroup { Home().preferredColorScheme(.light) }
    }
}

private let pine = Color(red:0.06, green:0.24, blue:0.20)
private let clay = Color(red:0.72, green:0.26, blue:0.11)
private let paper = Color(red:0.978, green:0.967, blue:0.931)
private let lime = Color(red:0.84, green:0.94, blue:0.59)

struct Home: View {
    @Environment(\.scenePhase) private var phase
    @State private var rows: [Entry] = []
    @State private var date = Date.now
    @State private var text = ""
    @State private var error = ""
    @State private var showGuide = false
    @State private var removing: Entry?
    @State private var busy = false
    @FocusState private var focus: Bool
    private let ticker = Timer.publish(every: 30, on:.main, in:.common).autoconnect()

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Image(systemName:"waveform").foregroundStyle(pine).padding(8).background(lime, in:Circle())
                Text("Khana Tally").font(.headline)
                Spacer()
                Button { showGuide = true } label: {
                    Image(systemName:"slider.horizontal.3").frame(width:44,height:44)
                }.accessibilityLabel("Siri, food portions and GPT settings")
            }.padding(.horizontal,22).padding(.top,6)
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:12) {
                        HStack {
                            Text("TODAY").tracking(2).font(.caption.bold()).foregroundStyle(lime)
                            Spacer()
                            Text(date,format:.dateTime.weekday(.abbreviated).day().month(.abbreviated)).font(.subheadline)
                        }
                        HStack(alignment:.firstTextBaseline,spacing:8) {
                            Text(rows.calories.formatted()).font(.system(size:64,weight:.semibold,design:.rounded)).minimumScaleFactor(0.5).lineLimit(1)
                            Text("kcal").font(.title3).foregroundStyle(lime)
                        }
                        Divider().overlay(.white.opacity(0.3))
                        Label("Estimated from \(rows.count) \(rows.count == 1 ? "entry" : "entries")",systemImage:"clock")
                            .font(.subheadline)
                    }.padding(22).foregroundStyle(.white).background(pine,in:RoundedRectangle(cornerRadius:26))
                    HStack {
                        Text("Meal log").font(.title2.bold())
                        Spacer()
                        Button { showGuide=true } label:{ Label("Siri tips",systemImage:"waveform").font(.subheadline.bold()) }.foregroundStyle(clay)
                    }
                    if rows.isEmpty {
                        VStack(alignment:.leading,spacing:14) {
                            Image(systemName:"waveform").font(.title).foregroundStyle(clay)
                            Text("“Hey Siri, log food in Khana Tally.”").font(.title3.weight(.semibold))
                            Text("When Siri asks what you ate, try “two idlis and a cup of chai.”").foregroundStyle(pine.opacity(0.78))
                            Divider()
                            Text("“Hey Siri, today’s calories in Khana Tally.”").font(.headline)
                        }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(.white,in:RoundedRectangle(cornerRadius:22))
                    }
                    ForEach(rows) { row in
                        rowView(row)
                        Divider()
                    }
                }.padding(22)
            }.scrollDismissesKeyboard(.interactively)
            VStack(alignment:.leading,spacing:8){
                if !error.isEmpty { Text(error).font(.callout).foregroundStyle(clay) }
                HStack {
                    TextField("What did you eat?",text:$text,axis:.vertical).lineLimit(1...3).focused($focus)
                        .padding(.leading,12).disabled(busy)
                    Button { Task { await add() } } label:{
                        Group {
                            if busy { ProgressView().tint(.white) }
                            else { Image(systemName:"arrow.up").font(.title3.bold()) }
                        }.frame(width:46,height:46).foregroundStyle(.white).background(pine,in:Circle())
                    }.disabled(busy || text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel("Save meal")
                }.padding(8).background(.white,in:RoundedRectangle(cornerRadius:30))
                Text("Use Siri or type a meal. Portions are estimates.").font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity)
            }.padding(.horizontal,20).padding(.vertical,10)
        }
        .background(paper.ignoresSafeArea()).foregroundStyle(pine).tint(pine)
        .sheet(isPresented:$showGuide){ Guide() }
        .task { await refresh() }
        .onChange(of:phase) { _, next in if next == .active { Task { await refresh() } } }
        .onReceive(ticker){ now in if !Calendar.current.isDate(now,inSameDayAs:date) { Task { await refresh() } } }
        .onReceive(NotificationCenter.default.publisher(for:.diaryChanged).receive(on:RunLoop.main)){ _ in Task { await refresh() } }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)){ _ in Task { await refresh() } }
        .confirmationDialog("Remove this meal?", isPresented: Binding(get:{removing != nil},set:{ if !$0 { removing=nil }}), titleVisibility:.visible,presenting:removing) { item in
            Button("Remove \(item.estimate.kcal) kcal",role:.destructive) {
                Task {
                    do { try await Diary.shared.delete(item.id); await refresh() }
                    catch { self.error = error.localizedDescription }
                }
            }
        }
    }
    private func rowView(_ row: Entry) -> some View {
        let e=row.estimate
        return VStack(alignment:.leading,spacing:8){
            HStack {
                Label(e.meal,systemImage:["Breakfast":"sunrise.fill","Lunch":"sun.max.fill","Dinner":"moon.stars.fill"][e.meal] ?? "cup.and.saucer.fill")
                    .font(.subheadline.bold()).foregroundStyle(clay)
                Text(row.date,style:.time).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("\(e.kcal) kcal").font(.headline)
                Button { removing=row } label:{ Image(systemName:"minus.circle").frame(width:32,height:40) }
                    .accessibilityLabel("Remove \(e.label)")
            }
            Text(e.label).font(.body)
            Text(e.source ?? "Standard portions").font(.caption).foregroundStyle(.secondary)
        }
    }
    @MainActor private func refresh() async {
        date = .now
        do { rows = try await Diary.shared.entries(on:date) }
        catch { self.error = "Could not read today's log." }
    }
    @MainActor private func add() async {
        guard !busy else { return }
        busy=true
        defer { busy=false }
        do {
            try await Diary.shared.log(text)
            error=""; text=""; focus=false
            await refresh()
        } catch { self.error = error.localizedDescription }
    }
}

struct Guide: View {
    @Environment(\.dismiss) private var dismiss
    @State private var paired = Pairing.load() != nil
    @State private var code = ""
    @State private var message = ""
    @State private var waiting = false
    @State private var clear = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Speak to Siri") {
                    Text("“Hey Siri, log food in Khana Tally.” Then say the foods and portions in English.")
                    Text("“Hey Siri, what is my calorie total for today in Khana Tally?”")
                    Text("Local time decides the meal. Breakfast 5 am–noon, lunch noon–4 pm, dinner 7–11 pm. Other times count as snacks. Today restarts at midnight.").font(.footnote)
                }
                Section("GPT estimates") {
                    Text("Optional. When paired, each meal description goes through your PC to OpenAI for an estimate. Only the current description is sent. Your daily total stays on this iPhone. API charges may apply.").font(.footnote)
                    if paired {
                        Button("Disconnect GPT",role:.destructive){
                            do { try Pairing.disconnect(); paired=false; message="" }
                            catch { message=error.localizedDescription }
                        }
                    } else {
                        SecureField("Paste PC pairing code",text:$code).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button(waiting ? "Connecting…" : "Connect and enable GPT") {
                            Task { await connect() }
                        }.disabled(code.isEmpty || waiting)
                    }
                    if !message.isEmpty {Text(message).font(.footnote)}
                }
                Section("Standard portions") {
                    Text("Offline estimates use ICMR–NIN Annexure 8 and US fruit data. One cup or bowl is 200 ml. A katori is counted as 100 ml. Chai and coffee include milk and sugar. Oil, size and recipes vary.").font(.footnote)
                    DisclosureGroup("View foods and calories") {
                        ForEach((try? FoodEngine.catalog()) ?? []) { food in
                            LabeledContent(food.name,value:"\(food.kcal) / \(food.unit)")
                        }
                    }
                    Link("Indian dietary guidelines · Annexure 8",destination:URL(string:"https://www.nin.res.in/downloads/DietaryGuidelinesforNINwebsite.pdf#page=117")!)
                }
                Section("Your data") {
                    Text("Entries stay on this iPhone until erased. Only today is shown. Siri handles voice recognition under your Apple settings. GPT can make mistakes. Use estimates for general tracking only.").font(.footnote)
                    Button("Erase all entries",role:.destructive){clear=true}
                }
            }.navigationTitle("Khana Tally").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done"){dismiss()} }
            .confirmationDialog("Erase all meals, including earlier days?",isPresented:$clear,titleVisibility:.visible) {
                Button("Erase all",role:.destructive) {
                    Task {
                        do { try await Diary.shared.eraseAll(); dismiss() }
                        catch { message=error.localizedDescription }
                    }
                }
            }
        }
    }
    @MainActor private func connect() async {
        waiting=true
        defer { waiting=false }
        do {
            let bridge = try Pairing(code)
            _ = try await bridge.request("")
            try bridge.save()
            paired=true; code=""; message="Connected. Listed foods also work offline."
        } catch { message="Check your pairing code, local network permission and the running PC helper." }
    }
}
