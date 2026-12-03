#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^VANTAFFmpegProbeCompletion)(NSArray<NSString *> * _Nullable encoders, NSString * _Nullable error);
typedef void (^VANTAFFmpegStatisticsHandler)(double timeMilliseconds, float framesPerSecond, int64_t encodedBytes);
typedef void (^VANTAFFmpegCompletionHandler)(BOOL success, BOOL cancelled, NSString * _Nullable output, NSString * _Nullable error);

@interface VANTAFFmpegBridge : NSObject

+ (BOOL)isAvailable;

+ (void)probeEncodersWithCompletion:(VANTAFFmpegProbeCompletion)completion;

+ (void)executeArguments:(NSArray<NSString *> *)arguments
          jobIdentifier:(NSString *)jobIdentifier
             statistics:(nullable VANTAFFmpegStatisticsHandler)statistics
             completion:(VANTAFFmpegCompletionHandler)completion;

+ (void)cancelJob:(NSString *)jobIdentifier;

+ (void)finishJob:(NSString *)jobIdentifier;

@end

NS_ASSUME_NONNULL_END
