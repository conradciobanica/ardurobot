//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import <UIKit/UIKit.h>

@class PowerSliderView;
@protocol PowerSliderViewDelegate<NSObject>

- (void)powerSliderView:(PowerSliderView *)view didChangeValue:(CGFloat)value;

@end


@interface PowerSliderView : UIView

@property (nonatomic, strong) IBOutlet UISlider *slider;
@property (nonatomic, weak) id<PowerSliderViewDelegate> delegate;

@end
