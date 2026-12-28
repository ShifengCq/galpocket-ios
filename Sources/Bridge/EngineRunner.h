#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface EngineRunner : NSObject

+ (void)launchONSAtRoot:(NSString *)rootPath
                saveDir:(NSString *)savePath
               fontPath:(nullable NSString *)fontPath
             completion:(void (^)(int exitCode))completion;

+ (void)launchKRKRAtRoot:(NSString *)rootPath
              completion:(void (^)(int exitCode))completion;

@end

NS_ASSUME_NONNULL_END
