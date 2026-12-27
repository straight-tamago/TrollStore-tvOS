//
//  TSSegmentedDownloader.h
//
//  Adapted from SegmentedDownloader.swift in mc-download-manager
//  (https://github.com/mstcvk/mc-download-manager)
//
//  MIT License
//  Copyright (c) 2026 Mesut Çevik
//  Copyright (c) 2026 TrollStore-tvOS Contributors
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TSSegmentedDownloadState) {
	TSSegmentedDownloadStateIdle = 0,
	TSSegmentedDownloadStateProbing,
	TSSegmentedDownloadStateDownloading,
	TSSegmentedDownloadStateRetrying,
	TSSegmentedDownloadStateVerifying,
	TSSegmentedDownloadStateCompleted,
	TSSegmentedDownloadStateFailed,
	TSSegmentedDownloadStateCancelled
};

@interface TSSegmentInfo : NSObject
@property (nonatomic, assign) int64_t start;
@property (nonatomic, assign) int64_t end;
@property (nonatomic, assign) int64_t received;
@property (nonatomic, readonly) int64_t length;
@property (nonatomic, readonly) BOOL isDone;
- (instancetype)initWithStart:(int64_t)start end:(int64_t)end received:(int64_t)received;
@end

@interface TSSegmentedProbeResult : NSObject
@property (nonatomic, assign) int64_t totalBytes;
@property (nonatomic, assign) BOOL supportsRanges;
@property (nonatomic, copy, nullable) NSString *etag;
@property (nonatomic, copy, nullable) NSString *suggestedFileName;
@property (nonatomic, copy, nullable) NSString *contentType;
@property (nonatomic, strong, nullable) NSURL *finalURL;
@end

@interface TSSegmentedDownloadProgress : NSObject
@property (nonatomic, assign) TSSegmentedDownloadState state;
@property (nonatomic, assign) int64_t bytesReceived;
@property (nonatomic, assign) int64_t totalBytes;
@property (nonatomic, assign) double bytesPerSecond;
@property (nonatomic, assign) NSInteger activeStreams;
@property (nonatomic, assign) BOOL segmented;
@property (nonatomic, copy, nullable) NSString *statusDetail;
@end

@interface TSSegmentedDownloaderConfiguration : NSObject
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, strong) NSURL *destinationURL;
@property (nonatomic, copy, nullable) NSDictionary<NSString *, NSString *> *headers;
@property (nonatomic, copy, nullable) NSString *username;
@property (nonatomic, copy, nullable) NSString * _Nullable (^passwordProvider)(void);
@property (nonatomic, assign) NSInteger initialStreams;     // Default 4
@property (nonatomic, assign) NSInteger maxStreams;         // Default 16
@property (nonatomic, assign) int64_t minSegmentSize;       // Default 512 KiB
@property (nonatomic, assign) BOOL disableSegmented;        // Force single-stream when YES (useful for tests)
@end

@interface TSSegmentedDownloader : NSObject

@property (nonatomic, copy, nullable) void (^onProbe)(TSSegmentedProbeResult *result);
@property (nonatomic, copy, nullable) void (^onProgress)(TSSegmentedDownloadProgress *progress);
@property (nonatomic, copy, nullable) void (^onFinish)(NSError * _Nullable error);
@property (nonatomic, copy, nullable) NSError * _Nullable (^destinationValidator)(NSURL *destinationURL);

+ (BOOL)parseContentRange:(nullable NSString *)header
                rangeStart:(int64_t * _Nullable)outStart
                  rangeEnd:(int64_t * _Nullable)outEnd
                totalBytes:(int64_t * _Nullable)outTotal;

+ (NSArray<TSSegmentInfo *> *)makeSegmentsForTotal:(int64_t)total
                                     minSegmentSize:(int64_t)minSegmentSize;

+ (nullable NSString *)fileNameFromContentDisposition:(nullable NSString *)header;
+ (BOOL)isSameOriginURL:(nullable NSURL *)a asURL:(nullable NSURL *)b;

- (instancetype)initWithConfiguration:(TSSegmentedDownloaderConfiguration *)configuration;
- (void)start;
- (void)cancel;

@end

NS_ASSUME_NONNULL_END
