import SwiftUI

struct AdventureView: View {
    let store: GameStore
    @Binding var battle: BattleSession?
    var replayPrologue: () -> Void = {}
    @State private var path: [StageID] = []
    @State private var chapter: ChapterID = .river
    @State private var restart = false
    @State private var settings = false
    @State private var showFullMap = false

    private var current: Bool { store.campaign.chapter == chapter }
    private var unlocked: Bool { chapter.requirement.map(store.save.clears.contains) ?? true }
    private var route: [StageID] { CampaignBook.route(chapter) }
    private var activeSuppression: Threat? {
        current ? CampaignBook.suppression(chapter, branch: store.campaign.branch) : nil
    }
    private var nextStages: [StageID] {
        guard current else { return [] }
        return store.campaign.available
    }

    var body: some View {
        NavigationStack(path: $path) { content }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                // 1. Compact Scenic Chapter Banner + Integrated 3-Chapter Switcher
                heroBanner

                // 2. PRIMARY FOCAL POINT: Immediate Next Battle / Branch Choice / Chapter Preview
                primaryMissionSection

                // 3. Clean Compact 5-Step Progress Trail (with Expandable 6-Stage Route)
                compactProgressTrail

                // 4. Secondary Mode: Fixed-Lineup Hero Drills
                drillsEntryCard
            }
            .scenePadding()
            .padding(.bottom, 16)
        }
        .inkPage(backdrop: .map)
        .navigationTitle("超凡墨旗阵")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GameNavTitle(title: "超凡墨旗阵")
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    GameAudio.shared.play(.tap)
                    settings = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "gearshape.fill")
                            .font(.caption.bold())
                            .foregroundStyle(Ink.gold)
                        Text("设置")
                            .font(.system(.caption, design: .serif, weight: .bold))
                            .foregroundStyle(Ink.gold)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background { NineSliceBox(kind: .logBar) }
                }
                .accessibilityLabel("设置")
                .accessibilityIdentifier("open-settings")
            }
            .sharedBackgroundVisibility(.hidden)
            WalletToolbar(value: store.save.coins)
        }
        .sheet(isPresented: $settings) { SettingsView(store: store) }
        .navigationDestination(for: StageID.self) { stage in
            PreparationView(store: store, stage: stage, present: { battle = $0 })
        }
        .confirmationDialog("重新出征", isPresented: $restart, titleVisibility: .visible) {
            Button("开启\(chapter.name)") { store.startChapter(chapter) }
            Button("取消", role: .cancel) { }
        } message: {
            Text("本次路线与章内名册会重置。图鉴、通关记录和铜钱跨章保留。")
        }
        .onAppear { chapter = store.campaign.chapter }
        .onChange(of: battle?.id) { old, new in
            if let old, new == nil, let last = store.save.last,
               last.battle.id == old, last.success, path.last == last.battle.stage {
                path.removeLast()
            }
        }
    }

    // MARK: - 1. Scenic Banner + Integrated Chapter Switcher

    private var heroBanner: some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { proxy in
                Image(chapter.art)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                    .clipped()
                    .accessibilityHidden(true)
            }
            LinearGradient(colors: [Color.black.opacity(0.35), .clear, Ink.ground.opacity(0.92)],
                           startPoint: .top, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 0) {
                // Top Row: Scrollable 5-Chapter Switcher Pills
                HStack(spacing: 6) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(ChapterID.allCases) { item in
                                let active = chapter == item
                                let isUnlocked = item.requirement.map(store.save.clears.contains) ?? true
                                Button {
                                    GameAudio.shared.play(.tap)
                                    withAnimation(.easeOut(duration: 0.2)) { chapter = item }
                                } label: {
                                    HStack(spacing: 3) {
                                        if !isUnlocked {
                                            Image(systemName: "lock.fill").font(.system(size: 8))
                                        }
                                        Text(item.name)
                                            .font(.system(.caption2, design: .serif, weight: .black))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(active ? Ink.paper : Ink.paper.opacity(0.84))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background { NineSliceBox(kind: active ? .tagVermilion : .logBar) }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if let flag = store.save.flag {
                        Image("item-\(flag.rawValue)")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 22, height: 22)
                            .padding(3)
                            .background { NineSliceBox(kind: .logBar) }
                            .accessibilityLabel(flag.name)
                    }
                }

                Spacer()

                // Bottom Row: Chapter Name & Active Status Pill
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(chapter.name)
                            .font(.system(.title, design: .serif, weight: .black))
                            .foregroundStyle(Ink.paper)
                            .shadow(color: .black.opacity(0.8), radius: 3, y: 2)
                            .accessibilityAddTraits(.isHeader)
                        Text(chapter.subtitle)
                            .font(.caption.bold())
                            .foregroundStyle(Ink.gold)
                            .shadow(color: .black.opacity(0.65), radius: 1, y: 1)
                    }
                    Spacer()
                    if let suppressed = activeSuppression {
                        Label("已封 · \(suppressed.title)", systemImage: "checkmark.shield.fill")
                            .font(.caption2.bold())
                            .foregroundStyle(Ink.jadeBright)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background { NineSliceBox(kind: .logBar) }
                    } else if current {
                        Text("战力 \(store.save.teamPower) · \(store.campaign.step)/5 关")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(Ink.gold)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background { NineSliceBox(kind: .logBar) }
                    }
                }
            }
            .padding(13)
        }
        .frame(height: 158)
        .clipShape(.rect(cornerRadius: 12))
        .padding(6)
        .background { NineSliceBox(kind: .cardBoss) }
    }

    // MARK: - 2. PRIMARY FOCAL POINT (Immediate Unmistakable Next Action!)

    @ViewBuilder
    private var primaryMissionSection: some View {
        if let pending = store.save.pending {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("进行中的交锋")
                        .font(.caption.bold())
                        .foregroundStyle(Ink.paper)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background { NineSliceBox(kind: .tagVermilion) }
                    Spacer()
                    Text(CampaignBook.encounter(pending.stage).name)
                        .font(.system(.subheadline, design: .serif, weight: .black))
                        .foregroundStyle(Ink.inkDark)
                }
                Button {
                    GameAudio.shared.play(.battleStart)
                    battle = pending
                } label: {
                    HStack(spacing: 8) {
                        Image("ico_battle").resizable().scaledToFit().frame(width: 22, height: 22)
                        Text("继续未结算的交锋")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PressedButton(accented: true))
            }
            .padding(18)
            .gameCard(.cardActive)
        } else if !current || store.campaign.complete {
            // Non-current chapter preview OR completed chapter summary + equal branch preview cards
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: 10) {
                        Image(store.campaign.complete && current ? "emblem_victory" : "ico_tab_adventure")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 42, height: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.campaign.complete && current ? "\(chapter.name)已告捷！" : unlocked ? "准备出征\(chapter.name)" : "\(chapter.name) · 预览模式")
                                .font(.system(.headline, design: .serif, weight: .black))
                                .foregroundStyle(Ink.inkDark)
                            Text(chapter.summary)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Ink.inkSub)
                        }
                    }

                    if current, store.campaign.complete, let nextChapter = chapter.next {
                        Button {
                            GameAudio.shared.play(.tap)
                            chapter = nextChapter
                            restart = true
                        } label: {
                            Label("前往\(nextChapter.name)", systemImage: "arrow.right.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PressedButton(accented: true))
                    }

                    let reqText: String = chapter.requirement.map { "通关「\(CampaignBook.encounter($0).name)」后开放" } ?? "开启\(chapter.name)"
                    Button {
                        GameAudio.shared.play(.tap)
                        restart = true
                    } label: {
                        Text(!unlocked ? reqText : "开启\(chapter.name)（可走另一分岔）")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressedButton(accented: unlocked && !(current && store.campaign.complete && chapter.next != nil)))
                    .disabled(!unlocked)
                }
                .padding(17)
                .gameCard(.cardActive)

                // Equal-height Branch Preview Cards (Lets player inspect branching choices & terrains upfront!)
                VStack(alignment: .leading, spacing: 8) {
                    Text("本章分岔抉择预览 · 点击查看敌情与地势")
                        .font(.caption.bold())
                        .foregroundStyle(Ink.inkSub)
                    AdaptiveColumns(gap: 10) {
                        branchSpotlightCard(route[1], tag: "分岔 A", isPreview: true)
                        branchSpotlightCard(route[2], tag: "分岔 B", isPreview: true)
                    }
                }
            }
        } else if nextStages.count == 2 {
            // STEP 2 ACTIVE BRANCH FORK SPOTLIGHT
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("当前抉择 · 二选一分岔战")
                        .font(.caption.bold())
                        .foregroundStyle(Ink.paper)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background { NineSliceBox(kind: .tagVermilion) }
                    Spacer()
                    Text("胜者改写章末首领")
                        .font(.caption.bold())
                        .foregroundStyle(Ink.vermilion)
                }
                AdaptiveColumns(gap: 10) {
                    branchSpotlightCard(nextStages[0], tag: "路线 A", isPreview: false)
                    branchSpotlightCard(nextStages[1], tag: "路线 B", isPreview: false)
                }
            }
        } else if let stageId = nextStages.first {
            // SINGLE ACTIVE BATTLE HERO SPOTLIGHT CARD — Impossible to miss!
            heroSpotlightCard(stageId)
        }
    }

    private func heroSpotlightCard(_ id: StageID) -> some View {
        let encounter = CampaignBook.encounter(id)
        let story = CampaignStory.story(for: id)
        let stepNum = store.campaign.step + 1
        let leadEnemy = encounter.enemies.last?.hero ?? encounter.enemies.first?.hero
        let isBoss = encounter.boss

        return NavigationLink(value: id) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    HStack(spacing: 5) {
                        Image("ico_battle").resizable().scaledToFit().frame(width: 16, height: 16)
                        Text(isBoss ? "章末决战 · \(story.episodeNumber)" : "\(story.episodeNumber) · 第 \(stepNum)/5 战")
                            .font(.caption.bold())
                            .foregroundStyle(Ink.paper)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background { NineSliceBox(kind: .tagVermilion) }

                    Spacer()

                    HStack(spacing: 4) {
                        Image("ico_coin").resizable().scaledToFit().frame(width: 15, height: 15)
                        Text("赏 \(encounter.reward)")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(isBoss ? Ink.gold : Ink.vermilion)
                    }
                }

                HStack(alignment: .center, spacing: 13) {
                    if let leadEnemy {
                        ZStack(alignment: .bottom) {
                            Portrait(hero: leadEnemy)
                                .frame(width: 66, height: 66)
                                .clipShape(.rect(cornerRadius: 10))
                                .padding(4)
                                .background { NineSliceBox(kind: isBoss ? .tagVermilion : .logBar) }
                            Text("守将 \(leadEnemy.info.name)")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(Ink.paper)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background { NineSliceBox(kind: .logBar) }
                                .offset(y: 6)
                        }
                        .padding(.bottom, 6)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(encounter.name) · \(story.title)")
                            .font(.system(.title3, design: .serif, weight: .black))
                            .foregroundStyle(isBoss ? Ink.paper : Ink.inkDark)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Text(story.prologue.first?.line ?? encounter.caption)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(isBoss ? Ink.paper.opacity(0.88) : Ink.inkSub)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if isBoss {
                            HStack(spacing: 8) {
                                ForEach(encounter.threats, id: \.self) { threat in
                                    let sealed = threat == activeSuppression
                                    Label(sealed ? "\(threat.title)已封" : "警戒·\(threat.title)",
                                          systemImage: sealed ? "checkmark.shield.fill" : "flame.fill")
                                        .font(.caption2.bold())
                                        .foregroundStyle(sealed ? Ink.jadeBright : Ink.gold)
                                }
                            }
                        } else if let terrain = encounter.terrain {
                            Text("地势 · \(terrain.title)  ·  可上阵 \(store.campaign.population) 人")
                                .font(.caption2.bold())
                                .foregroundStyle(Ink.green)
                        } else {
                            Text("敌军 \(encounter.enemies.count) 名 · 可上阵 \(store.campaign.population) 人")
                                .font(.caption2.bold())
                                .foregroundStyle(Ink.green)
                        }
                    }
                    Spacer(minLength: 0)
                }

                // Big Glossy Primary Action Strip
                HStack(spacing: 8) {
                    Image("ico_battle").resizable().scaledToFit().frame(width: 20, height: 20)
                    Text(isBoss ? "决战\(encounter.name) · 前往备战" : "前往备战 · 立即出击")
                        .font(.system(.headline, design: .serif, weight: .black))
                    Spacer()
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.title3)
                }
                .foregroundStyle(Ink.paper)
                .shadow(color: .black.opacity(0.55), radius: 1, y: 1)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background { NineSliceBox(kind: .btnPrimary) }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .gameCard(isBoss ? .cardBoss : .cardActive)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id.rawValue)
        .accessibilityHint("进入\(encounter.name)备战")
    }

    private func branchSpotlightCard(_ id: StageID, tag: String, isPreview: Bool) -> some View {
        let encounter = CampaignBook.encounter(id)
        let leadEnemy = encounter.enemies.last?.hero ?? encounter.enemies.first?.hero
        return NavigationLink(value: id) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(tag)
                        .font(.caption2.bold())
                        .foregroundStyle(Ink.paper)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background { NineSliceBox(kind: isPreview ? .tabInactive : .tagVermilion) }
                    Spacer()
                    if let leadEnemy {
                        Portrait(hero: leadEnemy)
                            .frame(width: 28, height: 28)
                            .clipShape(.rect(cornerRadius: 6))
                    }
                }
                Text(encounter.name)
                    .font(.system(.headline, design: .serif, weight: .black))
                    .foregroundStyle(Ink.inkDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(encounter.caption)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Ink.inkSub)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text(isPreview ? "侦察敌情 →" : "选择此路 →")
                    .font(.caption.bold())
                    .foregroundStyle(Ink.paper)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background { NineSliceBox(kind: isPreview ? .btnSecondary : .btnPrimary) }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .gameCard(isPreview ? .cardParchment : .cardActive)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id.rawValue)
    }

    // MARK: - 3. Compact 5-Step Progress Trail (with Expandable Full 6-Stage Route)

    private var compactProgressTrail: some View {
        let step = current ? store.campaign.step : 0
        let labels = ["01", "分岔", "03", "04", "首领"]
        let branchesSet = store.save.routesCleared(in: chapter)

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                SectionTitle(title: "本章行军进度", iconName: "ico_tab_adventure")
                Button {
                    GameAudio.shared.play(.tap)
                    withAnimation(.easeInOut(duration: 0.22)) { showFullMap.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text(showFullMap ? "收起本卷" : "本卷 6 关")
                            .font(.caption2.bold())
                        Image(systemName: showFullMap ? "chevron.up" : "chevron.down")
                            .font(.caption2.bold())
                    }
                    .foregroundStyle(Ink.paper)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background { NineSliceBox(kind: .tabInactive) }
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { idx in
                    let done = current && idx < step
                    let active = current && idx == step
                    VStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .fill(done ? Ink.green : (active ? Ink.vermilion : Ink.ground.opacity(0.68)))
                                .frame(width: active ? 32 : 26, height: active ? 32 : 26)
                                .overlay(Circle().stroke(active ? Ink.gold : Ink.gold.opacity(0.55), lineWidth: active ? 2.5 : 1.2))
                            if done {
                                Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(.white)
                            } else if idx == 4 {
                                Image(systemName: "crown.fill").font(.system(size: 11)).foregroundStyle(Ink.gold)
                            } else {
                                Text("\(idx + 1)")
                                    .font(.system(.caption2, design: .rounded, weight: .black))
                                    .foregroundStyle(Ink.paper)
                            }
                        }
                        Text(labels[idx])
                            .font(.system(size: 10, weight: active ? .black : .semibold))
                            .foregroundStyle(active ? Ink.vermilion : Ink.inkSub)
                    }
                    if idx < 4 {
                        Rectangle()
                            .fill(done ? Ink.green : Ink.line)
                            .frame(height: 2.5)
                            .padding(.bottom, 16)
                    }
                }
            }
            .padding(.top, 2)

            HStack(spacing: 8) {
                routeSeal(label: Branch.upper.label(for: chapter), cleared: branchesSet.contains(.upper))
                routeSeal(label: Branch.lower.label(for: chapter), cleared: branchesSet.contains(.lower))
                Spacer(minLength: 4)
                NavigationLink {
                    CampaignAtlasView(
                        store: store,
                        onSelectChapter: { selected in chapter = selected },
                        onReplayPrologue: replayPrologue
                    )
                } label: {
                    HStack(spacing: 4) {
                        Image("ico_scroll").resizable().scaledToFit().frame(width: 14, height: 14)
                        Text("全境 \(CampaignBook.totalPlayableStages) 关 ▸")
                            .font(.caption2.bold())
                    }
                    .foregroundStyle(Ink.paper)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background { NineSliceBox(kind: .tagVermilion) }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("open-atlas")
            }

            if showFullMap {
                Divider().overlay(Ink.line)
                VStack(spacing: 7) {
                    ForEach(route, id: \.self) { id in
                        compactStageRow(id)
                    }
                }
            }
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 14)
        .gameCard(.cardParchment)
    }

    private func compactStageRow(_ id: StageID) -> some View {
        let encounter = CampaignBook.encounter(id)
        let playable = current && store.campaign.available.contains(id) && store.save.pending == nil
        let finished = store.save.clears.contains(id)
        return NavigationLink(value: id) {
            HStack(spacing: 10) {
                Text(encounter.boss ? "首领" : (encounter.isBranch ? "分岔" : "节点"))
                    .font(.caption2.bold())
                    .foregroundStyle(Ink.paper)
                    .frame(width: 38)
                    .padding(.vertical, 3)
                    .background { NineSliceBox(kind: encounter.boss || playable ? .tagVermilion : .tabInactive) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(encounter.name)
                        .font(.system(.subheadline, design: .serif, weight: .bold))
                        .foregroundStyle(Ink.inkDark)
                    Text(encounter.caption)
                        .font(.caption2)
                        .foregroundStyle(Ink.inkSub)
                        .lineLimit(1)
                }
                Spacer()
                if playable {
                    Text("可出战")
                        .font(.caption2.bold())
                        .foregroundStyle(Ink.vermilion)
                } else if finished {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Ink.green)
                } else {
                    Image(systemName: "eye").font(.caption).foregroundStyle(Ink.inkSub)
                }
            }
            .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
    }

    private func routeSeal(label: String, cleared: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: cleared ? "checkmark.seal.fill" : "circle.dashed")
                .font(.caption2.bold())
            Text(label)
                .font(.caption2.bold())
        }
        .foregroundStyle(cleared ? Ink.paper : Ink.paper.opacity(0.88))
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background { NineSliceBox(kind: cleared ? .btnSecondary : .tabInactive) }
    }

    // MARK: - 4. Secondary Mode: Fixed-Lineup Hero Drills

    private var drillsEntryCard: some View {
        NavigationLink {
            DrillListView(store: store, battle: $battle)
        } label: {
            HStack(spacing: 12) {
                Image("ico_formation")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 42, height: 42)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("名将演武")
                            .font(.system(.subheadline, design: .serif, weight: .black))
                            .foregroundStyle(Ink.inkDark)
                        Text("\(store.save.progress(.drills)) / \(CampaignBook.drills.count)")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(Ink.paper)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background { NineSliceBox(kind: .btnSecondary) }
                    }
                    Text("固定阵容兵法挑战 · 护后排 / 速破 / 奥义 / 祛疾 / 两翼 / 雷火")
                        .font(.caption)
                        .foregroundStyle(Ink.inkSub)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Ink.vermilion)
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 13)
            .gameCard(.cardParchment)
        }
        .buttonStyle(.plain)
    }
}
