import Foundation

/// Whether a write failed because the disk, or the user's share of
/// it, is full. Foundation wraps the reason or names it itself.
enum OutOfSpace {
    static func caused(_ error: any Error) -> Bool {
        let error = error as NSError
        switch (error.domain, error.code) {
        case (NSCocoaErrorDomain, NSFileWriteOutOfSpaceError),
            (NSPOSIXErrorDomain, Int(ENOSPC)),
            (NSPOSIXErrorDomain, Int(EDQUOT)):
            return true
        default: return error.underlyingErrors.contains(where: caused)
        }
    }
}
