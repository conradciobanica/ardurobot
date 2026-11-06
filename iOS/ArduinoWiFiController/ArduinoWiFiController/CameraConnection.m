//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import <netinet/in.h>
#import <arpa/inet.h>
#import "CameraConnection.h"


static NSString *const SearchedCameraDeviceName = @"DCS-930L";
static NSString *const SearchedCameraDeviceServiceType = @"_http._tcp.";
static NSString *const SearchedCameraDeviceDomain = @"local.";

static NSTimeInterval const ResolveCameraServiceTimeout = 20; // 20 seconds

static NSString *const CameraConnectionErrorDomain = @"CameraConnectionErrorDomain";



@interface CameraConnection() <NSNetServiceBrowserDelegate, NSNetServiceDelegate, NSURLSessionDataDelegate>

@property (nonatomic, strong) NSNetServiceBrowser *netServiceBrowser;
@property (nonatomic, strong) NSNetService *cameraNetService;
@property (nonatomic, strong) NSNetService *netService;
@property (nonatomic, strong) NSURLSession *cameraURLSession;

@property (nonatomic, strong) NSMutableData *cameraImageData;
@property (nonatomic, strong) NSData *endFrameMarker;

@end


@implementation CameraConnection

- (void)startScanningForCamera
{
    if (!self.netServiceBrowser) {
        self.netServiceBrowser = [[NSNetServiceBrowser alloc] init];
        [self.netServiceBrowser setDelegate:self];
    }
    
    [self.netServiceBrowser searchForServicesOfType:SearchedCameraDeviceServiceType
                                           inDomain:SearchedCameraDeviceDomain];
}


#pragma mark - Private

- (void)netServiceBrowser:(NSNetServiceBrowser *)sender didNotSearch:(NSDictionary *)errorInfo
{
    __weak CameraConnection *weakSelf = self;
    
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong CameraConnection *strongSelf = weakSelf;
        
        NSError *error = [self connectionErrorWithMessage:@"Search for camera did not happen."];
        [strongSelf.delegate cameraConnection:strongSelf didFailToConnectWithError:error];
    });
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)sender didFindService:(NSNetService *)netService moreComing:(BOOL)moreServicesComing
{
    if ([[netService name] containsString:SearchedCameraDeviceName]) {
        
        __weak CameraConnection *weakSelf = self;
        dispatch_async( dispatch_get_main_queue(), ^(){
            
            __strong CameraConnection *strongSelf = weakSelf;
            [strongSelf.delegate cameraConnectionDidFindCamera:strongSelf];
        });
                
        [self.netServiceBrowser stop];
        
        self.cameraNetService = netService;
        
        [self.cameraNetService setDelegate:self];
        [self.cameraNetService resolveWithTimeout:ResolveCameraServiceTimeout];
    }
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)sender didRemoveService:(NSNetService *)netService moreComing:(BOOL)moreServicesComing
{
    // Nothing to do
}

- (void)netServiceBrowserDidStopSearch:(NSNetServiceBrowser *)sender
{
    // Nothing to do
}

- (void)netService:(NSNetService *)sender didNotResolve:(NSDictionary *)errorDict
{
    __weak CameraConnection *weakSelf = self;
    
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong CameraConnection *strongSelf = weakSelf;
        
        NSError *error = [self connectionErrorWithMessage:@"Unable to resolve service for camera."];
        [strongSelf.delegate cameraConnection:strongSelf didFailToConnectWithError:error];
    });
    
    [self startScanningForCamera];
}

- (void)netServiceDidResolveAddress:(NSNetService *)sender
{
    NSArray *addresses = sender.addresses;
    if (!addresses.count) return;
    
    NSString *ipAddress = [self addressFromData: addresses[0]];
    if (ipAddress) {
        
        NSString *videoStreamAddressAsString = [NSString stringWithFormat:@"http://%@:80/video.cgi", ipAddress];
        NSURL *videoStreamURL = [[NSURL alloc] initWithString:videoStreamAddressAsString];
        
        NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:videoStreamURL];
        NSString *authStr = @"admin:ConradDlink89";
        NSData *authData = [authStr dataUsingEncoding:NSUTF8StringEncoding];
        NSString *authValue = [NSString stringWithFormat: @"Basic %@", [authData base64EncodedStringWithOptions:0]];
        [request setValue:authValue forHTTPHeaderField:@"Authorization"];
        
        unsigned char bytes[2] = {0xFF, 0xD9};
        self.endFrameMarker = [NSData dataWithBytes:bytes length:2];
        
        self.cameraImageData = [[NSMutableData alloc] initWithCapacity:1024];
        
        // URL session configuration
        
        NSURLSessionConfiguration *urlSessionConfirguration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        urlSessionConfirguration.timeoutIntervalForRequest = 20;
        self.cameraURLSession = [NSURLSession sessionWithConfiguration:urlSessionConfirguration delegate:self delegateQueue:[NSOperationQueue mainQueue]];
        
        NSURLSessionDataTask *task = [self.cameraURLSession dataTaskWithRequest:request];
        [task resume];
    }
}


#pragma mark = NSURLConnectionDataDelegate

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data;
{
    [self.cameraImageData appendData:data];
    
    NSRange range = [self.cameraImageData rangeOfData:self.endFrameMarker options:0 range:NSMakeRange(0, self.cameraImageData.length)];
    unsigned long endLocation = range.location + range.length;
    
    if (self.cameraImageData.length >= endLocation) {
        
        NSData *imageData = [self.cameraImageData subdataWithRange:NSMakeRange(0, endLocation)];
        UIImage *frame = [[UIImage alloc] initWithData:imageData];
        
        __weak CameraConnection *weakSelf = self;
        dispatch_async( dispatch_get_main_queue(), ^(){
            
            __strong CameraConnection *strongSelf = weakSelf;
            [strongSelf.delegate cameraConnection:strongSelf didReceiveFrame:frame];
        });
        
        self.cameraImageData = [[self.cameraImageData subdataWithRange:NSMakeRange(endLocation, self.cameraImageData.length - endLocation)] mutableCopy];
    }
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(nullable NSError *)error;
{
    // Success
    
    if (!error) {
        [self startScanningForCamera];
        return;
    }
    
    // Failure
    
    __weak CameraConnection *weakSelf = self;
    dispatch_async( dispatch_get_main_queue(), ^(){
        
        __strong CameraConnection *strongSelf = weakSelf;
        [strongSelf.delegate cameraConnection:strongSelf didFailToConnectWithError:error];
    });
    
    // Try again to connect in case of failure.
    [self startScanningForCamera];
}


#pragma mark - Socket address parsing

- (NSString *)addressFromData:(NSData *)addressData
{
    NSString *adr = nil;
    
    if (addressData != nil) {
        struct sockaddr_in addrIn = *(struct sockaddr_in *)[addressData bytes];
        adr = [NSString stringWithFormat: @"%s", inet_ntoa(addrIn.sin_addr)];
    }
    
    return adr;
}


#pragma mark - Error

- (NSError *)connectionErrorWithMessage:(NSString *)message
{
    NSDictionary *userInfo = @{NSLocalizedDescriptionKey: message};
    return [[NSError alloc] initWithDomain:CameraConnectionErrorDomain code:0 userInfo:userInfo];
}

@end
