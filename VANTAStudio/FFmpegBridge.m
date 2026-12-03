#import "FFmpegBridge.h"

#if __has_include(<ffmpegkit/FFmpegKit.h>)
#import <ffmpegkit/FFmpegKit.h>
#import <ffmpegkit/Statistics.h>

static NSMutableDictionary<NSString *, NSNumber *> *VANTAFFmpegSessions(void) {
    static NSMutableDictionary<NSString *, NSNumber *> *sessions;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sessions = [NSMutableDictionary dictionary];
    });
    return sessions;
}

@implementation VANTAFFmpegBridge

+ (BOOL)isAvailable {
    return YES;
}

+ (void)probeEncodersWithCompletion:(VANTAFFmpegProbeCompletion)completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        FFmpegSession *session = [FFmpegKit executeWithArguments:@[@"-hide_banner", @"-encoders"]];
        ReturnCode *returnCode = [session getReturnCode];
        if (![ReturnCode isSuccess:returnCode]) {
            NSString *error = [session getFailStackTrace] ?: [session getAllLogsAsString];
            completion(nil, error.length > 0 ? error : @"FFmpeg could not inspect its encoder inventory.");
            return;
        }

        NSString *output = [session getAllLogsAsString] ?: @"";
        NSArray<NSString *> *knownEncoders = @[
            @"h264_videotoolbox", @"hevc_videotoolbox",
            @"libx264", @"libx265", @"aac"
        ];
        NSMutableArray<NSString *> *available = [NSMutableArray array];
        for (NSString *encoder in knownEncoders) {
            if ([output containsString:encoder]) {
                [available addObject:encoder];
            }
        }
        completion(available, nil);
    });
}

+ (void)executeArguments:(NSArray<NSString *> *)arguments
          jobIdentifier:(NSString *)jobIdentifier
             statistics:(VANTAFFmpegStatisticsHandler)statistics
             completion:(VANTAFFmpegCompletionHandler)completion {
    FFmpegSession *session = [FFmpegKit executeWithArgumentsAsync:arguments
        withCompleteCallback:^(FFmpegSession *finishedSession) {
            ReturnCode *returnCode = [finishedSession getReturnCode];
            BOOL cancelled = [ReturnCode isCancel:returnCode];
            BOOL success = [ReturnCode isSuccess:returnCode];
            NSString *output = [finishedSession getAllLogsAsString] ?: @"";
            NSString *error = [finishedSession getFailStackTrace];
            @synchronized (VANTAFFmpegBridge.class) {
                [VANTAFFmpegSessions() removeObjectForKey:jobIdentifier];
            }
            completion(success, cancelled, output, error);
        }
        withLogCallback:nil
        withStatisticsCallback:^(Statistics *entry) {
            if (statistics != nil) {
                statistics([entry getTime], [entry getVideoFps], [entry getSize]);
            }
        }];

    @synchronized (VANTAFFmpegBridge.class) {
        VANTAFFmpegSessions()[jobIdentifier] = @([session getSessionId]);
    }
}

+ (void)cancelJob:(NSString *)jobIdentifier {
    NSNumber *sessionIdentifier;
    @synchronized (VANTAFFmpegBridge.class) {
        sessionIdentifier = VANTAFFmpegSessions()[jobIdentifier];
    }
    if (sessionIdentifier != nil) {
        [FFmpegKit cancel:[sessionIdentifier longValue]];
    }
}

@end

#else

@implementation VANTAFFmpegBridge

+ (BOOL)isAvailable {
    return NO;
}

+ (void)probeEncodersWithCompletion:(VANTAFFmpegProbeCompletion)completion {
    completion(nil, @"FFmpegKitNext native frameworks are not linked into this build.");
}

+ (void)executeArguments:(NSArray<NSString *> *)arguments
          jobIdentifier:(NSString *)jobIdentifier
             statistics:(VANTAFFmpegStatisticsHandler)statistics
             completion:(VANTAFFmpegCompletionHandler)completion {
    completion(NO, NO, nil, @"FFmpegKitNext native frameworks are not linked into this build.");
}

+ (void)cancelJob:(NSString *)jobIdentifier {
}

@end

#endif
