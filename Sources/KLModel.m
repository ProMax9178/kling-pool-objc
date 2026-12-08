#import "KLModel.h"

NSString *KLTaskKindLabel(KLTaskKind k) { return k == KLTaskKindVideo ? @"视频" : @"图片"; }

NSString *KLTaskStateLabel(KLTaskState s) {
    switch (s) {
        case KLTaskStateQueued:  return @"排队中";
        case KLTaskStateRunning: return @"生成中";
        case KLTaskStateDone:    return @"已完成";
        case KLTaskStateFailed:  return @"失败";
    }
    return @"";
}

id KLDig(id obj, NSArray<NSString *> *path) {
    id cur = obj;
    for (NSString *k in path) {
        if (![cur isKindOfClass:[NSDictionary class]]) return nil;
        cur = ((NSDictionary *)cur)[k];
    }
    return cur;
}

@implementation KLAccount
- (instancetype)init {
    if ((self = [super init])) {
        _uid = [[NSUUID UUID] UUIDString];
        _email = @"";
        _password = @"";
        _cookies = [NSMutableDictionary dictionary];
        _region = @"auto";
        _note = @"";
        _lastError = @"";
    }
    return self;
}
- (BOOL)isCooling { return self.cooldownUntil > [[NSDate date] timeIntervalSince1970]; }
- (NSInteger)coolingMinutes {
    if (![self isCooling]) return 0;
    return (NSInteger)((self.cooldownUntil - [[NSDate date] timeIntervalSince1970]) / 60.0) + 1;
}
- (NSString *)pointsText {
    if (!self.points) return @"—";
    return [NSString stringWithFormat:@"%.2f", self.points.doubleValue];
}
- (NSString *)baseURL {
    // 网页登录拿到的会话（klingcn.web.api_st）走新站，接口是 klingai.com/api/*
    if (self.cookies[@"klingcn.web.api_st"]) return @"https://klingai.com/";
    return [self.region isEqualToString:@"intl"] ? @"https://klingai.com/" : @"https://klingai.kuaishou.com/";
}
- (NSString *)cookieHeader {
    NSMutableArray *parts = [NSMutableArray array];
    [self.cookies enumerateKeysAndObjectsUsingBlock:^(NSString *k, NSString *v, BOOL *stop) {
        [parts addObject:[NSString stringWithFormat:@"%@=%@", k, v]];
    }];
    return [parts componentsJoinedByString:@"; "];
}
- (NSDictionary *)toDict {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"uid"] = self.uid ?: @"";
    d[@"email"] = self.email ?: @"";
    d[@"password"] = self.password ?: @"";
    d[@"cookies"] = self.cookies ?: @{};
    d[@"region"] = self.region ?: @"auto";
    d[@"note"] = self.note ?: @"";
    if (self.points) d[@"points"] = self.points;
    d[@"cooldownUntil"] = @(self.cooldownUntil);
    d[@"lastError"] = self.lastError ?: @"";
    d[@"lastLogin"] = @(self.lastLogin);
    return d;
}
+ (instancetype)fromDict:(NSDictionary *)d {
    KLAccount *a = [KLAccount new];
    if (d[@"uid"]) a.uid = d[@"uid"];
    if (d[@"email"]) a.email = d[@"email"];
    if (d[@"password"]) a.password = d[@"password"];
    if ([d[@"cookies"] isKindOfClass:[NSDictionary class]]) {
        a.cookies = [NSMutableDictionary dictionaryWithDictionary:d[@"cookies"]];
    }
    if (d[@"region"]) a.region = d[@"region"];
    if (d[@"note"]) a.note = d[@"note"];
    a.points = d[@"points"];
    a.cooldownUntil = [d[@"cooldownUntil"] doubleValue];
    if (d[@"lastError"]) a.lastError = d[@"lastError"];
    a.lastLogin = [d[@"lastLogin"] doubleValue];
    return a;
}
@end

@implementation KLTask
- (instancetype)init {
    if ((self = [super init])) {
        _uid = [[NSUUID UUID] UUIDString];
        _accountEmail = @"";
        _prompt = @"";
        _state = KLTaskStateQueued;
        _resultURLs = [NSMutableArray array];
        _error = @"";
        _createdAt = [[NSDate date] timeIntervalSince1970];
    }
    return self;
}
- (NSString *)createdText {
    NSDateFormatter *f = [[NSDateFormatter alloc] init];
    f.dateFormat = @"MM-dd HH:mm";
    return [f stringFromDate:[NSDate dateWithTimeIntervalSince1970:self.createdAt]];
}
- (NSDictionary *)toDict {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"uid"] = self.uid ?: @"";
    d[@"accountEmail"] = self.accountEmail ?: @"";
    d[@"prompt"] = self.prompt ?: @"";
    d[@"kind"] = @(self.kind);
    if (self.remoteTaskId) d[@"remoteTaskId"] = self.remoteTaskId;
    d[@"state"] = @(self.state);
    d[@"resultURLs"] = self.resultURLs ?: @[];
    d[@"error"] = self.error ?: @"";
    d[@"createdAt"] = @(self.createdAt);
    return d;
}
+ (instancetype)fromDict:(NSDictionary *)d {
    KLTask *t = [KLTask new];
    if (d[@"uid"]) t.uid = d[@"uid"];
    if (d[@"accountEmail"]) t.accountEmail = d[@"accountEmail"];
    if (d[@"prompt"]) t.prompt = d[@"prompt"];
    t.kind = (KLTaskKind)[d[@"kind"] integerValue];
    t.remoteTaskId = d[@"remoteTaskId"];
    t.state = (KLTaskState)[d[@"state"] integerValue];
    if ([d[@"resultURLs"] isKindOfClass:[NSArray class]]) {
        t.resultURLs = [NSMutableArray arrayWithArray:d[@"resultURLs"]];
    }
    if (d[@"error"]) t.error = d[@"error"];
    t.createdAt = [d[@"createdAt"] doubleValue];
    return t;
}
@end
