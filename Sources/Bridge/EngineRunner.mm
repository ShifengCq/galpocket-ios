#import "EngineRunner.h"
#include <unistd.h>
#include <vector>
#include <string>

#ifdef ENABLE_ONSYURI_ENGINE
extern "C" int onsyuri_main(int argc, char **argv);
#endif

#ifdef ENABLE_KRKRSDL2_ENGINE
extern "C" int krkrsdl2_main(int argc, char **argv);
#endif

@implementation EngineRunner

+ (void)launchONSAtRoot:(NSString *)rootPath
                saveDir:(NSString *)savePath
               fontPath:(nullable NSString *)fontPath
             completion:(void (^)(int exitCode))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        int rc = -1;
#ifdef ENABLE_ONSYURI_ENGINE
        chdir([rootPath UTF8String]);
        std::vector<std::string> args_str = {
            "onsyuri",
            "--root", [rootPath UTF8String],
            "--save-dir", [savePath UTF8String]
        };
        if (fontPath != nil && fontPath.length > 0) {
            args_str.push_back("--font");
            args_str.push_back([fontPath UTF8String]);
        }
        std::vector<char *> argv;
        for (auto &s : args_str) argv.push_back(const_cast<char *>(s.c_str()));
        argv.push_back(nullptr);
        rc = onsyuri_main((int)args_str.size(), argv.data());
#endif
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(rc);
        });
    });
}

+ (void)launchKRKRAtRoot:(NSString *)rootPath
              completion:(void (^)(int exitCode))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        int rc = -1;
#ifdef ENABLE_KRKRSDL2_ENGINE
        chdir([rootPath UTF8String]);
        std::vector<std::string> args_str = {
            "krkrsdl2",
            [rootPath UTF8String]
        };
        std::vector<char *> argv;
        for (auto &s : args_str) argv.push_back(const_cast<char *>(s.c_str()));
        argv.push_back(nullptr);
        rc = krkrsdl2_main((int)args_str.size(), argv.data());
#endif
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(rc);
        });
    });
}

@end
