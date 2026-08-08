#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Small native helpers for guarding CloudKit, which cannot be made safe from
/// pure Swift: creating a `CKContainer` for a container the app isn't entitled
/// for raises a hard trap (not a catchable Swift error).
@interface ExceptionCatcher : NSObject

/// Runs `block`; returns YES if it completed, NO if it raised an NSException.
+ (BOOL)runCatching:(void (^)(void))block;

/// YES if the running executable's embedded code-signing entitlements contain
/// `needle` (e.g. the iCloud container id). Absent on unsigned/dev builds, so
/// this is how we know whether it's safe to touch CloudKit at all.
+ (BOOL)entitlementsContain:(NSString *)needle;

@end

NS_ASSUME_NONNULL_END
