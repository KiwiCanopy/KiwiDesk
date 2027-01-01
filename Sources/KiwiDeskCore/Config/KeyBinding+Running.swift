extension KeyBinding {
    /// This row running `lua`, its action with a Space or a lineup
    /// renamed: the catalogue's label follows, one of the user's own
    /// stays. Every writer of a Space's or a lineup's rename goes
    /// through here (#4517).
    func running(_ lua: String) -> KeyBinding {
        guard lua != self.lua else { return self }
        var row = self
        row.lua = lua
        for label in [SpaceLuaArg.label(of:), LineupLuaArg.label(of:)] {
            guard let old = label(self.lua), old == self.label,
                let new = label(lua)
            else { continue }
            row.label = new
        }
        return row
    }
}
