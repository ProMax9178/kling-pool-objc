#import <Foundation/Foundation.h>
#include <stdint.h>

/// Linux 的 clang 没有 Darwin 版 compiler-rt，`@available` 展开后会引用这个符号。
/// 这里用系统的版本号自己实现一份，语义与 Darwin 一致：
/// 返回非 0 表示当前系统 >= 请求的版本。
int __isPlatformVersionAtLeast(uint32_t platform, uint32_t major,
                               uint32_t minor, uint32_t subminor) {
    (void)platform;
    NSOperatingSystemVersion v = [[NSProcessInfo processInfo] operatingSystemVersion];
    NSInteger m = v.majorVersion, n = v.minorVersion, p = v.patchVersion;
    if (m != (NSInteger)major) return m > (NSInteger)major;
    if (n != (NSInteger)minor) return n > (NSInteger)minor;
    return p >= (NSInteger)subminor;
}
