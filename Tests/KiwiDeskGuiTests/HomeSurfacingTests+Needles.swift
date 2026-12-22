import Foundation

@testable import KiwiDesk

/// The needle map behind `HomeSurfacingTests`, split off at the
/// §2.1 ceiling (#1365) — one file per concern, the test in the
/// suite's own file and the register here.
extension HomeSurfacingTests {
    /// file (under Sources/KiwiDesk) → needles that must
    /// survive in its comment-stripped, whitespace-squashed
    /// source.
    static let needles: [String: [String]] = [
        "Settings/SettingsView.swift": [
            // Advanced draws its sidebar beside every page; Simple
            // draws none (#4152 ▸ Ruling 1).
            "if!model.showsSimple{SettingsSidebar(model:model,"
                + "rail:rail)",
            // Simple is one column with no preview panel: each
            // Space card is its own preview (#2777).
            "ifmodel.showsSimple{SimpleScreen(model:model)",
            "!model.showsSimple&&SettingsDetailPanelOffer.offers(",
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
            // The measured band is published ONCE, from the
            // shell's own geometry and on the page column: every
            // responsive decision below reads it from the
            // environment rather than measuring again (#4152).
            "letwindow=geo.size.widthletwidth=SettingsWidthClass.of("
                + "column:SettingsWidthClass.column(window:window))"
                + "shell(width,rail:SettingsWidthClass.drawsRail("
                + "window:window)).environment(\\.settingsWidth,width)",
            // Widening back into the docked band retires the
            // card's per-mount answer — a one-line `onChange`
            // whose deletion nothing else notices, and whose
            // absence is what both docs would then describe
            // wrongly (architecture review, 2026-08-11).
            ".onChange(of:width){_,nowin"
                + "ifnow.docksPanel{previewShown=false}}",
            // The Mac Checklist's one read (#1365) is the
            // shell's, so the Home card and the section count
            // one snapshot: on appear, and again when the window
            // comes forward from System Settings. Either line
            // alone leaves a card that never updates.
            // The boxed-in offer (#2756) refreshes beside it, and
            // again on every screen change; its alert is the
            // shell's, so Screens and both checklists ask one.
            ".onAppear{model.refreshMacChecklist()"
                + "model.refreshScreenOffer()"
                + "firstRunVisible=HomeFirstRunState.shouldShow(",
            ".onReceive(NotificationCenter.default.publisher("
                + "for:NSApplication.didBecomeActiveNotification"
                + ")){_inmodel.refreshMacChecklist()"
                + "model.refreshScreenOffer()}",
            ".onReceive(NotificationCenter.default.publisher("
                + "for:NSApplication.didChangeScreenParametersNotification"
                + ")){_inmodel.refreshScreenOffer()}",
            ".screenShiftAlert(model)",
        ],
        "Settings/SettingsView+Chrome.swift": [
            // The save pill FLOATS over the content (#678
            // redesign spec; owner overturned the docked
            // footer 2026-08-09) —
            // an overlay, so it reserves no layout space, and
            // it re-centres on the content column while a
            // panel is DOCKED. Below the row breakpoint the
            // overlay is empty and the bar mounts as a
            // sibling instead (17a): both halves are needled,
            // because either one alone leaves a width band
            // with no save affordance at all.
            "x:-(dockedPanelWidth(width)??0)/2",
            "ifwidth.docksSavePill{"
                + "SettingsFooter(model:model,docked:true)}",
            // The detached preview and its offer are drawn
            // where the band decides them (17a) — needles
            // through the overlay bodies, since a consult that
            // mounts nothing leaves every narrow window with
            // no preview and the whole suite green.
            // ONE needle over both overlays IN SEQUENCE: the
            // order is the fix (`.overlay` composes outward, so
            // the card must be applied after the pill or the
            // pill covers it and eats its grab bar's clicks),
            // and two independent strings could not see a swap
            // (guard-prover, 2026-08-11).
            ".overlay(alignment:.bottomTrailing){"
                + "showPreviewOffer(width)}"
                + ".overlay(alignment:.bottom){"
                + "if!width.docksSavePill{"
                + "SettingsFooter(model:model)",
            ".overlay(alignment:.topTrailing){"
                + "detachedPreview(width)}",
        ],
        "Settings/SettingsView+Detail.swift": [
            // The two-column detail consults the ONE offer set
            // and DRAWS the panel through it (#678 redesign
            // spec) — needle through the branch body, the
            // Monitors lesson.
            "ifpanelDocked(width){"
                + "SettingsTheme.hairline.frame(width:1)"
                + "SettingsDetailPanel(",
            // The 14c banner heads whatever page shows (#4152).
            "iffirstRunVisible{HomeFirstRunBanner(",
        ],
        "Settings/SettingsFloatingPanel.swift": [
            // The gesture is declared in the view that takes
            // the preview as an already-built child, never in
            // the one that constructs it (gui-layout.md ▸ responsive
            // width). Moving `@GestureState` up is a one-line
            // edit that reintroduces a per-frame rebuild of a
            // draft diff and a schematic, and nothing but this
            // needle would notice — the symptom is stutter
            // under a pointer.
            // ONE needle spanning the declaration and its
            // owner, because the file-wide match this started
            // as was satisfied by the property existing
            // ANYWHERE in the file — including inside
            // `SettingsFloatingPanel`, which is the violation
            // (guard-prover, 2026-08-11: the mutation this
            // comment describes stayed green).
            "structMovableCard<Content:View>:View{"
                + "letbounds:CGSizeletclose:()->Void"
                + "@Stateprivatevarmoved:CGSize=.zero"
                + "@GestureStateprivatevardragging:CGSize=.zero"
                + "@ViewBuilderletcontent:Content"
        ],
        "Settings/SettingsView+Preview.swift": [
            // The card mounts through the band predicate, and
            // its close is per-mount state — never a stored
            // preference (`DetailPanelTests` owns that half).
            "ifdetachedPreviewShown(width){"
                + "letdestination=model.destination",
            "close:{previewShown=false}",
            // A new area gets a new card: without the key the
            // structural position is identical across a
            // destination change and the card's travel
            // survives it.
            ".id(destination)",
            // The offer exists exactly where the card does
            // not: 17a drops the preview's COLUMN, never the
            // preview, so an area that has one always has a
            // way to it. Both branches read the ONE form
            // derivation, which is what makes "exactly one of
            // three" provable at all.
            "ifpreviewForm(width)==.offer{"
                + "Button{previewShown=true}label:{"
                + "showPreviewLabel}",
            "guardpanelOfferedelse{returnnil}"
                + "returnSettingsPreviewForm.at("
                + "width,shown:previewShown)",
        ],
        "Settings/SettingsFooter.swift": [
            // The bar exists only while the draft does —
            // grey-don't-hide's one exempted surface here —
            // and its two forms are one view (17a): same
            // verbs, different physics.
            "ifhasWork{bar",
            "ifdocked{dockedBar}else{pill}",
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
        "Settings/SettingsHeaderBar.swift": [
            // A page's header names it and answers it: Home's
            // card summary, moved (#4152 ▸ Ruling 4).
            "Text(destination.title)",
            "PageSummaryLine(model:model,destination:destination)",
            "ifdestination.showsProfileContext{profileChip}",
            // Every page is Advanced's, so the root switch draws
            // on every page, the Lua editor alone without it
            // (#2737 ruling 1, owner 2026-10-29).
            "if!model.editingLua{SettingsRootSwitch(model:model)}",
        ],
        "Settings/PageSummaryLine.swift": [
            // The conflict shout is drawn under the title.
            "ifletshout{Label(text:shout)}"
        ],
        "Settings/SettingsSidebar.swift": [
            // The sidebar offers what the ONE predicate reaches
            // and opens a row through the one navigation verb.
            "SettingsSidebarOrder.offered("
                + "editingStoredProfile:model.editingStoredProfile)",
            "ForEach(groups,id:\\.title){group($0)}",
            "SettingsSidebarRow(destination:destination,"
                + "selected:model.destination==destination,"
                + "rail:rail){model.navigate(to:destination)}",
            // The rail keeps search behind its glyph (Ruling 2).
            "ifrail{railSearchButton}else{search{_in}}",
            // The search wiring is one-line-wiring territory
            // (architect review 2026-08-10): swap any closure
            // for a stub and Places or the value column dies
            // with every suite green. Needles on the USE sites.
            "context:searchContext",
            "value:{[weakmodel]keyin"
                + "model?.searchValue(for:key)}",
            // A navigation remounts the field (owner, 2026-08-10).
            ".environment(\\.settingsWidth,.wide).id(model.destination)",
        ],
        "Settings/HeaderSearch.swift": [
            // The predicate the query-only panel rests on: a
            // `{ true }` here re-opens #1468 with every use-site
            // needle green (guard-prover, 2026-09-15).
            "varsearching:Bool{!query.trimmed.isEmpty}",
            // A bare Return commits a first hit only for a TYPED
            // query; "nothing before a query" is
            // `SettingsSearch.results`' (`SettingsSearchTests` ▸
            // `emptyQuery`), not re-derived here (#1470).
            "lethits=hitsguard!hits.isEmpty",
            "??(searching?hits.first:nil)",
            "if!now{resetCursor()}collapseIfIdle()",
            // The narrow entry collapses on idle, not on blur.
            ".onChange(of:panelHovered){_,_incollapseIfIdle()}",
            "if!focused,!panelHovered,!searching{expanded=false}",
            // The collapsed entry is a BRANCH in the body, and
            // the only thing standing between a 720 pt window
            // and a clipped control — needle through both
            // arms, since either one deleted leaves a band
            // with no search at all.
            "ifcollapsed{collapsedEntry}else{fieldEntry}",
            "privatevarcollapsed:Bool{"
                + "width.collapsesChrome&&!expanded}",
            // Opening focuses in the same act — one hop later,
            // because the field does not exist in the update
            // that opens it and a same-update focus write is
            // dropped — and ⌘K reaches the collapsed entry
            // rather than a field that is not on screen.
            "expanded=trueTask{@MainActorinfocused=true}",
            "Button(\"\",action:open)"
                + ".keyboardShortcut(\"k\",modifiers:.command)",
        ],
        "Settings/HeaderSearch+Results.swift": [
            // The panel opens only WITH a query (#1470): the
            // field takes the window's arrival focus, so a panel
            // with rows before a query popped over Home on every
            // open (#1468).
            "iffocused||panelHovered,searching{resultCard}"
        ],
        "Settings/SettingsSearchField.swift": [
            // Escape on an EMPTY field resigns focus (#1030).
            ".onExitCommand{iftext.isEmpty{focus.wrappedValue=false}"
                + "else{text=\"\"}}"
        ],
        "Settings/Home/HomeSupportStrip.swift": [
            // The footer draws the ONE update-state view (#1536).
            "UpdateStateRow(store:model.updater.updates",
            // A search hit lands on the link itself (#4152).
            ".searchAnchored(SettingsCatalog.general.whatsNew)",
            ".searchAnchored(SettingsCatalog.general.tour)",
            ".searchAnchored(SettingsCatalog.general.about)",
        ],
        "Settings/Home/UpdateStateRow.swift": [
            // The open answer says why the check is greyed, in the
            // line, and offers the window first (#1849).
            "case.answering:sentence(Self.closeAnswerFirst)showWindow"
                + "checkAgain(enabled:false,"
        ],
        "Settings/Home/AboutSheet.swift": [
            // …and so does About, so the two cannot drift.
            "UpdateStateRow(store:store,check:check)"
        ],
        "Settings/Sections/GeneralSection.swift": [
            // The support strip and footer sit at General's foot
            // (#1536, #4152 ▸ Ruling 1).
            "HomeSupportStrip(model:model)"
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
                + "HomeFirstRunState.retire(preferences)}"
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
        "Settings/SettingsModel+Converge.swift": [
            // Every page opens through one door, which refuses a
            // page the target hides (#18).
            "guarddestination.isReachable(editingStoredProfile:"
                + "editingStoredProfile)else{return}"
                + "self.destination=destination"
        ],
        "Settings/HomeFirstRunBanner.swift": [
            // Dismiss retires permanently and unmounts.
            "HomeFirstRunState.retire(model.preferences)"
                + "visible=false"
        ],
    ]
}
