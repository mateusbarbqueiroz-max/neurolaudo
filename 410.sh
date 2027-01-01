cat > "$RAIZ/mac/teste/tela.m" <<'FIMTELA'
// Telas virtuais para a mesa de leitura: o servidor Mac só tem uma, e muita gente lauda com dois monitores ou mais.
// Uso: tela [retina] [so] [largura altura]…, uma tela por par, cada uma à direita da anterior. Elas existem enquanto o programa roda.
// retina: telas de escala 2, como as dos Macs novos; a largura e a altura são as que o macOS mostra (1512 982), com o dobro de pixels.
// so: a primeira vira a única tela do Mac (a do servidor passa a repeti-la), como em um notebook sem monitor.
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

static CGVirtualDisplay *create(unsigned int width, unsigned int height, unsigned int number, unsigned int scale) {
    CGVirtualDisplayDescriptor *descriptor = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    if (!descriptor) { puts("este macOS não tem telas virtuais"); return nil; }
    descriptor.queue = dispatch_get_main_queue();
    descriptor.name = [NSString stringWithFormat:@"Tela virtual %u", number];
    descriptor.maxPixelsWide = width * scale;
    descriptor.maxPixelsHigh = height * scale;
    descriptor.sizeInMillimeters = CGSizeMake(width * 0.233, height * 0.233);   // 2560 x 1440: um monitor de 27 polegadas
    descriptor.productID = 0x1234;
    descriptor.vendorID = 0x3456;
    descriptor.serialNum = number;
    CGVirtualDisplay *display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:descriptor];
    CGVirtualDisplaySettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
    settings.hiDPI = scale > 1;
    // Na escala 2 o modo é dado em pontos, com metade dos pixels da tela.
    settings.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:width height:height refreshRate:60]];
    if (!display || ![display applySettings:settings] || display.displayID == 0) { puts("a tela virtual não foi criada"); return nil; }
    return display;
}

// O modo de escala 2 existe na lista do macOS, mas não é o que ele escolhe sozinho.
static NSArray *allModes(CGDirectDisplayID display) {
    return CFBridgingRelease(CGDisplayCopyAllDisplayModes(display, (__bridge CFDictionaryRef)
        @{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes: @YES}));
}
static BOOL useRetina(CGDirectDisplayID display, size_t width, size_t height) {
    for (id item in allModes(display)) {
        CGDisplayModeRef mode = (__bridge CGDisplayModeRef)item;
        if (CGDisplayModeGetWidth(mode) == width && CGDisplayModeGetHeight(mode) == height && CGDisplayModeGetPixelWidth(mode) == 2 * width)
            return CGDisplaySetDisplayMode(display, mode, NULL) == kCGErrorSuccess;
    }
    return NO;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        unsigned int scale = 1;
        BOOL only = NO;
        while (argc > 1 && !isdigit(argv[1][0])) {
            if (strcmp(argv[1], "retina") == 0) scale = 2; else if (strcmp(argv[1], "so") == 0) only = YES;
            argv++; argc--;
        }
        CGDirectDisplayID real = CGMainDisplayID();
        NSMutableArray *displays = [NSMutableArray array];
        int32_t edge = (int32_t)CGDisplayBounds(real).size.width;
        for (int i = 1; i == 1 || i < argc; i += 2) {
            unsigned int width = argc > i ? atoi(argv[i]) : 2560, height = argc > i + 1 ? atoi(argv[i + 1]) : 1440;
            CGVirtualDisplay *display = create(width, height, (unsigned int)displays.count + 1, scale);
            if (!display) return 1;
            [displays addObject:display];
            BOOL found = scale == 1;
            for (int attempt = 0; attempt < 24 && !found; attempt++) {
                [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
                found = useRetina(display.displayID, width, height);
            }
            if (!found) {
                puts("a tela não aceitou a escala 2; modos:");
                for (id item in allModes(display.displayID)) {
                    CGDisplayModeRef mode = (__bridge CGDisplayModeRef)item;
                    printf("  %zu x %zu (%zu x %zu pixels)\n", CGDisplayModeGetWidth(mode), CGDisplayModeGetHeight(mode),
                           CGDisplayModeGetPixelWidth(mode), CGDisplayModeGetPixelHeight(mode));
                }
                return 1;
            }
            // Estendida, à direita, e não espelhada; com «so», é a do servidor que repete a virtual.
            BOOL alone = only && displays.count == 1;
            CGDisplayConfigRef change;
            if (CGBeginDisplayConfiguration(&change) == kCGErrorSuccess) {
                CGConfigureDisplayMirrorOfDisplay(change, display.displayID, kCGNullDirectDisplay);
                CGConfigureDisplayOrigin(change, display.displayID, alone ? 0 : edge, 0);
                if (alone) CGConfigureDisplayMirrorOfDisplay(change, real, display.displayID);
                CGCompleteDisplayConfiguration(change, kCGConfigureForSession);
            }
            edge = (alone ? 0 : edge) + width;
            printf("tela virtual %u: %u x %u%s\n", display.displayID, width, height, scale > 1 ? ", escala 2" : "");
        }
        fflush(stdout);
        [[NSRunLoop mainRunLoop] run];
    }
    return 0;
}
FIMTELA
rm -f "$RUNNER_TEMP/tela"; segunda_tela retina so 1512 982; rato telas; frente; sleep 3; foto antes
