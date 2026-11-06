//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import "MCConnectionCommands.h"

@implementation MCConnectionCommands

+ (NSData *)forwardCommandWithValue:(unsigned char)value
{
    unsigned char cmd[3] = {1, value, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)backwardCommandWithValue:(unsigned char)value
{
    unsigned char cmd[3] = {2, value, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)leftCommandWithValue:(unsigned char)value
{
    unsigned char cmd[3] = {3, value, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)rightCommandWithValue:(unsigned char)value
{
    unsigned char cmd[3] = {4, value, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)powerCommandWithValue:(unsigned char)value
{
    unsigned char cmd[3] = {5, value, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)steeringCommandWithValue:(unsigned char)value
{
    unsigned char cmd[3] = {6, value, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)soundCommand
{
    unsigned char cmd[3] = {7, 0, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

+ (NSData *)pingCommand
{
    unsigned char cmd[3] = {200, 0, '\n'};
    return [NSData dataWithBytes:cmd length:3];
}

@end
