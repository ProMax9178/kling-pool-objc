#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, KLTaskKind) { KLTaskKindVideo = 0, KLTaskKindImage = 1 };
typedef NS_ENUM(NSInteger, KLTaskState) {
    KLTaskStateQueued = 0, KLTaskStateRunning = 1, KLTaskStateDone = 2, KLTaskStateFailed = 3
};

extern NSString *KLTaskKindLabel(KLTaskKind k);
extern NSString *KLTaskStateLabel(KLTaskState s);

@interface KLAccount : NSObject
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSString *email;
@property (nonatomic, copy) NSString *password;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *cookies;
@property (nonatomic, copy) NSString *region;        // auto / cn / intl
@property (nonatomic, copy) NSString *note;
@property (nonatomic, strong, nullable) NSNumber *points;
@property (nonatomic) double cooldownUntil;
@property (nonatomic, copy) NSString *lastError;
@property (nonatomic) double lastLogin;

- (BOOL)isCooling;
- (NSInteger)coolingMinutes;
- (NSString *)pointsText;
- (NSString *)baseURL;
- (NSString *)cookieHeader;
- (NSDictionary *)toDict;
+ (instancetype)fromDict:(NSDictionary *)d;
@end

@interface KLTask : NSObject
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSString *accountEmail;
@property (nonatomic, copy) NSString *prompt;
@property (nonatomic) KLTaskKind kind;
@property (nonatomic, copy, nullable) NSString *remoteTaskId;
@property (nonatomic) KLTaskState state;
@property (nonatomic, strong) NSMutableArray<NSString *> *resultURLs;
@property (nonatomic, copy) NSString *error;
@property (nonatomic) double createdAt;

- (NSString *)createdText;
- (NSDictionary *)toDict;
+ (instancetype)fromDict:(NSDictionary *)d;
@end

/// 安全取值：a.b.c
id _Nullable KLDig(id _Nullable obj, NSArray<NSString *> *path);

NS_ASSUME_NONNULL_END
