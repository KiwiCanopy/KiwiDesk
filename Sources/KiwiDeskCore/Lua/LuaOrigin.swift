/// Who runs a piece of Lua code. A door that says nothing is a
/// `.callback`, so a new one is refused what needs the user (#4167).
public enum LuaOrigin: Sendable {
    /// The body of `init.lua`, run at every start and reload.
    case body
    /// A shortcut's or a gesture's own code: the user asked now.
    case userAct
    /// An event's, an `exec`'s or a script's: nobody asked just now,
    /// and many of them come with each start.
    case callback
}
