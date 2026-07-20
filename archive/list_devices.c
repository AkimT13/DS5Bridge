// list_usb.c
// A minimal IOKit program that lists every USB device connected to the Mac,
// printing its Vendor ID, Product ID, and name.
//
// Compile on your Mac with:
//   clang -framework IOKit -framework CoreFoundation list_usb.c -o list_usb
// Run with:
//   ./list_usb

#include <IOKit/IOKitLib.h>
#include <IOKit/usb/IOUSBHostFamilyDefinitions.h>
#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>

int main(void) {
    // -----------------------------------------------------------------
    // STEP 1: Build a "matching dictionary" describing what we want.
    //
    // IOServiceMatching(kIOUSBDeviceClassName) creates a CFDictionary
    // that says "match any IOKit service whose class is IOUSBHostDevice"
    // (kIOUSBDeviceClassName resolves to that string). This is the
    // standard class for USB devices on modern macOS.
    // -----------------------------------------------------------------
    CFMutableDictionaryRef matchingDict = IOServiceMatching(kIOUSBHostDeviceClassName);

    if (matchingDict == NULL) {
        fprintf(stderr, "Failed to create matching dictionary\n");
        return 1;
    }

    // -----------------------------------------------------------------
    // STEP 2: Ask the IOKit registry for every service matching that dict.
    //
    // kIOMainPortDefault tells IOKit "use the default connection to the
    // kernel" (this used to be called kIOMasterPortDefault on older SDKs).
    //
    // IMPORTANT: IOServiceGetMatchingServices CONSUMES matchingDict --
    // you do not release it yourself afterward.
    //
    // On success, `iterator` is filled with a handle you can walk one
    // device at a time.
    // -----------------------------------------------------------------
    io_iterator_t iterator = IO_OBJECT_NULL;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault,
                                                     matchingDict,
                                                     &iterator);

    if (kr != KERN_SUCCESS) {
        fprintf(stderr, "IOServiceGetMatchingServices failed: %d\n", kr);
        return 1;
    }

    // -----------------------------------------------------------------
    // STEP 3: Walk the iterator. Each call to IOIteratorNext gives us
    // one io_service_t -- a handle/reference to one device's entry in
    // the IOKit registry. When there are no more devices, it returns
    // IO_OBJECT_NULL (0) and the loop ends.
    // -----------------------------------------------------------------
    io_service_t device;
    int count = 0;

    while ((device = IOIteratorNext(iterator)) != IO_OBJECT_NULL) {
        count++;

        // -------------------------------------------------------------
        // STEP 4: Pull this device's properties out as a CFDictionary.
        //
        // This is the big one -- IORegistryEntryCreateCFProperties reads
        // ALL properties IOKit knows about this device (vendor ID,
        // product ID, name, serial number, speed, etc.) and hands them
        // back as a standard CFDictionary you can query by key.
        // -------------------------------------------------------------
        CFMutableDictionaryRef properties = NULL;
        kr = IORegistryEntryCreateCFProperties(device,
                                                &properties,
                                                kCFAllocatorDefault,
                                                kNilOptions);

        if (kr == KERN_SUCCESS && properties != NULL) {
            // Vendor ID -- key is "idVendor", stored as a CFNumber
            CFNumberRef vendorIDRef = CFDictionaryGetValue(properties, CFSTR("idVendor"));
            int vendorID = 0;
            if (vendorIDRef) {
                CFNumberGetValue(vendorIDRef, kCFNumberIntType, &vendorID);
            }

            // Product ID -- key is "idProduct"
            CFNumberRef productIDRef = CFDictionaryGetValue(properties, CFSTR("idProduct"));
            int productID = 0;
            if (productIDRef) {
                CFNumberGetValue(productIDRef, kCFNumberIntType, &productID);
            }

            // Product name -- key is "USB Product Name", stored as CFString.
            // Not every device has one, so we guard against NULL.
            CFStringRef nameRef = CFDictionaryGetValue(properties, CFSTR("USB Product Name"));
            char nameBuffer[256] = "(no name)";
            if (nameRef) {
                CFStringGetCString(nameRef, nameBuffer, sizeof(nameBuffer), kCFStringEncodingUTF8);
            }

            printf("Device #%d: %-30s VendorID=0x%04x ProductID=0x%04x\n",
                   count, nameBuffer, vendorID, productID);

            // We created this dictionary, so we must release it.
            CFRelease(properties);
        } else {
            printf("Device #%d: (failed to read properties)\n", count);
        }

        // -------------------------------------------------------------
        // STEP 5: Release the device handle itself. Every io_service_t
        // returned by IOIteratorNext must be released or you leak kernel
        // references.
        // -------------------------------------------------------------
        IOObjectRelease(device);
    }

    // Release the iterator itself too, same rule.
    IOObjectRelease(iterator);

    printf("\nTotal USB devices found: %d\n", count);
    return 0;
}