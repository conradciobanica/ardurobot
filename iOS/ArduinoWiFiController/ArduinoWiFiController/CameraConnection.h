//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>


@class CameraConnection;

@protocol CameraConnectionDelegate <NSObject>

- (void)cameraConnectionDidFindCamera:(CameraConnection *)cameraConnection;

- (void)cameraConnection:(CameraConnection *)cameraConnection didReceiveFrame:(UIImage *)frame;
- (void)cameraConnection:(CameraConnection *)cameraConnection didFailToConnectWithError:(NSError *)error;

@end


@interface CameraConnection : NSObject

@property (nonatomic, weak) id<CameraConnectionDelegate> delegate;

- (void)startScanningForCamera;

@end
