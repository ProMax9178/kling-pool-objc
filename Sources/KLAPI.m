#import "KLAPI.h"

static NSString *const kUserAgent =
    @"Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
    @"AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1";

static NSString *const kLoginURL =
    @"https://id.klingai.com/pass/ksi18n/web/login/emailPassword";

@interface KLAPI ()
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation KLAPI

+ (instancetype)shared {
    static KLAPI *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [KLAPI new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.HTTPShouldSetCookies = NO;
        cfg.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
        cfg.timeoutIntervalForRequest = 40;
        cfg.timeoutIntervalForResource = 120;
        cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        _session = [NSURLSession sessionWithConfiguration:cfg];
    }
    return self;
}

#pragma mark - 底层

- (NSMutableURLRequest *)requestFor:(NSString *)urlStr
                             method:(NSString *)method
                               form:(NSDictionary<NSString *, NSString *> * _Nullable)form
                               json:(NSDictionary * _Nullable)json
                         cookieHeader:(NSString * _Nullable)cookieHeader {
    NSURL *u = [NSURL URLWithString:urlStr];
    if (!u) return nil;
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:u];
    req.HTTPMethod = method;
    [req setValue:kUserAgent forHTTPHeaderField:@"User-Agent"];
    [req setValue:@"application/json, text/plain, */*" forHTTPHeaderField:@"Accept"];
    [req setValue:@"zh-CN,zh;q=0.9" forHTTPHeaderField:@"Accept-Language"];

    // 绝对不要带 Origin：klingai.com 的网关会校验它，和 host 不一致时
    // 直接返回纯文本 "Invalid CORS request"（403），连 JSON 都没有。
    // Referer 用请求自身的源站即可。
    NSString *host = u.host;
    if (host.length > 0) {
        NSString *scheme = u.scheme.length ? u.scheme : @"https";
        [req setValue:[NSString stringWithFormat:@"%@://%@/", scheme, host]
   forHTTPHeaderField:@"Referer"];
    }

    if (cookieHeader.length > 0) {
        [req setValue:cookieHeader forHTTPHeaderField:@"Cookie"];
    }
    if (form) {
        NSMutableArray *pairs = [NSMutableArray array];
        [form enumerateKeysAndObjectsUsingBlock:^(NSString *k, NSString *v, BOOL *stop) {
            [pairs addObject:[NSString stringWithFormat:@"%@=%@", [self enc:k], [self enc:v]]];
        }];
        NSString *body = [pairs componentsJoinedByString:@"&"];
        req.HTTPBody = [body dataUsingEncoding:NSUTF8StringEncoding];
        [req setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"];
    } else if (json) {
        req.HTTPBody = [NSJSONSerialization dataWithJSONObject:json options:0 error:nil];
        [req setValue:@"application/json;charset=UTF-8" forHTTPHeaderField:@"Content-Type"];
    }
    return req;
}

- (NSString *)enc:(NSString *)s {
    static NSCharacterSet *allowed;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        allowed = [NSCharacterSet characterSetWithCharactersInString:
                   @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"];
    });
    return [s stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: @"";
}

/// 把可能被合并成一行的多个 Set-Cookie 拆开；只在 ", name=" 处切分，
/// 避免把 Expires=Wed, 21 Oct 里的逗号当分隔符
- (void)parseSetCookie:(NSString *)header into:(NSMutableDictionary<NSString *, NSString *> *)dict {
    if (header.length == 0) return;
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@",\\s*(?=[A-Za-z0-9_\\-]+=)"
                                                                       options:0 error:nil];
    if (re) {
        NSUInteger last = 0;
        NSArray<NSTextCheckingResult *> *ms = [re matchesInString:header options:0
                                                            range:NSMakeRange(0, header.length)];
        for (NSTextCheckingResult *m in ms) {
            [parts addObject:[header substringWithRange:NSMakeRange(last, m.range.location - last)]];
            last = m.range.location + m.range.length;
        }
        [parts addObject:[header substringFromIndex:last]];
    } else {
        [parts addObject:header];
    }

    for (NSString *part in parts) {
        NSString *first = [part componentsSeparatedByString:@";"].firstObject ?: part;
        NSRange eq = [first rangeOfString:@"="];
        if (eq.location == NSNotFound) continue;
        NSString *name = [[first substringToIndex:eq.location]
                          stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSString *value = [[first substringFromIndex:eq.location + 1]
                           stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (name.length == 0) continue;
        NSString *lower = name.lowercaseString;
        if ([lower isEqualToString:@"expires"] || [lower isEqualToString:@"path"] ||
            [lower isEqualToString:@"domain"] || [lower isEqualToString:@"max-age"] ||
            [lower isEqualToString:@"samesite"] || [lower isEqualToString:@"secure"]) continue;
        dict[name] = value;
    }
}

- (void)execute:(NSMutableURLRequest *)req
     completion:(void (^)(NSData * _Nullable body,
                          NSDictionary<NSString *, NSString *> * _Nullable cookies,
                          NSString * _Nullable err))done {
    if (!req) { done(nil, nil, @"地址无效"); return; }
    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (error) { done(nil, nil, error.localizedDescription); return; }
                NSMutableDictionary<NSString *, NSString *> *cookies = [NSMutableDictionary dictionary];
                if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
                    NSHTTPURLResponse *http = (NSHTTPURLResponse *)resp;
                    NSDictionary *all = http.allHeaderFields;
                    for (id key in all) {
                        if ([[key description].lowercaseString isEqualToString:@"set-cookie"]) {
                            id v = all[key];
                            if ([v isKindOfClass:[NSArray class]]) {
                                for (id one in (NSArray *)v) {
                                    [self parseSetCookie:[one description] into:cookies];
                                }
                            } else {
                                [self parseSetCookie:[v description] into:cookies];
                            }
                        }
                    }
                }
                done(data ?: [NSData data], cookies, nil);
            });
        }];
    [task resume];
}

- (NSDictionary *)jsonOf:(NSData *)data {
    if (data.length == 0) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [obj isKindOfClass:[NSDictionary class]] ? obj : nil;
}

- (NSString *)readableError:(NSDictionary *)env {
    NSString *type = KLDig(env, @[@"error", @"type"]);
    if ([type isKindOfClass:[NSString class]] && type.length > 0) {
        NSString *detail = KLDig(env, @[@"error", @"detail"]);
        return [NSString stringWithFormat:@"%@ %@", type, detail ?: @""];
    }
    NSString *msg = env[@"message"];
    if ([msg isKindOfClass:[NSString class]] && msg.length > 0) return msg;
    NSString *em = env[@"error_msg"];
    if ([em isKindOfClass:[NSString class]] && em.length > 0) return em;
    return @"未知错误";
}

/// 兜底错误：宁可把服务端原文吐出来，也不要只显示「未知错误」
- (NSString *)errorFromEnv:(NSDictionary *)env body:(NSData *)body {
    if (env) {
        NSString *msg = [self readableError:env];
        if (msg.length > 0 && ![msg isEqualToString:@"未知错误"]) return msg;
        NSString *raw = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
        if (raw.length > 0) return [self clip:raw];
        return msg;
    }
    NSString *txt = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
    txt = [txt stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (txt.length > 0) return [self clip:txt];
    return @"接口无响应";
}

- (NSString *)clip:(NSString *)s {
    s = [s stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    if (s.length > 90) return [[s substringToIndex:90] stringByAppendingString:@"…"];
    return s;
}

- (BOOL)isOK:(NSDictionary *)env {
    id st = env[@"status"];
    return st && [st integerValue] == 200;
}

#pragma mark - 登录

- (void)loginEmail:(NSString *)email password:(NSString *)password completion:(KLLoginBlock)done {
    NSDictionary *form = @{
        @"sid": @"ksi18n.ai.portal",
        @"email": email ?: @"",
        @"password": password ?: @"",
        @"language": @"cn",
        @"isWebSig4": @"false"
    };
    NSMutableURLRequest *req = [self requestFor:kLoginURL method:@"POST" form:form json:nil cookieHeader:nil];
    [self execute:req completion:^(NSData *body, NSDictionary<NSString *, NSString *> *cookies, NSString *err) {
        if (err) { done(@{}, NO, err); return; }
        NSMutableDictionary *ck = [NSMutableDictionary dictionaryWithDictionary:cookies ?: @{}];
        NSDictionary *raw = [self jsonOf:body];
        if (raw) {
            for (NSString *key in @[@"ksi18n.ai.portal_st", @"st", @"token"]) {
                id v = raw[key];
                if ([v isKindOfClass:[NSString class]] && [v length] > 0) {
                    ck[@"ksi18n.ai.portal_st"] = v;
                }
            }
            id em = raw[@"error_msg"];
            if ([em isKindOfClass:[NSString class]] && [em length] > 0) {
                done(@{}, NO, em);
                return;
            }
            id res = raw[@"result"];
            if (res && [res integerValue] != 0 && [res integerValue] != 1) {
                done(@{}, NO, [NSString stringWithFormat:@"登录失败 code %ld", (long)[res integerValue]]);
                return;
            }
        }
        BOOL hasToken = NO;
        for (NSString *k in ck) {
            if ([k containsString:@"portal_st"] || [k containsString:@"kuaishou"]) { hasToken = YES; break; }
        }
        if (!hasToken && raw[@"error_msg"] == nil) {
            done(ck, NO, @"未拿到登录令牌");
            return;
        }
        done(ck, YES, @"ok");
    }];
}

#pragma mark - 用户资料

- (void)fetchProfile:(KLAccount *)a completion:(void (^)(NSDictionary * _Nullable, NSString * _Nullable))done {
    NSString *url = [a.baseURL stringByAppendingString:@"api/user/profile_and_features"];
    NSMutableURLRequest *req = [self requestFor:url method:@"GET" form:nil json:nil cookieHeader:a.cookieHeader];
    [self execute:req completion:^(NSData *body, NSDictionary *cookies, NSString *err) {
        if (err) { done(nil, err); return; }
        NSDictionary *env = [self jsonOf:body];
        id pr = KLDig(env, @[@"data", @"userProfile"]);
        if ([pr isKindOfClass:[NSDictionary class]]) { done(pr, nil); return; }
        done(nil, [self errorFromEnv:env body:body]);
    }];
}

#pragma mark - 额度

/// 新站额度字段不固定，按常见路径依次找
- (BOOL)pointsFromEnv:(NSDictionary *)env into:(double *)out {
    NSArray<NSArray *> *paths = @[
        @[@"data", @"total"],
        @[@"data", @"point"],
        @[@"data", @"points"],
        @[@"data", @"remainPoint"],
        @[@"data", @"pointInfo", @"total"],
        @[@"data", @"pointInfo", @"point"],
        @[@"data", @"pointAccount", @"total"],
        @[@"data", @"pointAccount", @"point"]
    ];
    for (NSArray *p in paths) {
        id v = KLDig(env, p);
        if ([v isKindOfClass:[NSNumber class]]) { *out = [(NSNumber *)v doubleValue]; return YES; }
        if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] > 0) {
            *out = [(NSString *)v doubleValue];
            return YES;
        }
    }
    return NO;
}

- (void)fetchPoints:(KLAccount *)a completion:(void (^)(double, NSString * _Nullable))done {
    BOOL isWebSession = a.cookies[@"klingcn.web.api_st"] != nil;
    NSArray<NSString *> *cands = isWebSession
        ? @[@"api/account/pointAndTicket", @"api/account/point"]
        : @[@"api/account/point", @"api/account/pointAndTicket"];
    [self fetchPointsAt:cands index:0 account:a last:nil completion:done];
}

- (void)fetchPointsAt:(NSArray<NSString *> *)cands
                index:(NSUInteger)i
              account:(KLAccount *)a
                 last:(NSString *)lastErr
           completion:(void (^)(double, NSString * _Nullable))done {
    if (i >= cands.count) { done(-1, lastErr ?: @"额度接口不可用"); return; }
    NSString *url = [a.baseURL stringByAppendingString:cands[i]];
    NSMutableURLRequest *req = [self requestFor:url method:@"GET" form:nil json:nil cookieHeader:a.cookieHeader];
    __weak typeof(self) weakSelf = self;
    [self execute:req completion:^(NSData *body, NSDictionary *cookies, NSString *err) {
        if (err) { done(-1, err); return; }
        NSDictionary *env = [weakSelf jsonOf:body];
        double v = 0;
        if (env && [weakSelf pointsFromEnv:env into:&v]) {
            done(v > 100000 ? v / 100.0 : v, nil);
            return;
        }
        NSString *msg = [weakSelf errorFromEnv:env body:body];
        [weakSelf fetchPointsAt:cands index:i + 1 account:a last:msg completion:done];
    }];
}

#pragma mark - 每日点数

- (void)claimDaily:(KLAccount *)a completion:(void (^)(BOOL))done {
    NSString *url = [a.baseURL stringByAppendingString:@"api/pay/reward?activity=login_bonus_daily"];
    NSMutableURLRequest *req = [self requestFor:url method:@"GET" form:nil json:nil cookieHeader:a.cookieHeader];
    [self execute:req completion:^(NSData *body, NSDictionary *cookies, NSString *err) {
        if (err) { done(NO); return; }
        NSDictionary *env = [self jsonOf:body];
        done(env ? [self isOK:env] : NO);
    }];
}

#pragma mark - 提交

- (void)submit:(KLAccount *)a payload:(NSDictionary *)payload
    completion:(void (^)(NSString * _Nullable, NSString * _Nullable))done {
    NSString *url = [a.baseURL stringByAppendingString:@"api/task/submit"];
    NSMutableURLRequest *req = [self requestFor:url method:@"POST" form:nil json:payload cookieHeader:a.cookieHeader];
    [self execute:req completion:^(NSData *body, NSDictionary *cookies, NSString *err) {
        if (err) { done(nil, err); return; }
        NSDictionary *env = [self jsonOf:body];
        if (!env) { done(nil, [self errorFromEnv:nil body:body]); return; }
        id tid = KLDig(env, @[@"data", @"task", @"id"]);
        if ([tid isKindOfClass:[NSString class]] && [(NSString *)tid length] > 0) { done(tid, nil); return; }
        if ([tid isKindOfClass:[NSNumber class]]) { done([(NSNumber *)tid stringValue], nil); return; }
        done(nil, [self errorFromEnv:env body:body]);
    }];
}

#pragma mark - 轮询

- (void)poll:(KLAccount *)a taskId:(NSString *)taskId
      onTick:(void (^)(NSInteger))tick
  completion:(void (^)(NSDictionary * _Nullable, NSString * _Nullable))done {
    [self pollRec:a taskId:taskId start:[NSDate date] lastStatus:-1 onTick:tick completion:done];
}

- (void)pollRec:(KLAccount *)a taskId:(NSString *)tid start:(NSDate *)start lastStatus:(NSInteger)lastInitial
         onTick:(void (^)(NSInteger))tick
     completion:(void (^)(NSDictionary * _Nullable, NSString * _Nullable))done {
    __block NSInteger last = lastInitial;
    if ([[NSDate date] timeIntervalSinceDate:start] > 900) { done(nil, @"超时未完成"); return; }

    NSString *url = [a.baseURL stringByAppendingFormat:@"api/task/status?taskId=%@", tid];
    NSMutableURLRequest *req = [self requestFor:url method:@"GET" form:nil json:nil cookieHeader:a.cookieHeader];
    [self execute:req completion:^(NSData *body, NSDictionary *cookies, NSString *err) {
        if (err) { done(nil, err); return; }
        NSDictionary *env = [self jsonOf:body];
        NSDictionary *data = KLDig(env, @[@"data"]);
        if ([data isKindOfClass:[NSDictionary class]]) {
            NSInteger st = [data[@"status"] integerValue];
            if (st != last && tick) tick(st);
            if (st >= 90) { done(data, nil); return; }
            if (st == 9 || st == 50) {
                done(nil, [NSString stringWithFormat:@"生成失败（状态 %ld）", (long)st]);
                return;
            }
            last = st;
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self pollRec:a taskId:tid start:start lastStatus:last onTick:tick completion:done];
        });
    }];
}

#pragma mark - 取下载地址

- (void)downloadURLFor:(KLAccount *)a workId:(NSString *)workId completion:(void (^)(NSString * _Nullable))done {
    NSString *url = [a.baseURL stringByAppendingFormat:@"api/works/batch_download_v2?workIds=%@", workId];
    NSMutableURLRequest *req = [self requestFor:url method:@"GET" form:nil json:nil cookieHeader:a.cookieHeader];
    [self execute:req completion:^(NSData *body, NSDictionary *cookies, NSString *err) {
        if (err) { done(nil); return; }
        NSDictionary *env = [self jsonOf:body];
        id data = KLDig(env, @[@"data"]);
        if (![data isKindOfClass:[NSDictionary class]]) { done(nil); return; }
        NSString *st = ((NSDictionary *)data)[@"status"];
        NSString *cdn = ((NSDictionary *)data)[@"cdnUrl"];
        if ([st isEqualToString:@"success"] && [cdn isKindOfClass:[NSString class]]) { done(cdn); return; }
        done(nil);
    }];
}

#pragma mark - 下载文件

- (void)fetchData:(NSString *)urlStr completion:(void (^)(NSData * _Nullable, NSString * _Nullable))done {
    NSURL *u = [NSURL URLWithString:urlStr];
    if (!u) { done(nil, @"链接无效"); return; }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:u];
    req.timeoutInterval = 180;
    [req setValue:kUserAgent forHTTPHeaderField:@"User-Agent"];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) { done(nil, error.localizedDescription); return; }
            done(data ?: [NSData data], nil);
        });
    }] resume];
}

@end
