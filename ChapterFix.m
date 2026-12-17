#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static NSString *OldPattern(void) {
    return @"第[0-9一二两三四五六七八九十零百千]*[章回节].*";
}

static NSString *NewPattern(void) {
    return @"(?m)^[ \\t\\u3000]*第[0-9一二两三四五六七八九十零百千]+[章回节][^\\n\\r。！？]{0,30}(?=[\\r\\n]|\\z)";
}

typedef NSRegularExpression *(*RegexFn)(id, SEL, NSString *, NSRegularExpressionOptions, NSError **);
static RegexFn origClassFn = NULL;
static RegexFn origInitFn = NULL;

static NSRegularExpression *hookedClass(id self, SEL _cmd, NSString *pattern,
                                        NSRegularExpressionOptions opts, NSError **err) {
    if ([pattern isEqualToString:OldPattern()]) pattern = NewPattern();
    return origClassFn(self, _cmd, pattern, opts, err);
}

static NSRegularExpression *hookedInit(id self, SEL _cmd, NSString *pattern,
                                       NSRegularExpressionOptions opts, NSError **err) {
    if ([pattern isEqualToString:OldPattern()]) pattern = NewPattern();
    return origInitFn(self, _cmd, pattern, opts, err);
}

__attribute__((constructor))
static void ChapterFixInit(void) {
    @autoreleasepool {
        NSError *e = nil;
        NSRegularExpression *t =
            [NSRegularExpression regularExpressionWithPattern:NewPattern() options:0 error:&e];
        if (!t) { NSLog(@"[ChapterFix] new pattern invalid, skipped: %@", e); return; }

        NSString *sample =
            @"第244章 开始\n"
            @"　　第一章。第二章及其后面的内容，又全是一片模糊……他不知道发生了什么。\n"
            @"第二章的内容无法阅读后，就合上了书籍，自言自语地说了很久很久很久很久很久才睡去。\n"
            @"第1章重生归来\r\n"
            @"第246章";
        NSUInteger n = [t numberOfMatchesInString:sample options:0
                                            range:NSMakeRange(0, sample.length)];
        if (n != 3) { NSLog(@"[ChapterFix] self-test failed (%lu), skipped", (unsigned long)n); return; }

        SEL clsSel = @selector(regularExpressionWithPattern:options:error:);
        SEL initSel = @selector(initWithPattern:options:error:);

        Method mc = class_getClassMethod([NSRegularExpression class], clsSel);
        if (mc) {
            origClassFn = (RegexFn)method_getImplementation(mc);
            method_setImplementation(mc, (IMP)hookedClass);
        }
        Method mi = class_getInstanceMethod([NSRegularExpression class], initSel);
        if (mi) {
            origInitFn = (RegexFn)method_getImplementation(mi);
            method_setImplementation(mi, (IMP)hookedInit);
        }
        NSLog(@"[ChapterFix] active");
    }
}
