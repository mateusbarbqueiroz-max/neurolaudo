// Segunda tela virtual para a mesa de leitura: o servidor Mac só tem uma, e muita gente lauda com dois monitores.
// Uso: tela [largura] [altura]. A tela existe enquanto o programa roda, à direita da principal.
// As classes são do próprio macOS, sem cabeçalho público; servem só ao teste.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(CGFloat)refreshRate;
@end
@interface CGVirtualDisplaySettings : NSObject
@property (nonatomic) unsigned int hiDPI;
@property (nonatomic, retain) NSArray *modes;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property (nonatomic, retain) dispatch_queue_t queue;
@property (nonatomic, retain) NSString *name;
@property (nonatomic) unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property (nonatomic) CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplay : NSObject
@property (readonly, nonatomic) unsigned int displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        unsigned int width = argc > 1 ? atoi(argv[1]) : 2560, height = argc > 2 ? atoi(argv[2]) : 1440;
        CGVirtualDisplayDescriptor *descriptor = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        if (!descriptor) { puts("este macOS não tem telas virtuais"); return 1; }
        descriptor.queue = dispatch_get_main_queue();
        descriptor.name = @"Segunda tela";
        descriptor.maxPixelsWide = width;
        descriptor.maxPixelsHigh = height;
        descriptor.sizeInMillimeters = CGSizeMake(width * 0.233, height * 0.233);   // um monitor de 27 polegadas
        descriptor.productID = 0x1234;
        descriptor.vendorID = 0x3456;
        descriptor.serialNum = 1;
        CGVirtualDisplay *display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:descriptor];
        CGVirtualDisplaySettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        settings.hiDPI = 0;
        settings.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:width height:height refreshRate:60]];
        if (!display || ![display applySettings:settings] || display.displayID == 0) { puts("a tela virtual não foi criada"); return 1; }
        // Estendida, à direita, e não espelhada.
        CGDisplayConfigRef change;
        if (CGBeginDisplayConfiguration(&change) == kCGErrorSuccess) {
            CGConfigureDisplayMirrorOfDisplay(change, display.displayID, kCGNullDirectDisplay);
            CGConfigureDisplayOrigin(change, display.displayID, (int32_t)CGDisplayBounds(CGMainDisplayID()).size.width, 0);
            CGCompleteDisplayConfiguration(change, kCGConfigureForSession);
        }
        printf("segunda tela %u: %u x %u\n", display.displayID, width, height);
        fflush(stdout);
        [[NSRunLoop mainRunLoop] run];
    }
    return 0;
}
