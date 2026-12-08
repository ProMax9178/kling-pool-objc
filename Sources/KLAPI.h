#import <Foundation/Foundation.h>
#import "KLModel.h"

NS_ASSUME_NONNULL_BEGIN

typedef void (^KLLoginBlock)(NSDictionary<NSString *, NSString *> *cookies, BOOL ok, NSString *msg);

@interface KLAPI : NSObject

+ (instancetype)shared;

- (void)loginEmail:(NSString *)email
          password:(NSString *)password
        completion:(KLLoginBlock)done;

- (void)fetchProfile:(KLAccount *)a
         completion:(void (^)(NSDictionary * _Nullable profile, NSString * _Nullable err))done;

- (void)fetchPoints:(KLAccount *)a
         completion:(void (^)(double points, NSString * _Nullable err))done;

- (void)claimDaily:(KLAccount *)a
        completion:(void (^)(BOOL ok))done;

- (void)submit:(KLAccount *)a
       payload:(NSDictionary *)payload
    completion:(void (^)(NSString * _Nullable taskId, NSString * _Nullable err))done;

- (void)poll:(KLAccount *)a
      taskId:(NSString *)taskId
      onTick:(void (^ _Nullable)(NSInteger st))tick
  completion:(void (^)(NSDictionary * _Nullable data, NSString * _Nullable err))done;

- (void)downloadURLFor:(KLAccount *)a
                workId:(NSString *)workId
            completion:(void (^)(NSString * _Nullable url))done;

- (void)fetchData:(NSString *)urlStr
       completion:(void (^)(NSData * _Nullable data, NSString * _Nullable err))done;

@end

NS_ASSUME_NONNULL_END
