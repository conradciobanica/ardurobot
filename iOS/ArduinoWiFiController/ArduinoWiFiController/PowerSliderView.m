//
//  ArduinoWiFiController
//  Copyright (c) 2015 Conrad Ciobanica. All rights reserved.
//

#import "PowerSliderView.h"


@interface PowerSliderView()
@end


@implementation PowerSliderView

- (IBAction)sliderValueChanged:(id)sender
{
    [self.delegate powerSliderView:self didChangeValue:self.slider.value];
}

@end
