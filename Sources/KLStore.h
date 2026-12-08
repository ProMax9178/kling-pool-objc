#import <Foundation/Foundation.h>
#import "KLModel.h"

NS_ASSUME_NONNULL_BEGIN

@interface KLStore : NSObject

@property (nonatomic, strong) NSMutableArray<KLAccount *> *accounts;
@property (nonatomic, strong) NSMutableArray<KLTask *> *tasks;
@property (nonatomic) BOOL busy;
@property (nonatomic) BOOL refreshing;
@property (nonatomic, copy, nullable) NSString *progress;
@property (nonatomic, copy, nullable) void (^onChange)(void);

+ (instancetype)shared;
- (void)notify;

- (double)totalPoints;
- (NSInteger)usableCount;

- (void)addAccount:(KLAccount *)seed completion:(void (^)(BOOL ok, NSString *msg))done;
- (void)deleteAccount:(KLAccount *)acc;

- (void)refreshAll:(void (^ _Nullable)(void))done;
- (void)claimDailyAll:(void (^)(NSString *msg))done;

- (void)generate:(NSDictionary *)opts completion:(void (^)(NSString *msg))done;

@end

NS_ASSUME_NONNULL_END
