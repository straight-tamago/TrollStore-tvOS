#import "TSCloudAccount.h"
#import "TSWebDAVClient.h"
#import <Security/Security.h>

extern NSUserDefaults *trollStoreUserDefaults(void);

static NSString *const TSCloudURLKey = @"cloudWebDAVURL";
static NSString *const TSCloudUserKey = @"cloudWebDAVUser";
static NSString *const TSCloudKeychainService = @"com.opa334.TrollStore.cloud.webdav";
static NSString *const TSCloudKeychainRecord = @"WebDAV account v1";

@implementation TSCloudAccount

+ (NSMutableDictionary *)keychainQuery
{
	return [@{
		(__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
		(__bridge id)kSecAttrService : TSCloudKeychainService,
		(__bridge id)kSecAttrAccount : @"apps-password",
		(__bridge id)kSecAttrSynchronizable : @NO
	} mutableCopy];
}

+ (NSDictionary<NSString *, NSString *> *)keychainAccount
{
	NSMutableDictionary *query = [self keychainQuery];
	query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
	query[(__bridge id)kSecReturnAttributes] = @YES;
	query[(__bridge id)kSecReturnData] = @YES;
	CFTypeRef result = NULL;
	OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
	NSDictionary *item = CFBridgingRelease(result);
	if(status != errSecSuccess || !item) return nil;

	NSData *data = item[(__bridge id)kSecValueData];
	if(data.length == 0) return nil;
	NSData *version = item[(__bridge id)kSecAttrGeneric];
	if(!version)
	{
		// The initial Cloud implementation stored only the password in the Keychain.
		NSUserDefaults *defaults = trollStoreUserDefaults();
		NSString *url = [defaults stringForKey:TSCloudURLKey];
		NSString *user = [defaults stringForKey:TSCloudUserKey];
		NSString *password = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
		if(!url.length || !user.length || !password.length) return nil;
		return @{@"url" : url, @"user" : user, @"password" : password};
	}

	if(![version isEqualToData:[TSCloudKeychainRecord dataUsingEncoding:NSUTF8StringEncoding]]) return nil;
	id record = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
	if(![record isKindOfClass:NSDictionary.class]) return nil;
	for(NSString *key in @[@"url", @"user", @"password"])
	{
		if(![record[key] isKindOfClass:NSString.class] || [record[key] length] == 0) return nil;
	}
	return record;
}

+ (instancetype)savedAccount
{
	TSCloudAccount *account = [TSCloudAccount new];
	NSDictionary *record = [self keychainAccount];
	NSUserDefaults *defaults = trollStoreUserDefaults();
	account->_baseURLString = record[@"url"] ?: [defaults stringForKey:TSCloudURLKey];
	account->_username = record[@"user"] ?: [defaults stringForKey:TSCloudUserKey];
	return account;
}

- (NSString *)savedPassword
{
	NSDictionary *record = [TSCloudAccount keychainAccount];
	if(![_baseURLString isEqualToString:record[@"url"]] || ![_username isEqualToString:record[@"user"]]) return nil;
	return record[@"password"];
}

+ (BOOL)storeURL:(NSString *)url username:(NSString *)username password:(NSString *)password error:(NSError **)error
{
	NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"url" : url, @"user" : username, @"password" : password} options:0 error:error];
	if(!data) return NO;
	NSMutableDictionary *query = [self keychainQuery];
	NSDictionary *update = @{
		(__bridge id)kSecValueData : data,
		(__bridge id)kSecAttrGeneric : [TSCloudKeychainRecord dataUsingEncoding:NSUTF8StringEncoding],
		(__bridge id)kSecAttrAccessible : (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
	};
	OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)update);
	if(status == errSecItemNotFound)
	{
		[query addEntriesFromDictionary:update];
		status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
	}
	if(status != errSecSuccess)
	{
		if(error) *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey : @"Could not save the WebDAV account in the Keychain."}];
		return NO;
	}
	return YES;
}

+ (BOOL)logoutWithError:(NSError **)error
{
	OSStatus status = SecItemDelete((__bridge CFDictionaryRef)[self keychainQuery]);
	if(status == errSecSuccess || status == errSecItemNotFound) return YES;
	if(error) *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey : @"Could not remove the WebDAV account from the Keychain."}];
	return NO;
}

- (NSURL *)baseURL
{
	if(_baseURLString.length == 0) return nil;
	return [TSWebDAVClient HTTPSURLFromUserString:_baseURLString error:nil];
}

- (BOOL)isConnected
{
	return self.baseURL != nil && self.username.length > 0 && self.savedPassword.length > 0;
}

- (BOOL)saveWithURLString:(NSString *)urlString username:(NSString *)username password:(NSString *)password error:(NSError **)error
{
	NSError *urlError = nil;
	NSURL *url = [TSWebDAVClient HTTPSURLFromUserString:urlString error:&urlError];
	if(!url)
	{
		if(error) *error = urlError;
		return NO;
	}

	NSString *user = [username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	NSCharacterSet *controls = NSCharacterSet.controlCharacterSet;
	if(user.length == 0 || password.length == 0 || [user containsString:@":"] ||
	   [user rangeOfCharacterFromSet:controls].location != NSNotFound || [password rangeOfCharacterFromSet:controls].location != NSNotFound)
	{
		if(error) *error = [NSError errorWithDomain:TSCloudErrorDomain code:TSCloudErrorAuthentication userInfo:@{NSLocalizedDescriptionKey : @"Enter a user ID and app password. Remove any control characters and any colons from the user ID."}];
		return NO;
	}
	if(![TSCloudAccount storeURL:url.absoluteString username:user password:password error:error]) return NO;

	NSUserDefaults *defaults = trollStoreUserDefaults();
	[defaults setObject:url.absoluteString forKey:TSCloudURLKey];
	[defaults setObject:user forKey:TSCloudUserKey];
	_baseURLString = url.absoluteString;
	_username = user;
	return YES;
}

@end
