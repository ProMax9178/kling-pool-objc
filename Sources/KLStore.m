#import "KLStore.h"
#import "KLAPI.h"
#import "KLKit.h"
#import <Security/Security.h>

static NSString *const kService = @"com.lxp.klingpool";
static NSString *const kAccountsKey = @"kling.accounts";
static NSString *const kTasksKey = @"kling.tasks";

static void KLSaveKeychain(NSString *key, NSData *data) {
    NSDictionary *q = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kService,
        (__bridge id)kSecAttrAccount: key
    };
    SecItemDelete((__bridge CFDictionaryRef)q);
    NSMutableDictionary *add = [q mutableCopy];
    add[(__bridge id)kSecValueData] = data;
    add[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlock;
    SecItemAdd((__bridge CFDictionaryRef)add, NULL);
}

static NSData *KLLoadKeychain(NSString *key) {
    NSDictionary *q = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kService,
        (__bridge id)kSecAttrAccount: key,
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne
    };
    CFTypeRef out = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &out) != errSecSuccess) return nil;
    NSData *d = (__bridge_transfer NSData *)out;
    return d;
}

@interface KLStore ()
@property (nonatomic, strong) NSMutableArray<KLAccount *> *candidates;
@property (nonatomic, strong) KLTask *activeTask;
@end

@implementation KLStore

+ (instancetype)shared {
    static KLStore *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [KLStore new];
        [s load];
    });
    return s;
}

- (void)notify {
    if (self.onChange) self.onChange();
}

#pragma mark - 存取

- (void)load {
    self.accounts = [NSMutableArray array];
    self.tasks = [NSMutableArray array];

    NSData *ad = KLLoadKeychain(kAccountsKey);
    if (ad) {
        id arr = [NSJSONSerialization JSONObjectWithData:ad options:0 error:nil];
        if ([arr isKindOfClass:[NSArray class]]) {
            for (NSDictionary *d in (NSArray *)arr) {
                if ([d isKindOfClass:[NSDictionary class]]) [self.accounts addObject:[KLAccount fromDict:d]];
            }
        }
    }
    NSData *td = [[NSUserDefaults standardUserDefaults] dataForKey:kTasksKey];
    if (td) {
        id arr = [NSJSONSerialization JSONObjectWithData:td options:0 error:nil];
        if ([arr isKindOfClass:[NSArray class]]) {
            for (NSDictionary *d in (NSArray *)arr) {
                if ([d isKindOfClass:[NSDictionary class]]) [self.tasks addObject:[KLTask fromDict:d]];
            }
        }
    }
}

- (void)persistAccounts {
    NSMutableArray *arr = [NSMutableArray array];
    for (KLAccount *a in self.accounts) [arr addObject:[a toDict]];
    NSData *d = [NSJSONSerialization dataWithJSONObject:arr options:0 error:nil];
    if (d) KLSaveKeychain(kAccountsKey, d);
}

- (void)persistTasks {
    NSMutableArray *arr = [NSMutableArray array];
    for (KLTask *t in self.tasks) [arr addObject:[t toDict]];
    NSData *d = [NSJSONSerialization dataWithJSONObject:arr options:0 error:nil];
    if (d) [[NSUserDefaults standardUserDefaults] setObject:d forKey:kTasksKey];
}

#pragma mark - 统计

- (double)totalPoints {
    double sum = 0;
    for (KLAccount *a in self.accounts) sum += a.points ? a.points.doubleValue : 0;
    return sum;
}

- (NSInteger)usableCount {
    double now = [[NSDate date] timeIntervalSince1970];
    NSInteger n = 0;
    for (KLAccount *a in self.accounts) {
        if (a.points && a.points.doubleValue > 0 && a.cooldownUntil <= now) n++;
    }
    return n;
}

#pragma mark - 登录与额度

- (void)ensureLogin:(KLAccount *)input completion:(void (^)(KLAccount *acc, BOOL ok))done {
    KLAccount *acc = [KLAccount fromDict:[input toDict]];

    // 网页登录的会话：用 profile 接口验活，别拿积分接口判死刑
    if (acc.cookies[@"klingcn.web.api_st"]) {
        [[KLAPI shared] fetchProfile:acc completion:^(NSDictionary *profile, NSString *err) {
            if (profile) {
                acc.lastError = @"";
                if (!acc.email.length || [acc.email hasPrefix:@"用户"]) {
                    NSString *name = profile[@"userName"];
                    NSString *uid = [profile[@"userId"] description];
                    if ([name isKindOfClass:[NSString class]] && name.length > 0) acc.email = name;
                    else if (uid.length) acc.email = [@"用户" stringByAppendingString:uid];
                }
                [[KLAPI shared] fetchPoints:acc completion:^(double p, NSString *pe) {
                    if (p >= 0) acc.points = @(p);
                    done(acc, YES);
                }];
            } else {
                acc.lastError = err ?: @"登录态失效";
                done(acc, NO);
            }
        }];
        return;
    }

    if (acc.cookies.count > 0) {
        [[KLAPI shared] fetchPoints:acc completion:^(double p, NSString *err) {
            if (p >= 0) {
                acc.points = @(p);
                acc.lastError = @"";
                done(acc, YES);
            } else {
                [self loginWithPassword:acc completion:done];
            }
        }];
        return;
    }
    [self loginWithPassword:acc completion:done];
}

- (void)loginWithPassword:(KLAccount *)acc completion:(void (^)(KLAccount *, BOOL))done {
    if (acc.password.length == 0) {
        acc.lastError = @"cookie 失效且未保存密码";
        done(acc, NO);
        return;
    }
    [[KLAPI shared] loginEmail:acc.email password:acc.password
                    completion:^(NSDictionary<NSString *,NSString *> *cookies, BOOL ok, NSString *msg) {
        if (!ok) {
            acc.lastError = msg;
            acc.points = nil;
            done(acc, NO);
            return;
        }
        acc.cookies = [NSMutableDictionary dictionaryWithDictionary:cookies];
        acc.lastLogin = [[NSDate date] timeIntervalSince1970];
        acc.lastError = @"";
        [[KLAPI shared] fetchPoints:acc completion:^(double p, NSString *err) {
            if (p >= 0) acc.points = @(p);
            done(acc, YES);
        }];
    }];
}

- (void)refreshAll:(void (^)(void))done {
    self.refreshing = YES;
    [self notify];
    [self refreshAt:0 completion:^{
        self.refreshing = NO;
        [self persistAccounts];
        [self notify];
        if (done) done();
    }];
}

- (void)refreshAt:(NSUInteger)i completion:(void (^)(void))done {
    if (i >= self.accounts.count) { done(); return; }
    KLAccount *acc = self.accounts[i];
    [self ensureLogin:acc completion:^(KLAccount *updated, BOOL ok) {
        if (i < self.accounts.count) self.accounts[i] = updated;
        [self refreshAt:i + 1 completion:done];
    }];
}

- (void)claimDailyAll:(void (^)(NSString *))done {
    self.busy = YES;
    [self notify];
    [self claimAt:0 success:0 completion:^(NSInteger success) {
        self.busy = NO;
        [self persistAccounts];
        [self notify];
        NSString *msg = [NSString stringWithFormat:@"已为 %ld 个账号领取", (long)success];
        done(msg);
    }];
}

- (void)claimAt:(NSUInteger)i success:(NSInteger)success completion:(void (^)(NSInteger))done {
    if (i >= self.accounts.count) { done(success); return; }
    KLAccount *acc = self.accounts[i];
    [self ensureLogin:acc completion:^(KLAccount *logged, BOOL ok) {
        if (i < self.accounts.count) self.accounts[i] = logged;
        if (!ok) { [self claimAt:i + 1 success:success completion:done]; return; }
        [[KLAPI shared] claimDaily:logged completion:^(BOOL claimed) {
            NSInteger s = success + (claimed ? 1 : 0);
            [[KLAPI shared] fetchPoints:logged completion:^(double p, NSString *err) {
                if (p >= 0 && i < self.accounts.count) {
                    KLAccount *cur = self.accounts[i];
                    cur.points = @(p);
                }
                [self claimAt:i + 1 success:s completion:done];
            }];
        }];
    }];
}

#pragma mark - 账号增删

- (void)addAccount:(KLAccount *)seed completion:(void (^)(BOOL, NSString *))done {
    [self ensureLogin:seed completion:^(KLAccount *acc, BOOL ok) {
        NSInteger found = -1;
        for (NSUInteger i = 0; i < self.accounts.count; i++) {
            if ([self.accounts[i].email isEqualToString:acc.email]) { found = (NSInteger)i; break; }
        }
        if (found >= 0) self.accounts[(NSUInteger)found] = acc;
        else [self.accounts addObject:acc];
        [self persistAccounts];
        [self notify];
        done(ok, ok ? @"已添加" : (acc.lastError.length ? acc.lastError : @"登录失败"));
    }];
}

- (void)deleteAccount:(KLAccount *)acc {
    for (NSUInteger i = 0; i < self.accounts.count; i++) {
        if ([self.accounts[i].uid isEqualToString:acc.uid]) {
            [self.accounts removeObjectAtIndex:i];
            break;
        }
    }
    [self persistAccounts];
    [self notify];
}

#pragma mark - 生成

- (void)generate:(NSDictionary *)opts completion:(void (^)(NSString *))done {
    NSString *prompt = opts[@"prompt"] ?: @"";
    NSString *trimmed = [prompt stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) { done(@"提示词不能为空"); return; }

    self.busy = YES;
    self.progress = @"刷新额度…";
    [self notify];

    [self refreshAll:^{
        double now = [[NSDate date] timeIntervalSince1970];
        NSMutableArray<KLAccount *> *cands = [NSMutableArray array];
        for (KLAccount *a in self.accounts) {
            if (a.points && a.points.doubleValue > 0 && a.cooldownUntil <= now) [cands addObject:a];
        }
        [cands sortUsingComparator:^NSComparisonResult(KLAccount *a, KLAccount *b) {
            return [b.points compare:a.points];
        }];

        if (cands.count == 0) {
            self.busy = NO;
            self.progress = nil;
            [self notify];
            done(@"没有可用账号");
            return;
        }
        self.candidates = cands;
        [self tryCandidateAt:0 opts:opts completion:done];
    }];
}

- (void)tryCandidateAt:(NSUInteger)i opts:(NSDictionary *)opts completion:(void (^)(NSString *))done {
    if (i >= self.candidates.count) {
        self.busy = NO;
        self.progress = nil;
        [self notify];
        done(@"所有账号都失败了");
        return;
    }
    KLAccount *cand = self.candidates[i];
    KLTaskKind kind = (KLTaskKind)[opts[@"kind"] integerValue];

    self.progress = [NSString stringWithFormat:@"尝试 %lu/%lu · %@",
                     (unsigned long)(i + 1), (unsigned long)self.candidates.count, cand.email];
    [self notify];

    NSDictionary *payload = (kind == KLTaskKindVideo) ? [self videoPayload:opts] : [self imagePayload:opts];

    [[KLAPI shared] submit:cand payload:payload completion:^(NSString *taskId, NSString *err) {
        if (!taskId) {
            [self coolDown:cand error:err ?: @"提交失败"];
            KLShowToast([NSString stringWithFormat:@"%@ 失败，换下一个", cand.email]);
            [self tryCandidateAt:i + 1 opts:opts completion:done];
            return;
        }

        KLTask *task = [KLTask new];
        task.accountEmail = cand.email;
        task.prompt = opts[@"prompt"] ?: @"";
        task.kind = kind;
        task.remoteTaskId = taskId;
        task.state = KLTaskStateRunning;
        [self.tasks insertObject:task atIndex:0];
        self.activeTask = task;
        [self persistTasks];
        [self notify];

        self.progress = [NSString stringWithFormat:@"%@ 生成中…", cand.email];
        [self notify];

        [[KLAPI shared] poll:cand taskId:taskId onTick:^(NSInteger st) {
            self.progress = [NSString stringWithFormat:@"状态 %ld", (long)st];
            [self notify];
        } completion:^(NSDictionary *data, NSString *pollErr) {
            if (!data) {
                task.state = KLTaskStateFailed;
                task.error = pollErr ?: @"失败";
                [self persistTasks];
                [self coolDown:cand error:pollErr ?: @"失败"];
                [self notify];
                KLShowToast([NSString stringWithFormat:@"%@ 失败，换下一个", cand.email]);
                [self tryCandidateAt:i + 1 opts:opts completion:done];
                return;
            }
            [self collectResults:task account:cand data:data index:0 urls:[NSMutableArray array]
                      completion:^(NSMutableArray<NSString *> *urls) {
                task.resultURLs = urls;
                task.state = urls.count > 0 ? KLTaskStateDone : KLTaskStateFailed;
                if (urls.count == 0) task.error = @"没有产物";
                [self persistTasks];
                [self notify];

                [[KLAPI shared] fetchPoints:cand completion:^(double p, NSString *e) {
                    for (KLAccount *a in self.accounts) {
                        if ([a.uid isEqualToString:cand.uid] && p >= 0) { a.points = @(p); break; }
                    }
                    [self persistAccounts];
                    [self notify];

                    self.busy = NO;
                    self.progress = nil;
                    [self notify];

                    if (urls.count > 0) {
                        done([NSString stringWithFormat:@"完成，用了 %@", cand.email]);
                    } else {
                        [self tryCandidateAt:i + 1 opts:opts completion:done];
                    }
                }];
            }];
        }];
    }];
}

- (void)collectResults:(KLTask *)task account:(KLAccount *)cand data:(NSDictionary *)data
                 index:(NSUInteger)i urls:(NSMutableArray<NSString *> *)urls
            completion:(void (^)(NSMutableArray<NSString *> *))done {
    NSArray *works = KLDig(data, @[@"works"]);
    if (![works isKindOfClass:[NSArray class]] || i >= works.count) { done(urls); return; }

    NSDictionary *w = works[i];
    NSString *res = KLDig(w, @[@"resource", @"resource"]);
    NSString *workId = w[@"workId"];

    if ([workId isKindOfClass:[NSString class]] && [workId length] > 0) {
        [[KLAPI shared] downloadURLFor:cand workId:workId completion:^(NSString *better) {
            if (better.length > 0) [urls addObject:better];
            else if ([res isKindOfClass:[NSString class]] && res.length > 0) [urls addObject:res];
            [self collectResults:task account:cand data:data index:i + 1 urls:urls completion:done];
        }];
    } else {
        if ([res isKindOfClass:[NSString class]] && res.length > 0) [urls addObject:res];
        [self collectResults:task account:cand data:data index:i + 1 urls:urls completion:done];
    }
}

- (void)coolDown:(KLAccount *)cand error:(NSString *)err {
    for (KLAccount *a in self.accounts) {
        if ([a.uid isEqualToString:cand.uid]) {
            a.lastError = err;
            a.cooldownUntil = [[NSDate date] timeIntervalSince1970] + 30 * 60;
            break;
        }
    }
    [self persistAccounts];
    [self notify];
}

#pragma mark - 请求体

- (NSString *)cameraJSON {
    return @"{\"type\":\"empty\",\"horizontal\":0,\"vertical\":0,\"zoom\":0,\"tilt\":0,\"pan\":0,\"roll\":0}";
}

- (NSDictionary *)videoPayload:(NSDictionary *)opts {
    NSString *prompt = opts[@"prompt"] ?: @"";
    NSString *negative = opts[@"negative"] ?: @"";
    NSString *imageURL = opts[@"imageURL"] ?: @"";
    BOOL hq = [opts[@"hq"] boolValue];
    NSString *model = opts[@"model"] ?: @"1.6";
    NSInteger duration = [opts[@"duration"] integerValue] ?: 5;

    NSString *type;
    if (imageURL.length == 0) type = hq ? @"m2v_txt2video_hq" : @"m2v_txt2video";
    else type = hq ? @"m2v_img2video_hq" : @"m2v_img2video";

    NSMutableDictionary *payload = [NSMutableDictionary dictionary];
    payload[@"type"] = type;
    payload[@"arguments"] = @[
        @{@"name": @"prompt", @"value": prompt},
        @{@"name": @"negative_prompt", @"value": negative},
        @{@"name": @"cfg", @"value": @"0.5"},
        @{@"name": @"duration", @"value": [NSString stringWithFormat:@"%ld", (long)duration]},
        @{@"name": @"kling_version", @"value": model},
        @{@"name": @"tail_image_enabled", @"value": @"false"},
        @{@"name": @"camera_json", @"value": [self cameraJSON]},
        @{@"name": @"biz", @"value": @"klingai"}
    ];
    if (imageURL.length > 0) {
        payload[@"inputs"] = @[@{@"inputType": @"URL", @"url": imageURL, @"name": @"input"}];
    }
    return payload;
}

- (NSDictionary *)imagePayload:(NSDictionary *)opts {
    return @{
        @"type": @"m2i_text2image",
        @"arguments": @[
            @{@"name": @"prompt", @"value": opts[@"prompt"] ?: @""},
            @{@"name": @"negative_prompt", @"value": opts[@"negative"] ?: @""},
            @{@"name": @"model_name", @"value": @"kling-v2"},
            @{@"name": @"n", @"value": @"1"},
            @{@"name": @"aspect_ratio", @"value": @"9:16"}
        ]
    };
}

@end
