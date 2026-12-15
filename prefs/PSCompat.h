/* minimal iOS 6 declarations for the Preferences framework
   the vendored headers target a newer SDK and use generics the 6.1 compiler rejects,
   while the bundle only needs the specifier and list controller ABI */

#ifndef DARKOS6_PSCOMPAT_H
#define DARKOS6_PSCOMPAT_H

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

typedef NS_ENUM(NSInteger, PSCellType) {
    PSGroupCell,
    PSLinkCell,
    PSLinkListCell,
    PSListItemCell,
    PSTitleValueCell,
    PSSliderCell,
    PSSwitchCell,
    PSStaticTextCell,
    PSEditTextCell,
    PSSegmentCell,
    PSGiantIconCell,
    PSGiantCell,
    PSSecureEditTextCell,
    PSButtonCell,
    PSEditTextViewCell,
    PSSpinnerCell
};

@interface PSSpecifier : NSObject {
@public
    SEL action;
}

+ (instancetype)preferenceSpecifierNamed:(NSString *)identifier
                                  target:(id)target
                                     set:(SEL)set
                                     get:(SEL)get
                                  detail:(Class)detail
                                    cell:(PSCellType)cellType
                                    edit:(Class)edit;

- (void)setProperty:(id)value forKey:(NSString *)key;
- (id)propertyForKey:(NSString *)key;
- (void)setName:(NSString *)name;
- (void)setButtonAction:(SEL)action;

@end

// available on the 6.x specifier, checked before use
@interface PSSpecifier (DK6Dynamic)
- (void)setValues:(NSArray *)values titles:(NSArray *)titles;
@end

@interface PSViewController : UIViewController
@end

@interface PSListController : PSViewController {
    NSMutableArray *_specifiers;
}

- (NSArray *)specifiers;
- (void)reloadSpecifiers;

@end

#endif
