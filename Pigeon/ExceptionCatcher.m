#import "ExceptionCatcher.h"
#import <mach-o/getsect.h>
#import <mach-o/dyld.h>
#import <string.h>

@implementation ExceptionCatcher

+ (BOOL)runCatching:(void (^)(void))block {
    @try {
        block();
        return YES;
    }
    @catch (NSException *exception) {
        return NO;
    }
}

+ (BOOL)entitlementsContain:(NSString *)needle {
    // Image 0 is the main executable. Its embedded entitlements plist is present
    // only when the build is signed with entitlements; absent on unsigned/dev
    // builds (and works whether the app code lives in the executable or a debug
    // dylib, unlike referencing _mh_execute_header directly).
    const struct mach_header *hdr = _dyld_get_image_header(0);
    if (hdr == NULL) { return NO; }
    unsigned long size = 0;
    uint8_t *data = getsectiondata((const struct mach_header_64 *)hdr, "__TEXT", "__entitlements", &size);
    if (data == NULL || size == 0) { return NO; }
    const char *n = needle.UTF8String;
    if (n == NULL) { return NO; }
    return memmem(data, size, n, strlen(n)) != NULL;
}

@end
