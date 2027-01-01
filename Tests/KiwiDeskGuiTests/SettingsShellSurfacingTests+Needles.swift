import Foundation

@testable import KiwiDesk

/// The needle map behind `SettingsShellSurfacingTests`, split off at the
/// §2.1 ceiling (#1365) — one file per concern, the test in the
/// suite's own file and the register here.
extension SettingsShellSurfacingTests {
    /// file (under Sources/KiwiDesk) → needles that must
    /// survive in its comment-stripped, whitespace-squashed
    /// source.
    static let needles: [String: [String]] = [
        "Settings/SettingsView.swift": [
            // Advanced draws its sidebar beside every page; Simple
            // draws none (#4152 ▸ Ruling 1).
            "if!model.showsSimple{SettingsSidebar(model:model,"
                + "rail:rail)",
            // Every root keeps the banners above its page, the Lua
            // editor's arm too (#4152 ▸ Ruling 7).
            "}else{VStack(spacing:0){banners.arrivalStep(0)detailPane}",
            "VStack(spacing:0){bannersLuaEditorTab(model:model)}",
            // Simple is one column: each Space card is its own
            // preview (#2777).
            "ifmodel.showsSimple{VStack(spacing:0){"
                + "banners.arrivalStep(0)SimpleScreen(model:model)}",
            // About is a sheet the shell hosts, opened through the
            // action the shell hands Home (#1536).
            ".sheet(item:$aboutRequest)",
            ".environment(\\.openAbout){aboutRequest=AboutRequest()}",
            // A page the target just hid is repaired to the
            // sidebar's first row: a page is always shown (#18,
            // #4152 ▸ Ruling 5).
            ".onChange(of:model.editingStoredProfile){_,_in"
                + "model.settleLanding()}",
            // A link takes the one door, which refuses what the
            // stored-profile axis hides (#2690).
            ".environment(\\.settingsNavigate){model.navigate(to:$0)}",
            // The window's width decides the rail alone, read once
            // from the shell's own geometry (#4152 ▸ Ruling 6).
            "GeometryReader{geoinshell(rail:SettingsShellWidth"
                + ".drawsRail(window:geo.size.width))}",
            // The Mac Checklist's one read (#1365) is the
            // shell's, so the page summary and the section count
            // one snapshot: on appear, and again when the window
            // comes forward from System Settings. Either line
            // alone leaves a card that never updates.
            // The boxed-in offer (#2756) refreshes beside it, and
            // again on every screen change; its alert is the
            // shell's, so Screens and both checklists ask one.
            ".onAppear{model.refreshMacChecklist()"
                + "model.refreshPicturePermission()"
                + "model.refreshScreenOffer()"
                + "firstRunVisible=FirstRunState.shouldShow(",
            ".onReceive(NotificationCenter.default.publisher("
                + "for:NSApplication.didBecomeActiveNotification"
                + ")){_inmodel.refreshMacChecklist()"
                + "model.refreshPicturePermission()"
                + "model.refreshScreenOffer()}",
            ".onReceive(NotificationCenter.default.publisher("
                + "for:NSApplication.didChangeScreenParametersNotification"
                + ")){_inmodel.refreshScreenOffer()}",
            ".screenShiftAlert(model)",
        ],
        "Settings/SettingsView+Chrome.swift": [
            // A moving page passes under the header (#4152).
            "SettingsShellHeader(model:model,branch:shellBranch,"
                + "blocks:blocks).zIndex(1)",
            // The save pill FLOATS over the page at every width
            // (#678, owner 2026-08-09; #4152): an overlay, so it
            // reserves no layout space, and the only save surface.
            ".overlay(alignment:.bottom){SettingsFooter(model:model)"
                + ".padding(.bottom,SettingsMetrics.savePillLift)"
                + ".padding(.leading,inset).animation("
                + "reduceMotion?nil:pillShift,value:shellBranch)}",
        ],
        "Settings/SettingsView+Detail.swift": [
            // One page column, no preview column beside it
            // (#4152 ▸ Ruling 5).
            "vardetailPane:someView{contentColumn}",
            // The 14c banner heads whatever page shows (#4152).
            "iffirstRunVisible{FirstRunBanner(",
        ],
        "Settings/SettingsFooter.swift": [
            // The pill exists only while the draft does —
            // grey-don't-hide's one exempted surface here.
            "ifhasWork{pill"
        ],
        "Settings/SettingsFooter+Unsaved.swift": [
            // The count line is a BUTTON only while the draft
            // has attributed rows — at zero there is no list
            // to open, so it stays plain text — and its N is
            // the ROW COUNT of the very list the popover
            // renders, one source, so sentence and list
            // cannot disagree (owner 2026-08-10: the settings
            // count said "1" over a three-row family).
            "letrows=SettingsDiffRowSource.rows(for:model)",
            "if!rows.isEmpty{countButton(count:rows.count)",
            // The button's popover renders the one diff-rows
            // renderer (turn 9's third view of the draft, moved
            // from the header chip 2026-08-10) — needle through
            // the popover body so a count that stops opening
            // the list reds.
            "SettingsDiffRowsView("
                + "rows:SettingsDiffRowSource.rows(for:model)",
        ],
        "Settings/SettingsView+Reveal.swift": [
            // A resolved hit lands whatever the screen count
            // (#2654, #2690).
            "guardletrequestelse{return}"
                + "model.nav.pendingReveal=nil"
                + "guardletresolved=request.resolved("
                + "editingStoredProfile:model.editingStoredProfile)"
                + "else{return}model.navigate(to:resolved.destination)"
        ],
        "Settings/SettingsHeaderBar+Fit.swift": [
            // A page's header names it and answers it (#4152 ▸ Ruling 4).
            "Text(destination.title)",
            "PageSummaryLine(model:model,destination:destination)",
            // Every rung draws the chip, inline or under the
            // summary, and keeps its name (#4152 ▸ 2b).
            "ViewThatFits(in:.horizontal){inline(nameCap:nil)"
                + "inline(nameCap:Self.nameFloor)"
                + "stacked(font:Self.titleFont)"
                + "stacked(font:Self.smallTitleFont)"
                + "stacked(font:Self.smallTitleFont,truncates:true)}",
            "ifdestination.showsProfileContext{"
                + "profileChip(nameCap:nameCap).fixedSize()}switchRoom",
            "ifdestination.showsProfileContext{"
                + "profileChip(nameCap:nil)",
            // The rungs count the switch the shell draws over them.
            "ifSettingsRootSwitch.shows(model){"
                + "SettingsRootSwitch.Room(model:model)}",
        ],
        "Settings/SettingsRootSwitch.swift": [
            "staticfuncshows(_model:SettingsModel)->Bool{!model.editingLua}"
        ],
        "Settings/SettingsShellHeader.swift": [
            // Every page is Advanced's, so the root switch draws
            // on every page, the Lua editor alone without it
            // (#2737 ruling 1, owner 2026-10-29).
            "ifSettingsRootSwitch.shows(model){"
                + "SettingsRootSwitch(model:model)",
            ".overlay(alignment:.topTrailing){rootSwitch}",
        ],
        "Settings/PageSummaryLine.swift": [
            // The conflict shout is drawn beside or under the line.
            "ifletshout{ViewThatFits(in:.horizontal){"
        ],
        "Settings/SettingsSidebar.swift": [
            // The sidebar offers what the ONE predicate reaches
            // and opens a row through the one navigation verb.
            "SettingsSidebarOrder.offered("
                + "editingStoredProfile:model.editingStoredProfile)",
            "ForEach(groups,id:\\.title){group($0)}",
            "SettingsSidebarRow(destination:destination,"
                + "selected:model.destination==destination,"
                + "rail:rail){"
                + "model.navigate(to:destination)}",
            // The list is one Tab stop whose arrows open the page
            // beside, never wrapping, focus staying in the list.
            ".onMoveCommand(perform:step)",
            // A click takes no focus: the refusal clears it (#991).
            ".background{ClickRingRefusal{listFocused=false}}",
            // The panel's content starts below the window's
            // buttons (`SettingsWindowButtonsTests`).
            "Color.clear.frame(height:Self.buttonClearance)searchEntry",
            "guardorder.indices.contains(next)else{return}"
                + "model.browse(to:order[next])",
            // The rail keeps search behind its glyph (Ruling 2).
            "ifrail{railSearchButton}else{search{_in}}",
            // The rail's popover lays results in its flow, so it
            // fits them rather than standing at a fixed height.
            "search(inline:true){_inrailSearch=false}",
            // The search wiring is one-line-wiring territory
            // (architect review 2026-08-10): swap any closure
            // for a stub and Places or the value column dies
            // with every suite green. Needles on the USE sites.
            "context:searchContext",
            "value:{[weakmodel]keyin"
                + "model?.searchValue(for:key)}",
            // A navigation remounts the field (owner, 2026-08-10).
            "model.land(on:$0)},inline:inline,"
                + "onTab:inline?nil:{FocusSource.shared.stated()"
                + "listFocused=true})"
                + ".id(model.destination)",
            // An open shows the selected row, below the fold too.
            "ScrollView{pageList}"
                + ".onAppear{reader.scrollTo(model.destination)}",
        ],
        "Settings/HeaderSearch.swift": [
            // The predicate the query-only panel rests on: a
            // `{ true }` here re-opens #1468 with every use-site
            // needle green (guard-prover, 2026-09-15).
            "varsearching:Bool{!query.trimmed.isEmpty}",
            "ifinline{VStack(alignment:.leading,spacing:8){field"
                + "ifsearching{resultList}}}",
            // A bare Return commits a first hit only for a TYPED
            // query; "nothing before a query" is
            // `SettingsSearch.results`' (`SettingsSearchTests` ▸
            // `emptyQuery`), not re-derived here (#1470).
            "lethits=hitsguard!hits.isEmpty",
            // A forward Tab reaches the list the key loop skips.
            "onCommit:commitHighlighted,onTab:onTab,",
            "??(searching?hits.first:nil)",
            "if!now{resetCursor()}}",
            // ⌘K focuses the field one hop later, because a
            // same-update focus write is dropped.
            "Task{@MainActorinfocused=true}",
            "Button(\"\",action:open)"
                + ".keyboardShortcut(\"k\",modifiers:.command)",
        ],
        "Settings/HeaderSearch+Results.swift": [
            // The panel opens only WITH a query (#1470): the
            // field takes the window's arrival focus, so a panel
            // with rows before a query popped over Home on every
            // open (#1468).
            "iffocused,searching{resultCard}"
        ],
        "Settings/SettingsSearchField.swift": [
            // Escape on an EMPTY field resigns focus (#1030).
            ".onExitCommand{iftext.isEmpty{focus.wrappedValue=false}"
                + "else{text=\"\"}}"
        ],
        "Settings/Support/SupportStrip.swift": [
            // The footer draws the ONE update-state view (#1536).
            "UpdateStateRow(store:model.updater.updates",
            // A search hit lands on the link itself (#4152).
            ".searchAnchored(SettingsCatalog.general.whatsNew)",
            ".searchAnchored(SettingsCatalog.general.tour)",
            ".searchAnchored(SettingsCatalog.general.about)",
        ],
        "Settings/Support/UpdateStateRow.swift": [
            // The open answer says why the check is greyed, in the
            // line, and offers the window first (#1849).
            "case.answering:sentence(Self.closeAnswerFirst)showWindow"
                + "checkAgain(enabled:false,"
        ],
        "Settings/Support/AboutSheet.swift": [
            // …and so does About, so the two cannot drift.
            "UpdateStateRow(store:store,check:check)"
        ],
        "Settings/Sections/GeneralSection.swift": [
            // The support strip and footer sit at General's foot
            // (#1536, #4152 ▸ Ruling 1).
            "SupportStrip(model:model)"
        ],
        // The checklist's ticks DRAW the one `verdicts` value the
        // count reads (#1365) — a face assembling its own ticks
        // from `MacSetting.allCases` drew six under "of 4" with
        // every suite green.
        "Settings/Components/MacChecklist/MacChecklistTicks.swift": [
            "verdicts=model.macChecklistVerdicts",
            "ForEach(Array(verdicts.enumerated()),id:\\.offset){"
                + "tick($0.element)}",
        ],
        "Settings/SettingsSearchRow.swift": [
            // Enrichment is a surfacing branch: consulting the
            // closure is not drawing its answer.
            "ifletshownValue{Text(shownValue)"
        ],
        "Settings/SettingsModel+EditTarget.swift": [
            // A dirty draft reaching a clean transition
            // retires the first-run banner (through the
            // injected-domain seam).
            "ifisDirty{"
                + "FirstRunState.retire(preferences)}"
        ],
        "Settings/SettingsWindowController.swift": ["model.prepareToShow("],
        // A FRESH open lands on the last page, repaired to one
        // it can draw; a shown window keeps its page (#4152).
        "Settings/SettingsModel+Show.swift": [
            // The landing settles after the target does.
            "settleSimpleTarget()settleLanding()",
            "letlanding=SettingsSidebarOrder.landing("
                + "destination,editingStoredProfile:"
                + "editingStoredProfile)guardlanding!=destination"
                + "else{return}",
        ],
        "Settings/SettingsModel+Navigate.swift": [
            // Every page opens through one door, which refuses a
            // page the target hides (#18).
            "guarddestination.isReachable(editingStoredProfile:"
                + "editingStoredProfile)else{return}"
                + "ifdestination!=self.destination{closeOpenRow()}"
                + "self.destination=destination",
            // A sidebar arrow keeps focus in the list (#4152 2b).
            "navigate(to:destination)nav.navigationMovesFocus=false",
        ],
        "Settings/FirstRunBanner.swift": [
            // Dismiss retires permanently and unmounts.
            "FirstRunState.retire(model.preferences)"
                + "visible=false"
        ],
    ]
}
