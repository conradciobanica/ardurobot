//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import <Foundation/Foundation.h>

@interface MCConnectionCommands : NSObject

+ (NSData *)forwardCommandWithValue:(unsigned char)value;
+ (NSData *)backwardCommandWithValue:(unsigned char)value;

+ (NSData *)leftCommandWithValue:(unsigned char)value;
+ (NSData *)rightCommandWithValue:(unsigned char)value;

+ (NSData *)powerCommandWithValue:(unsigned char)value;
+ (NSData *)steeringCommandWithValue:(unsigned char)value;

+ (NSData *)soundCommand;

+ (NSData *)pingCommand;

@end
