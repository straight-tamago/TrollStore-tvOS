#import <Foundation/Foundation.h>

@interface TSCloudAccount : NSObject

@property (nonatomic, readonly, copy) NSString *baseURLString;
@property (nonatomic, readonly) NSURL *baseURL;
@property (nonatomic, readonly, copy) NSString *username;
@property (nonatomic, readonly, getter=isConnected) BOOL connected;

+ (instancetype)savedAccount;
+ (BOOL)logoutWithError:(NSError **)error;

- (NSString *)savedPassword;
- (BOOL)saveWithURLString:(NSString *)urlString username:(NSString *)username password:(NSString *)password error:(NSError **)error;

@end
