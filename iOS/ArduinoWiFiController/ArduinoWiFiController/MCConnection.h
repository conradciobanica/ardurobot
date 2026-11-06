//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import <Foundation/Foundation.h>

@class MCConnection;

@protocol MCConnectionDelegate <NSObject>

- (void)mcConnectionDelegateDidConnect:(MCConnection *)sender;
- (void)mcConnection:(MCConnection *)sender didDisconnectWithError:(NSError *)error;

@end


@interface MCConnection : NSObject

@property (nonatomic, weak) id<MCConnectionDelegate> delegate;

- (void)connect;
- (void)disconnect;

- (void)sendCommand:(NSData *)command;

@end
