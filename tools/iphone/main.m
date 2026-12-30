// Where the iPhone app starts. It does two things that LÖVE's own start doesn't, and then starts LÖVE.
#import <Foundation/Foundation.h>

extern int SDL_main(int argc, char *argv[]); // LÖVE's own start, in its love.cpp
extern int SDL_UIKitRunApp(int argc, char *argv[], int (*start)(int argc, char *argv[]));

// What must not come along in a phone's backup lies in this folder (disk in love2d/main.lua, and game/saving.lua).
// Apple's mark on a folder holds for all that is ever in it. One on a file is gone when the file is written anew.
static NSError *mark(void) {
  NSError *why = nil;
  NSFileManager *files = NSFileManager.defaultManager;
  NSURL *saves = [files URLForDirectory:NSApplicationSupportDirectory inDomain:NSUserDomainMask appropriateForURL:nil create:YES error:&why];
  if (!saves) return why;
  NSURL *folder = [saves URLByAppendingPathComponent:@"fuzzbury/device" isDirectory:YES]; // LÖVE keeps the saves in fuzzbury
  if (![files createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:&why]) return why;
  return [folder setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:&why] ? nil : why;
}

int main(int argc, char *argv[]) {
  @autoreleasepool {
    NSError *why = mark();
    if (why) NSLog(@"the device's folder is not marked: %@", why);
  }
  // SDL would hide the bar at the bottom and make players swipe twice to leave.
  setenv("SDL_IOS_HIDE_HOME_INDICATOR", "0", 1);
  return SDL_UIKitRunApp(argc, argv, SDL_main);
}
