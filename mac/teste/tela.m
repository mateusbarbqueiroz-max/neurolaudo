// Telas virtuais para a mesa de leitura: o servidor Mac só tem uma, e muita gente lauda com dois monitores ou mais.
// Uso: tela [largura altura]…, uma tela por par, cada uma à direita da anterior. Elas existem enquanto o programa roda.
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

static CGVirtualDisplay *create(unsigned int width, unsigned int height, unsigned int number) {
    CGVirtualDisplayDescriptor *descriptor = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    if (!descriptor) { puts("este macOS não tem telas virtuais"); return nil; }
    descriptor.queue = dispatch_get_main_queue();
    descriptor.name = [NSString stringWithFormat:@"Tela virtual %u", number];
    descriptor.maxPixelsWide = width;
    descriptor.maxPixelsHigh = height;
    descriptor.sizeInMillimeters = CGSizeMake(width * 0.233, height * 0.233);   // 2560 x 1440: um monitor de 27 polegadas
    descriptor.productID = 0x1234;
    descriptor.vendorID = 0x3456;
    descriptor.serialNum = number;
    CGVirtualDisplay *display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:descriptor];
    CGVirtualDisplaySettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
    settings.hiDPI = 0;
    settings.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:width height:height refreshRate:60]];
    if (!display || ![display applySettings:settings] || display.displayID == 0) { puts("a tela virtual não foi criada"); return nil; }
    return display;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        NSMutableArray *displays = [NSMutableArray array];
        int32_t edge = (int32_t)CGDisplayBounds(CGMainDisplayID()).size.width;
        for (int i = 1; i == 1 || i < argc; i += 2) {
            unsigned int width = argc > i ? atoi(argv[i]) : 2560, height = argc > i + 1 ? atoi(argv[i + 1]) : 1440;
            CGVirtualDisplay *display = create(width, height, (unsigned int)displays.count + 1);
            if (!display) return 1;
            [displays addObject:display];
            // Estendida, à direita, e não espelhada.
            CGDisplayConfigRef change;
            if (CGBeginDisplayConfiguration(&change) == kCGErrorSuccess) {
                CGConfigureDisplayMirrorOfDisplay(change, display.displayID, kCGNullDirectDisplay);
                CGConfigureDisplayOrigin(change, display.displayID, edge, 0);
                CGCompleteDisplayConfiguration(change, kCGConfigureForSession);
            }
            edge += width;
            printf("tela virtual %u: %u x %u\n", display.displayID, width, height);
        }
        fflush(stdout);
        [[NSRunLoop mainRunLoop] run];
    }
    return 0;
}
