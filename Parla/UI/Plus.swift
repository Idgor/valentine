import SwiftUI

struct Plus: View {
    private enum Page { case plus, packs }

    let minutes: Minutes
    enum Reason { case balance, empty, shortVoice }
    let reason: Reason
    let alternative: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Page
    @State private var selectedID: String?
    @State private var confirm = false
    @State private var completed: StoreItem?

    init(minutes: Minutes, reason: Reason = .balance, alternative: (() -> Void)? = nil) {
        self.minutes = minutes
        self.reason = reason
        self.alternative = alternative
        _page = State(initialValue: minutes.current != nil && !minutes.packs.isEmpty ? .packs : .plus)
    }

    private var hasPlans: Bool { minutes.current != nil || !minutes.plans.isEmpty }
    private var activePage: Page {
        if minutes.packs.isEmpty { return .plus }
        if !hasPlans { return .packs }
        return page
    }
    private var offer: StoreItem? {
        if activePage == .plus && minutes.current != nil { return nil }
        let items = activePage == .plus ? minutes.plans : minutes.packs
        return items.first { $0.id == selectedID } ?? items.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Wordmark()
                Spacer()
                RoundButton(icon: "xmark", label: "Close") { dismiss() }
                    .disabled(minutes.busy).accessibilityIdentifier("closeStore")
            }
            .padding(.horizontal, 22).padding(.top, 19)
            GeometryReader { geo in
                // Keep the offer, price and terms ahead of checkout in reading order.
                // When space is tight, let the entire page scroll together.
                let pinned = geo.size.height >= 620 && typeSize < .xxLarge && purchasableOffer != nil
                ScrollView {
                    let compact = geo.size.height < 620
                    VStack(spacing: compact ? 9 : 16) {
                        if reason != .balance, completed == nil, minutes.needsTopUp(voice: reason == .shortVoice),
                           reason != .shortVoice || minutes.remaining > 0 {
                            callOffer(compact: compact)
                        } else {
                            balance
                        }
                        VStack(spacing: 14) {
                            if let completed {
                                confirmation(completed)
                            } else {
                                catalog
                            }
                        }
                        .padding(.horizontal, 24)
                        if !pinned {
                            Spacer(minLength: 0)
                            checkout
                        }
                    }
                    .padding(.top, 10)
                    .frame(maxWidth: 520, minHeight: pinned ? 0 : geo.size.height)
                    .frame(maxWidth: .infinity)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if pinned { checkout.padding(.top, 14).background(Color.paper) }
                }
            }
        }
        .foregroundStyle(Color.ink).background(Color.paper.ignoresSafeArea())
        .buttonStyle(Press())
        .interactiveDismissDisabled(minutes.busy)
        .alert(activePage == .packs ? "Add \(offer?.minutes ?? 0) minutes?" : "Subscribe to Nuance AI Pro?", isPresented: $confirm) {
            Button("Confirm demo") { if let offer { buy(offer) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let offer, let plan = offer.pass {
                Text("\(offer.allowance)\n\(minutes.price(offer)) per \(plan.period). No payment will be taken.")
            } else if let offer {
                Text("This simulates a \(minutes.price(offer)) purchase on this device. No payment will be taken.")
            }
        }
        .refreshable { await minutes.refresh() }
        .onChange(of: minutes.user?.state?.policy.catalog) { selectedID = nil; completed = nil }
        .sensoryFeedback(.success, trigger: !minutes.isDemo && completed != nil) { _, confirmed in
            confirmed
        }
        .storeNotice(minutes)
    }

    @ViewBuilder private var catalog: some View {
        if hasPlans && !minutes.packs.isEmpty { tabs }
        if activePage == .packs {
            extraMinutes
        } else if hasPlans {
            subscription
        } else {
            caption(minutes.policy.message ?? (minutes.policy.purchasesEnabled
                ? "No matching products are available right now."
                : "Purchases are paused by the server."))
            #if DEBUG
            if minutes.user?.api is UserClient { catalogPreview }
            #endif
        }
        if let offer {
            if !minutes.policy.purchasesEnabled {
                caption(minutes.policy.message ?? "Purchases are paused.")
            } else if !minutes.isDemo && minutes.price(offer) == "—" {
                if minutes.loadingPrices {
                    ProgressView("Loading prices…").frame(minHeight: 58)
                } else {
                    caption(minutes.unavailableMessage(for: offer))
                    Button("Reload prices") { Task { await minutes.reloadPrices() } }
                        .frame(minHeight: 44)
                        .disabled(minutes.busy)
                        .accessibilityIdentifier("reloadPrices")
                }
            }
        }
    }

    private var purchasableOffer: StoreItem? {
        guard completed == nil, let offer, minutes.policy.purchasesEnabled,
              minutes.isDemo || minutes.price(offer) != "—" else { return nil }
        return offer
    }

    private var checkout: some View {
        VStack(spacing: 12) {
            if let offer = purchasableOffer {
                ActionButton(title: buttonTitle(offer)) {
                    if minutes.isDemo { confirm = true } else { buy(offer) }
                }
                .accessibilityIdentifier("buy")
                .disabled(!minutes.canBuy(offer))
                .opacity(minutes.canBuy(offer) ? 1 : 0.65)
            }
            footer
        }
        .padding(.horizontal, 24).padding(.bottom, 12)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
    }

    #if DEBUG
    // Static rows only. A preview must never enter checkout or change the server balance.
    private var catalogPreview: some View {
        VStack(spacing: 12) {
            Text("Preview only · US test prices")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.rust)
            ForEach(Offer.catalog) { offer in
                let item = StoreItem(offer)
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.pass == nil ? "Add minutes" : "Nuance AI Pro").font(.headline)
                        Text(item.pass == nil ? "\(item.minutes) minutes · One-time" : item.periodAllowance)
                            .font(.subheadline).foregroundStyle(Color.mutedInk)
                    }
                    Spacer()
                    Text(offer.samplePrice).font(.headline)
                }
                .padding(16).background(Color.wash, in: .rect(cornerRadius: 16))
            }
            caption("The staging catalog has no matching offers. Pull down to refresh.")
        }
        .accessibilityIdentifier("catalogPreview")
    }
    #endif

    private func callOffer(compact: Bool) -> some View {
        VStack(spacing: compact ? 2 : 10) {
            if !compact {
                ZStack {
                    SoundLines().frame(height: 84)
                    Portrait().frame(width: 92, height: 92)
                        .overlay(Circle().strokeBorder(Color.paper, lineWidth: 4))
                }
            }
            Text("Keep talking")
                .font(.custom("Georgia-Italic", size: 38, relativeTo: .title)).tracking(-1.3)
                .accessibilityIdentifier("callOffer")
            if reason == .shortVoice {
                caption("Voice calls need at least \(clockString(minutes.policy.voiceCapsSeconds?.first ?? 60)). You have \(minutes.available) left.")
                    .padding(.horizontal, 28)
            } else {
                caption("You’ve used all your call time.")
            }
            if let alternative {
                Button(reason == .shortVoice ? "Start a video call" : "Continue in Chat", action: alternative)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.rust)
                    .frame(minHeight: 44).disabled(minutes.busy)
                    .accessibilityIdentifier("callAlternative")
            }
        }
        .multilineTextAlignment(.center)
    }

    private struct Bucket: Identifiable {
        let id: String
        let name: String
        let seconds: Int
    }

    private var buckets: [Bucket] {
        let balance = minutes.balance
        return [
            Bucket(id: "trial", name: "First call", seconds: balance.trial),
            Bucket(id: "included", name: "Pro", seconds: balance.included),
            Bucket(id: "extra", name: "Extra", seconds: balance.extra)
        ].filter { $0.seconds > 0 }
    }

    private var balance: some View {
        let sources = buckets
        let heading = sources.count == 1 ? sources[0].name + " credit" : "Call time left"
        return VStack(spacing: 14) {
            ZStack {
                SoundLines().frame(height: 84)
                VStack(spacing: 3) {
                    Text(heading).font(.subheadline.weight(.medium)).foregroundStyle(Color.mutedInk)
                        .multilineTextAlignment(.center)
                    Text(minutes.available)
                        .font(.custom("Georgia-Italic", fixedSize: 57)).tracking(-2)
                        .lineLimit(1).minimumScaleFactor(0.65)
                        .contentTransition(.numericText(value: Double(minutes.remaining)))
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.42), value: minutes.remaining)
                        .accessibilityIdentifier("timeLeft")
                }
                .padding(.horizontal, 42)
                .background {
                    LinearGradient(stops: [
                        .init(color: .paper.opacity(0), location: 0),
                        .init(color: .paper, location: 0.18),
                        .init(color: .paper, location: 0.82),
                        .init(color: .paper.opacity(0), location: 1)
                    ], startPoint: .leading, endPoint: .trailing)
                }
            }
            if sources.count > 1 {
                HStack(spacing: 0) {
                    ForEach(sources) { source in
                        if source.id != sources.first?.id { Divider().frame(height: 31) }
                        VStack(spacing: 4) {
                            Text(clockString(source.seconds))
                                .font(.subheadline.weight(.semibold)).monospacedDigit()
                                .lineLimit(1).minimumScaleFactor(0.68)
                                .contentTransition(.numericText(value: Double(source.seconds)))
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.42), value: source.seconds)
                                .accessibilityIdentifier("bucket." + source.id)
                            Text(source.name).font(.footnote).foregroundStyle(Color.mutedInk)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 14)
                .background(Color.wash, in: .rect(cornerRadius: 19))
                .padding(.horizontal, 24)
            }
        }
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            tab(.plus, "Nuance AI Pro", id: "showPlans")
            tab(.packs, "Add minutes", id: "showPacks")
        }
        .padding(4).background(Color.wash, in: Capsule())
        .disabled(minutes.busy)
    }

    private func tab(_ destination: Page, _ label: String, id: String) -> some View {
        let selected = activePage == destination
        return Button { page = destination } label: {
            Text(label).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.72)
                .foregroundStyle(selected ? Color.paper : Color.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Color.ink : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var subscription: some View {
        VStack(spacing: 10) {
            if let access = minutes.balance.plan, let pass = access.item.pass {
                Text(pass.rawValue.capitalized + " · Nuance AI Pro")
                    .font(.custom("Georgia-Italic", size: 31, relativeTo: .title)).tracking(-1)
                    .multilineTextAlignment(.center).padding(.top, 5)
                HStack {
                    Text(access.item.periodAllowance)
                        .accessibilityIdentifier("planAllowance")
                    Spacer(minLength: 8)
                    Text(clockString(minutes.balance.included) + " left")
                        .monospacedDigit().foregroundStyle(Color.rust)
                        .accessibilityIdentifier("planRemaining")
                }
                .font(.subheadline.weight(.semibold))
                .padding(.top, 6)
                ProgressView(value: Double(minutes.balance.included), total: Double(access.item.seconds))
                    .tint(Color.rust)
                let next = Date(timeIntervalSince1970: Double(access.nextChangeAt))
                let date = next.formatted(date: .abbreviated, time: .omitted)
                caption(access.nextChangeAt < access.endsAt ? "Your minutes refresh on \(date)." : "Current billing period ends on \(date).")
                if let note = minutes.policy.planNote { caption(note) }
                if !minutes.packs.isEmpty {
                    ActionButton(title: "Add minutes", prominent: false) { page = .packs }
                        .accessibilityIdentifier("addToPlan")
                }
            } else {
                ForEach(minutes.plans) { item in
                    if let pass = item.pass {
                        option(item, identifier: minutes.user == nil ? pass.rawValue : item.id)
                    }
                }
                VStack(spacing: 3) {
                    Text("Renews automatically until canceled.")
                    if let note = minutes.policy.planNote { Text(note) }
                }
                .font(.footnote).multilineTextAlignment(.center).foregroundStyle(Color.mutedInk)
            }
        }
    }

    private var extraMinutes: some View {
        VStack(spacing: 10) {
            ForEach(minutes.packs) { item in
                option(item, identifier: minutes.user == nil ? "pack.\(item.minutes)" : item.id)
            }
            if let note = minutes.policy.packNote { caption(note) }
        }
    }

    private func option(_ item: StoreItem, identifier: String) -> some View {
        let selected = offer == item
        let price = minutes.price(item)
        let layout = typeSize >= .xLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 9))
        return Button { selectedID = item.id } label: {
            VStack(alignment: .leading, spacing: 12) {
                layout {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.pass == nil ? "\(item.minutes) minutes" : item.allowance)
                            .font(.headline)
                        Text(minutes.policy.voice ? "For voice and video calls" : "For video calls")
                            .font(.subheadline).foregroundStyle(Color.mutedInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: typeSize >= .xLarge ? .leading : .trailing, spacing: 4) {
                        if price != "—" {
                            Text(price).font(.headline).foregroundStyle(Color.rust)
                        }
                        if let pass = item.pass {
                            if price != "—" {
                                Text("per " + pass.period).font(.subheadline).foregroundStyle(Color.mutedInk)
                            }
                        } else {
                            Text("One-time").font(.subheadline).foregroundStyle(Color.mutedInk)
                        }
                    }
                }
                if item.pass != nil && minutes.policy.chat {
                    Divider()
                    Label(minutes.policy.unlimitedChat ? "Unlimited chat" : "Chat between calls", systemImage: "bubble.left.and.bubble.right")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Color.rust)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
            .padding(17).frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Color.vermilion.opacity(0.055) : .clear, in: .rect(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(selected ? Color.rust : Color.ink.opacity(0.2),
                                                                lineWidth: selected ? 1.4 : 1))
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .disabled(minutes.busy)
    }

    private func buttonTitle(_ offer: StoreItem) -> String {
        if minutes.busy { return "Checking…" }
        if offer.pass != nil { return "Subscribe" }
        return "Add \(offer.minutes) minutes"
    }

    private func confirmation(_ purchase: StoreItem) -> some View {
        VStack(spacing: 16) {
            PurchaseCheckmark()
            if purchase.pass != nil {
                Text("You’re on Nuance AI Pro.").font(.custom("Georgia-Italic", size: 34, relativeTo: .title))
                    .multilineTextAlignment(.center)
                caption((minutes.balance.plan?.item ?? purchase).periodAllowance + ".")
            } else {
                Text("\(purchase.minutes) minutes added")
                    .font(.custom("Georgia-Italic", size: 32, relativeTo: .title))
                    .multilineTextAlignment(.center)
                if minutes.user == nil { caption("Your extra minutes stay with you after Nuance AI Pro ends.") }
                else if let note = minutes.policy.packNote { caption(note) }
            }
            ActionButton(title: "Done") { dismiss() }.accessibilityIdentifier("finishPurchase")
            if !minutes.packs.isEmpty && minutes.policy.purchasesEnabled {
                Button("Add more minutes") { completed = nil; page = .packs }
                    .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    .accessibilityIdentifier("morePacks")
            }
        }
        .padding(.top, 8)
    }

    private var footer: some View {
        VStack(spacing: 9) {
            if let label = minutes.storeLabel {
                Text(label)
                    .font(.footnote.weight(.semibold)).foregroundStyle(Color.rust)
            }
            Text(minutes.policy.callLimits)
                .font(.footnote).foregroundStyle(Color.mutedInk).multilineTextAlignment(.center)
            StoreLinks(minutes: minutes, restoreID: "restoreStore")
        }
    }

    private func caption(_ message: String) -> some View {
        Text(message).multilineTextAlignment(.center).lineSpacing(2).font(.subheadline)
            .foregroundStyle(Color.mutedInk).padding(.vertical, 3)
    }

    private func buy(_ offer: StoreItem) {
        Task {
            if await minutes.purchase(item: offer) { completed = offer }
        }
    }
}

private struct PurchaseCheckmark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    var body: some View {
        Circle()
            .fill(Color.rust)
            .frame(width: 50, height: 50)
            .overlay {
                Path { path in
                    path.move(to: CGPoint(x: 13, y: 25))
                    path.addLine(to: CGPoint(x: 22, y: 34))
                    path.addLine(to: CGPoint(x: 37, y: 17))
                }
                .trim(from: 0, to: drawn || reduceMotion ? 1 : 0)
                .stroke(Color.paper, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.38)) { drawn = true }
            }
    }
}

extension AppPolicy {
    var callLimits: String {
        guard callsEnabled else { return "Calls are paused." }
        if let voice = voiceLimit(balance: maxCallSeconds), voice != maxCallSeconds {
            let voiceLimit = voice.isMultiple(of: 60) ? "\(voice / 60) min" : clockString(voice)
            return "Up to \(voiceLimit) per voice call and \(callLimit) per video call."
        }
        return "Up to \(callLimit) per call."
    }
}

extension View {
    func storeNotice(_ minutes: Minutes, enabled: Bool = true) -> some View {
        alert("Nuance", isPresented: Binding(get: { enabled && minutes.notice != nil }, set: { if !$0 { minutes.notice = nil } })) {
            Button("OK") {}
        } message: { Text(minutes.notice ?? "") }
    }
}
