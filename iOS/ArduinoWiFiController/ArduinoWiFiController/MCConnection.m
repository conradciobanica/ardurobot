//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#include <netdb.h>
#import <netinet/in.h>
#import <arpa/inet.h>

#import "GCDAsyncSocket.h"
#import "MCConnection.h"
#import "MCConnectionCommands.h"


static NSString*    const MCConnectionMCMDNS = @"arduino_robot.local";
static NSUInteger   const MCConnectionPort   = 23;

static NSUInteger   const MCConnectionReconnectTimeInterval = 5;  // 5 Seconds
static NSUInteger   const MCConnectionTimeoutInterval       = 10; // 10 Seconds


@interface MCConnection()<GCDAsyncSocketDelegate>

@property (nonatomic, strong) GCDAsyncSocket *socket;
@property (nonatomic, strong) NSTimer *pingTimer;

@property (nonatomic, strong) NSString *lastConnectedAddress;

@end



@implementation MCConnection

- (instancetype)init
{
    self = [super init];
    if (self) {
        self.socket = [[GCDAsyncSocket alloc] initWithDelegate:self delegateQueue:dispatch_get_main_queue()];
    }
    return self;
}

- (void)dealloc
{
    [self.pingTimer invalidate];
}

- (void)connect
{
    if (self.socket.isConnected) return;
    
    if (self.lastConnectedAddress) {
        [self initializeConnectionToHost:self.lastConnectedAddress port:MCConnectionPort];
    }
    
    [self initializeConnectionToHost:MCConnectionMCMDNS port:MCConnectionPort];
}

- (void)disconnect
{
    if (self.socket.isDisconnected) return;
    [self.socket disconnect];
}

- (void)sendCommand:(NSData *)command
{
    [self.socket writeData:command withTimeout:MCConnectionTimeoutInterval tag:0];
}


#pragma mark - Private

- (void)configureSocket
{
    self.socket = [[GCDAsyncSocket alloc] initWithDelegate:self delegateQueue:dispatch_get_main_queue()];
}

- (void)initializeConnectionToHost:(NSString *)host port:(NSUInteger)port
{
    NSError *err = nil;
    
    if (![self.socket connectToHost:host onPort:port withTimeout:MCConnectionTimeoutInterval error:&err]) {
        [self.delegate mcConnection:self didDisconnectWithError:err];
    }
}

- (void)initializeConnectionToAddress:(NSData*)address
{
    NSError *err = nil;
    
    if (![self.socket connectToAddress:address error:&err]) {
        [self.delegate mcConnection:self didDisconnectWithError:err];
    }
}


#pragma mark - Ping timer

- (void)startPingTimer
{
    if (self.pingTimer) return;
    
    self.pingTimer = [NSTimer timerWithTimeInterval:5 target:self selector:@selector(ping:) userInfo:nil repeats:YES];
    
    NSRunLoop *runLoop = [NSRunLoop currentRunLoop];
    [runLoop addTimer:self.pingTimer forMode:NSDefaultRunLoopMode];
}

- (void)stopPingTimer
{
    if (!self.pingTimer) return;
    
    [self.pingTimer invalidate];
    self.pingTimer = nil;
}

- (void)ping:(NSTimer *)timer
{
    [self sendCommand:[MCConnectionCommands pingCommand]];
}


#pragma mark - GCDAsyncSocketDelegate

- (void)socket:(GCDAsyncSocket *)sender didConnectToHost:(NSString *)host port:(UInt16)port
{
    __weak MCConnection *weakSelf = self;
    
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong MCConnection *strongSelf = weakSelf;
        [strongSelf.delegate mcConnectionDelegateDidConnect:strongSelf];
    });
    
    struct hostent *hostentry;
    
    hostentry = gethostbyname(host.UTF8String);
    char *ipbuf = inet_ntoa(*((struct in_addr *)hostentry->h_addr_list[0]));
    self.lastConnectedAddress = [NSString stringWithFormat:@"%s", ipbuf];
    
    [self startPingTimer];
}

- (void)socketDidDisconnect:(GCDAsyncSocket *)sock withError:(NSError *)err
{
    __weak MCConnection *weakSelf = self;
    
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong MCConnection *strongSelf = weakSelf;
        [strongSelf.delegate mcConnection:strongSelf didDisconnectWithError:err];
    });
    
    [self stopPingTimer];
    
    /*
     * Try later to reconnect.
     */
    [self performSelector:@selector(connect) withObject:nil afterDelay:MCConnectionReconnectTimeInterval];
}

@end
