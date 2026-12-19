#ifndef ANIM26_OPENING_ANIMATOR_H
#define ANIM26_OPENING_ANIMATOR_H

#import "Anim26Config.h"
#import "Anim26TransitionAnalyzer.h"
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface Anim26OpeningAnimator : NSObject

+ (void)animateOpeningForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config;

@end

NS_ASSUME_NONNULL_END

#endif /* ANIM26_OPENING_ANIMATOR_H */
