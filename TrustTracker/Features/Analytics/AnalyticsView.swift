import SwiftUI

struct AnalyticsView: View {
    @EnvironmentObject private var account: AccountStore
    @State private var period = AudiencePeriod.week
    @State private var navigationPath = NavigationPath()

    var body: some View {
        let feed = account.feed(for: period)
        NavigationStack(path: $navigationPath) {
            overview(feed)
                .background(Color.workspace.ignoresSafeArea())
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: AudienceMetric.self) { metric in
                    if let feed { AudienceDetail(metric: metric, feed: feed) }
                }
        }
        .onChange(of: account.status) { navigationPath = NavigationPath() }
    }

    private func overview(_ feed: AudienceFeed?) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if feed == nil {
                    PageHeading(title: "Analytics")
                } else {
                    header
                }
                if account.sync != .idle || feed == nil {
                    AudienceSyncCard(firstSync: feed == nil)
                }
                if let feed {
                    VStack(spacing: 22) {
                        profileRow(feed)
                        Button {
                            navigationPath.append(AudienceMetric.growth)
                        } label: {
                            GrowthCard(feed: feed)
                        }
                    }
                    .padding(16)
                    .background(.white, in: RoundedRectangle(cornerRadius: 24))
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Audience").font(.title2.bold())
                        featuredMetric(feed)
                        HStack(spacing: 10) {
                            tile(.mutual, feed: feed, icon: "person.2.fill")
                            tile(.notFollowed, feed: feed, icon: "person.fill.badge.minus")
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var header: some View {
        HStack {
            PageHeading(title: "Analytics")
            Menu {
                Picker("Date range", selection: $period) {
                    ForEach(AudiencePeriod.allCases, id: \.self) { item in
                        Text(item.title).tag(item)
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(period.title).font(.system(size: 16, weight: .semibold))
                    Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .frame(height: 44)
                .background(.white, in: Capsule())
            }
            .fixedSize()
            .padding(.top, 14)
        }
    }

    private func profileRow(_ feed: AudienceFeed) -> some View {
        HStack(spacing: 10) {
            FeedAvatar(avatar: feed.avatar, size: 48)
                .padding(3)
                .overlay(Circle().stroke(Color.rose, lineWidth: 2))
            VStack(alignment: .leading, spacing: 3) {
                Text(feed.username)
                    .font(.system(size: 19, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(profileDetail(feed))
                    .font(.subheadline)
                    .foregroundStyle(Color.tabLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            Button {
                if account.status == .connected {
                    account.refresh()
                } else {
                    account.beginSignIn()
                }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.rose)
                    .frame(width: 44, height: 44)
                    .background(Color.workspace, in: Circle())
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Refresh data")
            .disabled(account.sync != .idle)
        }
    }

    private func profileDetail(_ feed: AudienceFeed) -> String {
        if feed.isDemo { return "Demo profile" }
        guard let lastSync = feed.lastSync else { return "Connected" }
        return "Synced " + lastSync.formatted(.relative(presentation: .named))
    }

    private func featuredMetric(_ feed: AudienceFeed) -> some View {
        Button {
            navigationPath.append(AudienceMetric.notFollowing)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "person.fill.badge.minus")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.rose)
                    .frame(width: 40, height: 40)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12))
                Text(AudienceMetric.notFollowing.rawValue)
                    .font(.system(size: 17, weight: .semibold))
                    .minimumScaleFactor(0.86)
                Spacer(minLength: 4)
                Text(feed.count(for: .notFollowing), format: .number).font(.title2.bold())
                chevron
            }
            .padding(16)
            .background(Color.control, in: RoundedRectangle(cornerRadius: 22))
        }
    }

    private func tile(_ metric: AudienceMetric, feed: AudienceFeed, icon: String) -> some View {
        Button {
            navigationPath.append(metric)
        } label: {
            VStack(alignment: .leading, spacing: 19) {
                HStack(spacing: 4) {
                    Text(feed.count(for: metric), format: .number).font(.title2.bold())
                    Spacer(minLength: 0)
                    HStack(spacing: -7) {
                        ForEach(feed.people(for: metric).prefix(2)) { person in
                            PersonAvatar(person: person, size: 27)
                                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                        }
                    }
                    Image(systemName: icon).font(.system(size: 15)).foregroundStyle(Color.rose)
                }
                HStack(spacing: 3) {
                    Text(metric.rawValue)
                        .font(.system(size: 16, weight: .semibold))
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    chevron
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.white, in: RoundedRectangle(cornerRadius: 22))
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(
            .tertiary)
    }
}
