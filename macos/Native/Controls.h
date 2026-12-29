#import "Paw.h"

typedef NS_ENUM(NSInteger, PCStyle) {
    PCNavigation, PCGallery, PCAction, PCPrimary, PCQuiet, PCIcon
};

@interface PCChoice : NSButton
@property (nonatomic) PCStyle style;
@property (nonatomic) BOOL picked, styled;
@property (nonatomic) NSImage *art;
@end

@interface PCPage : NSView
@property (nonatomic) BOOL paper;
@end

NSColor *PCOrange(void);
BOOL PCDark(NSView *view);
NSTextField *PCLabel(NSView *parent, NSRect rect, NSString *text, CGFloat size, NSFontWeight weight);
PCChoice *PCButton(NSView *parent, NSRect rect, NSString *text, PCStyle style, id target, SEL sel, NSInteger tag);
void PCLine(NSView *parent, CGFloat x, CGFloat y, CGFloat width);
