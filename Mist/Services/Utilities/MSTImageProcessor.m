//
//  MSTImageProcessor.m
//  Mist
//
//  Created by Vincent Yang on 12/15/25.
//

#import "MSTImageProcessor.h"
#import "MSTConfigManager.h"
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation MSTImageProcessor

+ (BOOL)isImageFile:(NSString *)filename {
  NSString *ext = [[filename pathExtension] lowercaseString];
  static NSSet *imageExtensions = nil;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    imageExtensions = [NSSet setWithArray:@[
      @"jpg", @"jpeg", @"png", @"gif", @"bmp", @"tiff", @"tif",
      @"heic", @"heif", @"webp", @"ico", @"avif"
    ]];
  });
  return [imageExtensions containsObject:ext];
}

+ (NSData *)processImageDataIfNeeded:(NSData *)data filename:(NSString *)filename {
  if (![self isImageFile:filename]) {
    return data;
  }

  MSTConfigManager *config = [MSTConfigManager sharedManager];
  // compressFactor is normalized by MSTConfigManager (0 or 10-90); guard the
  // valid range here too so a stray value can never trigger a re-encode.
  BOOL shouldCompress = config.compressFactor >= 10 && config.compressFactor <= 90;
  BOOL shouldRemoveEXIF = config.removeEXIF;

  if (!shouldCompress && !shouldRemoveEXIF) {
    return data;
  }

  CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
  if (!source) {
    NSLog(@"[Mist] Failed to read image, uploading it unchanged");
    return data;
  }

  NSString *type = (__bridge NSString *)CGImageSourceGetType(source);
  NSArray *writableTypes = CFBridgingRelease(CGImageDestinationCopyTypeIdentifiers());
  NSData *processed = nil;

  if (!type || ![writableTypes containsObject:type]) {
    // Re-encoding into another format would no longer match the extension.
    NSLog(@"[Mist] Cannot write %@ images, uploading unchanged", type);
  } else if (CGImageSourceGetCount(source) != 1) {
    // Animated GIFs and other multi-image files would lose every frame but one.
    NSLog(@"[Mist] Multi-image file, uploading unchanged");
  } else if (shouldCompress && [self isLossyType:type]) {
    processed = [self encodeImageFromSource:source
                                       type:type
                                    quality:@(config.compressFactor / 100.0)
                             removeMetadata:shouldRemoveEXIF];
    NSLog(@"[Mist] Compressed %@ at quality %ld%%", type, (long)config.compressFactor);
  } else if (shouldRemoveEXIF) {
    // Lossless formats have nothing to compress; only strip their metadata.
    processed = [self copyOfSourceWithoutMetadata:source type:type];
  }

  CFRelease(source);

  if (!processed) {
    return data;
  }
  NSLog(@"[Mist] Image processing complete. Original: %lu bytes, Processed: %lu bytes",
        (unsigned long)data.length, (unsigned long)processed.length);
  return processed;
}

+ (BOOL)isLossyType:(NSString *)type {
  UTType *utType = [UTType typeWithIdentifier:type];
  return [utType conformsToType:UTTypeJPEG] || [utType conformsToType:UTTypeHEIC] ||
         [utType conformsToType:UTTypeHEIF] || [type isEqualToString:@"public.avif"] ||
         [utType conformsToType:UTTypeWebP];
}

#pragma mark - Encoding

/// The HDR gain map types to carry over. iPhones store HDR photos as an SDR
/// image plus a gain map; dropping the map, or decoding through NSImage
/// (which applies it), turns them into washed-out PQ HDR images.
+ (NSArray<NSString *> *)gainMapTypes {
  NSMutableArray *types = [NSMutableArray arrayWithObject:
      (__bridge NSString *)kCGImageAuxiliaryDataTypeHDRGainMap];
  if (@available(macOS 15.0, *)) {
    [types addObject:(__bridge NSString *)kCGImageAuxiliaryDataTypeISOGainMap];
  }
  return types;
}

+ (BOOL)sourceHasAppleGainMap:(CGImageSourceRef)source {
  CFDictionaryRef info = CGImageSourceCopyAuxiliaryDataInfoAtIndex(
      source, 0, kCGImageAuxiliaryDataTypeHDRGainMap);
  if (info) {
    CFRelease(info);
    return YES;
  }
  return NO;
}

/// Re-encodes the image the way it is stored, the SDR base image in its own
/// color space, keeping its orientation and gain maps.
+ (nullable NSData *)encodeImageFromSource:(CGImageSourceRef)source
                                      type:(NSString *)type
                                   quality:(nullable NSNumber *)quality
                            removeMetadata:(BOOL)removeMetadata {
  CGImageRef image = CGImageSourceCreateImageAtIndex(source, 0, NULL);
  if (!image) {
    return nil;
  }

  NSDictionary *sourceProperties =
      CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
  NSMutableDictionary *properties = [NSMutableDictionary dictionary];
  if (removeMetadata) {
    NSString *orientationKey = (__bridge NSString *)kCGImagePropertyOrientation;
    if (sourceProperties[orientationKey]) {
      properties[orientationKey] = sourceProperties[orientationKey];
    }
    // Apple's gain map reads its HDR headroom from the maker note.
    NSString *makerAppleKey = (__bridge NSString *)kCGImagePropertyMakerAppleDictionary;
    if ([self sourceHasAppleGainMap:source] && sourceProperties[makerAppleKey]) {
      properties[makerAppleKey] = sourceProperties[makerAppleKey];
    }
  } else {
    [properties addEntriesFromDictionary:sourceProperties];
  }
  if (quality) {
    properties[(__bridge NSString *)kCGImageDestinationLossyCompressionQuality] = quality;
  }

  NSMutableData *output = [NSMutableData data];
  CGImageDestinationRef destination = CGImageDestinationCreateWithData(
      (__bridge CFMutableDataRef)output, (__bridge CFStringRef)type, 1, NULL);
  if (!destination) {
    CGImageRelease(image);
    return nil;
  }

  CGImageDestinationAddImage(destination, image, (__bridge CFDictionaryRef)properties);
  for (NSString *auxiliaryType in [self gainMapTypes]) {
    CFDictionaryRef info = CGImageSourceCopyAuxiliaryDataInfoAtIndex(
        source, 0, (__bridge CFStringRef)auxiliaryType);
    if (info) {
      CGImageDestinationAddAuxiliaryDataInfo(destination, (__bridge CFStringRef)auxiliaryType, info);
      CFRelease(info);
    }
  }

  BOOL finished = CGImageDestinationFinalize(destination);
  CFRelease(destination);
  CGImageRelease(image);
  return finished ? output : nil;
}

/// Removes EXIF, GPS, IPTC and XMP metadata without re-encoding the pixels,
/// keeping only the orientation. Falls back to re-encoding where ImageIO
/// cannot rewrite metadata in place.
+ (nullable NSData *)copyOfSourceWithoutMetadata:(CGImageSourceRef)source
                                            type:(NSString *)type {
  if ([self sourceHasAppleGainMap:source]) {
    // Its maker note has to survive, which a lossless rewrite cannot keep.
    return [self encodeImageFromSource:source type:type quality:nil removeMetadata:YES];
  }

  NSDictionary *sourceProperties =
      CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
  CGMutableImageMetadataRef metadata = CGImageMetadataCreateMutable();
  NSNumber *orientation = sourceProperties[(__bridge NSString *)kCGImagePropertyOrientation];
  if (orientation) {
    CGImageMetadataSetValueMatchingImageProperty(metadata, kCGImagePropertyTIFFDictionary,
                                                 kCGImagePropertyTIFFOrientation,
                                                 (__bridge CFNumberRef)orientation);
  }
  NSDictionary *options = @{
    (__bridge NSString *)kCGImageDestinationMetadata : (__bridge id)metadata,
    (__bridge NSString *)kCGImageDestinationMergeMetadata : @NO,
    (__bridge NSString *)kCGImageMetadataShouldExcludeGPS : @YES,
  };

  NSMutableData *output = [NSMutableData data];
  CGImageDestinationRef destination = CGImageDestinationCreateWithData(
      (__bridge CFMutableDataRef)output, (__bridge CFStringRef)type, 1, NULL);
  BOOL copied = destination &&
      CGImageDestinationCopyImageSource(destination, source,
                                        (__bridge CFDictionaryRef)options, NULL);
  if (destination) {
    CFRelease(destination);
  }
  CFRelease(metadata);

  if (copied) {
    return output;
  }
  return [self encodeImageFromSource:source type:type quality:nil removeMetadata:YES];
}

@end
