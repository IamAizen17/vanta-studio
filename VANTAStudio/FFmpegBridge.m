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

static NSMutableSet<NSString *> *VANTAFFmpegStartingJobs(void) {
    static NSMutableSet<NSString *> *jobs;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        jobs = [NSMutableSet set];
    });
    return jobs;
}

static NSMutableSet<NSString *> *VANTAFFmpegCompletedJobs(void) {
    static NSMutableSet<NSString *> *jobs;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        jobs = [NSMutableSet set];
    });
    return jobs;
}

static NSMutableSet<NSString *> *VANTAFFmpegCancelledJobs(void) {
    static NSMutableSet<NSString *> *jobs;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        jobs = [NSMutableSet set];
    });
    return jobs;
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
        NSCharacterSet *whitespace = [NSCharacterSet whitespaceCharacterSet];
        NSCharacterSet *newlines = [NSCharacterSet newlineCharacterSet];
        for (NSString *line in [output componentsSeparatedByCharactersInSet:newlines]) {
            NSArray<NSString *> *rawTokens = [line componentsSeparatedByCharactersInSet:whitespace];
            NSMutableArray<NSString *> *tokens = [NSMutableArray array];
            for (NSString *token in rawTokens) {
                if (token.length > 0) {
                    [tokens addObject:token];
                }
            }
            if (tokens.count >= 2 && [knownEncoders containsObject:tokens[1]] &&
                ![available containsObject:tokens[1]]) {
                [available addObject:tokens[1]];
            }
        }
        completion(available, nil);
    });
}

+ (void)executeArguments:(NSArray<NSString *> *)arguments
          jobIdentifier:(NSString *)jobIdentifier
             statistics:(VANTAFFmpegStatisticsHandler)statistics
             completion:(VANTAFFmpegCompletionHandler)completion {
    @synchronized (VANTAFFmpegBridge.class) {
        [VANTAFFmpegStartingJobs() addObject:jobIdentifier];
        [VANTAFFmpegCompletedJobs() removeObject:jobIdentifier];
    }

    FFmpegSession *session = [FFmpegKit executeWithArgumentsAsync:arguments
        withCompleteCallback:^(FFmpegSession *finishedSession) {
            ReturnCode *returnCode = [finishedSession getReturnCode];
            BOOL cancelled = [ReturnCode isCancel:returnCode];
            BOOL success = [ReturnCode isSuccess:returnCode];
            NSString *output = [finishedSession getAllLogsAsString] ?: @"";
            NSString *error = [finishedSession getFailStackTrace];
            @synchronized (VANTAFFmpegBridge.class) {
                [VANTAFFmpegSessions() removeObjectForKey:jobIdentifier];
                [VANTAFFmpegCancelledJobs() removeObject:jobIdentifier];
                if ([VANTAFFmpegStartingJobs() containsObject:jobIdentifier]) {
                    [VANTAFFmpegCompletedJobs() addObject:jobIdentifier];
                }
            }
            completion(success, cancelled, output, error);
        }
        withLogCallback:nil
        withStatisticsCallback:^(Statistics *entry) {
            if (statistics != nil) {
                statistics([entry getTime], [entry getVideoFps], [entry getSize]);
            }
        }];

    if (session == nil) {
        @synchronized (VANTAFFmpegBridge.class) {
            [VANTAFFmpegStartingJobs() removeObject:jobIdentifier];
            [VANTAFFmpegCompletedJobs() removeObject:jobIdentifier];
            [VANTAFFmpegCancelledJobs() removeObject:jobIdentifier];
            [VANTAFFmpegSessions() removeObjectForKey:jobIdentifier];
        }
        completion(NO, NO, nil, @"FFmpeg could not create an encoding session.");
        return;
    }

    BOOL shouldCancel = NO;
    @synchronized (VANTAFFmpegBridge.class) {
        [VANTAFFmpegStartingJobs() removeObject:jobIdentifier];
        if ([VANTAFFmpegCompletedJobs() containsObject:jobIdentifier]) {
            [VANTAFFmpegCompletedJobs() removeObject:jobIdentifier];
        } else {
            VANTAFFmpegSessions()[jobIdentifier] = @([session getSessionId]);
            shouldCancel = [VANTAFFmpegCancelledJobs() containsObject:jobIdentifier];
        }
    }
    if (shouldCancel) {
        [FFmpegKit cancel:[session getSessionId]];
    }
}

+ (void)cancelJob:(NSString *)jobIdentifier {
    NSNumber *sessionIdentifier;
    @synchronized (VANTAFFmpegBridge.class) {
        sessionIdentifier = VANTAFFmpegSessions()[jobIdentifier];
        if (sessionIdentifier == nil &&
            ![VANTAFFmpegCompletedJobs() containsObject:jobIdentifier]) {
            [VANTAFFmpegCancelledJobs() addObject:jobIdentifier];
        }
    }
    if (sessionIdentifier != nil) {
        [FFmpegKit cancel:[sessionIdentifier longValue]];
    }
}

+ (void)finishJob:(NSString *)jobIdentifier {
    @synchronized (VANTAFFmpegBridge.class) {
        [VANTAFFmpegSessions() removeObjectForKey:jobIdentifier];
        [VANTAFFmpegStartingJobs() removeObject:jobIdentifier];
        [VANTAFFmpegCompletedJobs() removeObject:jobIdentifier];
        [VANTAFFmpegCancelledJobs() removeObject:jobIdentifier];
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

+ (void)finishJob:(NSString *)jobIdentifier {
}

@end

#endif
