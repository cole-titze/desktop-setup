// sunshine-virtual-display: a virtual display sized to the Moonlight/Moonbeam
// client for as long as a Sunshine stream runs.
//
//   sunshine-virtual-display start [W H FPS]  create it, make it the main display
//   sunshine-virtual-display stop             remove it, restore the monitors
//   sunshine-virtual-display status
//
// start/stop are meant for Sunshine's global_prep_cmd (do/undo). W/H/FPS
// default to SUNSHINE_CLIENT_WIDTH/HEIGHT/FPS, which Sunshine sets for prep
// commands. Sunshine captures the main display when output_name is blank, so
// it streams the virtual display with no other config.
//
// The display only exists while a process holds it, so "start" spawns a
// background copy of itself ("hold") and returns once the display is main.
// "hold" saves the display arrangement first and restores it when it exits:
// on "stop" (SIGTERM), or by itself if Sunshine goes away mid-stream.
//
// CGVirtualDisplay is a private CoreGraphics API (used by BetterDisplay,
// DeskPad and Chromium's tests); it needs no privacy grant.
//
// Build: clang -fobjc-arc -O2 -framework Foundation -framework CoreGraphics -framework IOKit \
//          sunshine-virtual-display.m -o sunshine-virtual-display

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include <signal.h>
#include <spawn.h>
#include <sys/sysctl.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property(retain, nonatomic) dispatch_queue_t queue;
@property(retain, nonatomic) NSString *name;
@property(nonatomic) unsigned int maxPixelsWide;
@property(nonatomic) unsigned int maxPixelsHigh;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) unsigned int productID;
@property(nonatomic) unsigned int vendorID;
@property(nonatomic) unsigned int serialNum;
@property(copy, nonatomic) void (^terminationHandler)(id, id);
@end

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(double)refreshRate;
@end

@interface CGVirtualDisplaySettings : NSObject
@property(retain, nonatomic) NSArray *modes;
@property(nonatomic) unsigned int hiDPI;
@end

@interface CGVirtualDisplay : NSObject
@property(readonly, nonatomic) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

extern char **environ;

static NSString *StateDir(void) {
  NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/sunshine-virtual-display"];
  [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
  return dir;
}
static NSString *PidFile(void) { return [StateDir() stringByAppendingPathComponent:@"hold.pid"]; }
static NSString *LogFile(void) {
  return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Logs/sunshine-virtual-display.log"];
}

static void Log(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void Log(NSString *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
  va_end(ap);
  NSDateFormatter *df = [NSDateFormatter new];
  df.dateFormat = @"yyyy-MM-dd HH:mm:ss";
  NSString *line = [NSString stringWithFormat:@"[%@ %d] %@\n", [df stringFromDate:[NSDate date]], getpid(), msg];
  fputs(line.UTF8String, stderr);
  NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:LogFile()];
  if (!fh) {
    [[NSFileManager defaultManager] createFileAtPath:LogFile() contents:nil attributes:nil];
    fh = [NSFileHandle fileHandleForWritingAtPath:LogFile()];
  }
  [fh seekToEndOfFile];
  [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
  [fh closeFile];
}

static pid_t ReadPid(void) {
  NSString *s = [NSString stringWithContentsOfFile:PidFile() encoding:NSUTF8StringEncoding error:nil];
  pid_t pid = (pid_t)s.intValue;
  return (pid > 0 && kill(pid, 0) == 0) ? pid : 0;
}

static NSString *ProcName(pid_t pid) {
  struct kinfo_proc kp;
  size_t len = sizeof(kp);
  int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, pid};
  if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len == 0) return nil;
  return [NSString stringWithUTF8String:kp.kp_proc.p_comm];
}
static pid_t ParentPid(pid_t pid) {
  struct kinfo_proc kp;
  size_t len = sizeof(kp);
  int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, pid};
  if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len == 0) return 0;
  return kp.kp_eproc.e_ppid;
}
// The Sunshine process that ran us (prep commands go through sh), or 0.
static pid_t FindSunshine(void) {
  for (pid_t p = getppid(); p > 1; p = ParentPid(p)) {
    if ([[ProcName(p) lowercaseString] containsString:@"sunshine"]) return p;
  }
  return 0;
}

// macOS won't add or remove displays, or change the layout, while every
// physical display is asleep (it keeps the virtual one as the last active
// display). Declaring user activity wakes them, like a key press would.
static void WakeDisplays(void) {
  IOPMAssertionID a;
  if (IOPMAssertionDeclareUserActivity(CFSTR("sunshine-virtual-display"), kIOPMUserActiveLocal, &a) == kIOReturnSuccess) {
    IOPMAssertionRelease(a);
  }
  [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
}

// Sunshine holds a power assertion (keep the display awake) only while it
// captures, i.e. while a client is actually streaming.
static BOOL SunshineCapturing(pid_t sunshine) {
  CFDictionaryRef byProc = NULL;
  if (IOPMCopyAssertionsByProcess(&byProc) != kIOReturnSuccess || !byProc) return NO;
  NSDictionary *d = CFBridgingRelease(byProc);
  NSArray *mine = d[@(sunshine)];
  return mine.count > 0;
}

// ---- display arrangement ----------------------------------------------------

static const unsigned kVendor = 0x5355, kProduct = 0x4E53;  // "SU" "NS"

static BOOL IsOurs(CGDirectDisplayID d) {
  return CGDisplayVendorNumber(d) == kVendor && CGDisplayModelNumber(d) == kProduct;
}

// Physical monitors can get new display IDs when they wake, so match them by
// vendor/model/serial as well as by ID.
static NSString *Key(CGDirectDisplayID d) {
  return [NSString stringWithFormat:@"%x/%x/%u", CGDisplayVendorNumber(d), CGDisplayModelNumber(d), CGDisplaySerialNumber(d)];
}

static uint32_t OnlineDisplays(CGDirectDisplayID *ids) {
  uint32_t n = 0;
  CGGetOnlineDisplayList(32, ids, &n);
  return n;
}

static NSDictionary *ModeInfo(CGDisplayModeRef m) {
  return @{
    @"w" : @(CGDisplayModeGetWidth(m)),
    @"h" : @(CGDisplayModeGetHeight(m)),
    @"pw" : @(CGDisplayModeGetPixelWidth(m)),
    @"ph" : @(CGDisplayModeGetPixelHeight(m)),
    @"hz" : @(CGDisplayModeGetRefreshRate(m)),
  };
}

// The display's mode matching info, including the 1x/2x duplicates macOS
// normally hides. NULL if none matches. Caller releases.
static CGDisplayModeRef FindMode(CGDirectDisplayID d, size_t w, size_t h, size_t pw, size_t ph, double hz) {
  NSDictionary *opts = @{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes : @YES};
  CFArrayRef all = CGDisplayCopyAllDisplayModes(d, (__bridge CFDictionaryRef)opts);
  CGDisplayModeRef found = NULL;
  for (CFIndex i = 0; all && i < CFArrayGetCount(all) && !found; i++) {
    CGDisplayModeRef m = (CGDisplayModeRef)CFArrayGetValueAtIndex(all, i);
    if (CGDisplayModeGetWidth(m) == w && CGDisplayModeGetHeight(m) == h && CGDisplayModeGetPixelWidth(m) == pw &&
        CGDisplayModeGetPixelHeight(m) == ph && (hz <= 0 || fabs(CGDisplayModeGetRefreshRate(m) - hz) < 1)) {
      found = CGDisplayModeRetain(m);
    }
  }
  if (all) CFRelease(all);
  return found;
}

static NSArray<NSDictionary *> *SnapshotLayout(void) {
  CGDirectDisplayID ids[32];
  uint32_t n = OnlineDisplays(ids);
  NSMutableArray *out = [NSMutableArray array];
  for (uint32_t i = 0; i < n; i++) {
    if (IsOurs(ids[i])) continue;
    CGRect b = CGDisplayBounds(ids[i]);
    CGDisplayModeRef m = CGDisplayCopyDisplayMode(ids[i]);
    [out addObject:@{
      @"id" : @(ids[i]),
      @"key" : Key(ids[i]),
      @"x" : @((int)b.origin.x),
      @"y" : @((int)b.origin.y),
      @"mode" : m ? ModeInfo(m) : @{},
    }];
    if (m) CGDisplayModeRelease(m);
  }
  return out;
}

static NSDictionary *Saved(NSArray<NSDictionary *> *layout, CGDirectDisplayID d) {
  for (NSDictionary *e in layout) if ([e[@"id"] unsignedIntValue] == d) return e;
  for (NSDictionary *e in layout) if ([e[@"key"] isEqualToString:Key(d)]) return e;
  return nil;
}

// ForSession everywhere: never saved, so a crash can't leave macOS remembering
// any of this. Restores mirroring (off), position and resolution.
static BOOL RestoreLayout(NSArray<NSDictionary *> *layout) {
  CGDirectDisplayID ids[32];
  uint32_t n = OnlineDisplays(ids);
  CGDisplayConfigRef cfg;
  if (CGBeginDisplayConfiguration(&cfg) != kCGErrorSuccess) return NO;
  for (uint32_t i = 0; i < n; i++) {
    NSDictionary *e = IsOurs(ids[i]) ? nil : Saved(layout, ids[i]);
    if (!e) continue;
    if (CGDisplayMirrorsDisplay(ids[i]) != kCGNullDirectDisplay) {
      CGConfigureDisplayMirrorOfDisplay(cfg, ids[i], kCGNullDirectDisplay);
    }
    NSDictionary *mi = e[@"mode"];
    if (mi.count) {
      CGDisplayModeRef want = FindMode(ids[i], [mi[@"w"] unsignedLongValue], [mi[@"h"] unsignedLongValue],
                                       [mi[@"pw"] unsignedLongValue], [mi[@"ph"] unsignedLongValue], [mi[@"hz"] doubleValue]);
      if (want) {
        CGConfigureDisplayWithDisplayMode(cfg, ids[i], want, NULL);
        CGDisplayModeRelease(want);
      }
    }
    CGConfigureDisplayOrigin(cfg, ids[i], [e[@"x"] intValue], [e[@"y"] intValue]);
  }
  return CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession) == kCGErrorSuccess;
}

// The main display is the one at (0,0): put the virtual display there and
// shift the monitors right by its width, keeping their arrangement. (Not
// mirroring: Sunshine streamed a black screen from a mirror-set master.) The
// mouse follows only with Sunshine's input aimed at the current main display
// (libvirtualhid #145, in Sunshine v2026.1208+).
static BOOL AnyMirrored(CGDirectDisplayID vid) {
  CGDirectDisplayID ids[32];
  uint32_t n = OnlineDisplays(ids);
  for (uint32_t i = 0; i < n; i++) {
    if (ids[i] != vid && CGDisplayMirrorsDisplay(ids[i]) != kCGNullDirectDisplay) return YES;
  }
  return NO;
}

static BOOL MakeMain(CGDirectDisplayID vid) {
  CGRect vb = CGDisplayBounds(vid);
  CGDirectDisplayID ids[32];
  uint32_t n = OnlineDisplays(ids);
  CGDisplayConfigRef cfg;
  if (CGBeginDisplayConfiguration(&cfg) != kCGErrorSuccess) return NO;
  CGConfigureDisplayOrigin(cfg, vid, 0, 0);
  for (uint32_t i = 0; i < n; i++) {
    if (ids[i] == vid) continue;
    // macOS can remember mirroring for this set of displays; never mirror.
    CGConfigureDisplayMirrorOfDisplay(cfg, ids[i], kCGNullDirectDisplay);
    CGRect b = CGDisplayBounds(ids[i]);
    CGConfigureDisplayOrigin(cfg, ids[i], (int)(b.origin.x + vb.size.width), (int)b.origin.y);
  }
  return CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession) == kCGErrorSuccess;
}

// macOS picks its own default mode for a new display from its size (it chose
// 800x600 pixels for a 1600x1200 one), so set the exact one.
static BOOL SetExactMode(CGDirectDisplayID vid, int w, int h, int fps, BOOL hidpi) {
  size_t pw = (size_t)w, ph = (size_t)h;
  CGDisplayModeRef m = FindMode(vid, hidpi ? pw / 2 : pw, hidpi ? ph / 2 : ph, pw, ph, fps);
  if (!m) m = FindMode(vid, hidpi ? pw / 2 : pw, hidpi ? ph / 2 : ph, pw, ph, 0);
  if (!m) return NO;
  CGDisplayConfigRef cfg;
  BOOL ok = NO;
  if (CGBeginDisplayConfiguration(&cfg) == kCGErrorSuccess) {
    CGConfigureDisplayWithDisplayMode(cfg, vid, m, NULL);
    ok = CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession) == kCGErrorSuccess;
  }
  CGDisplayModeRelease(m);
  return ok;
}

// Checked by the display's size in points: the in-process view of the current
// mode (CGDisplayCopyDisplayMode) lags behind, so waiting for it made every
// start take the full retry time, while the bounds update at once.
static BOOL HasExactMode(CGDirectDisplayID vid, int w, int h, BOOL hidpi) {
  CGRect b = CGDisplayBounds(vid);
  return (int)b.size.width == (hidpi ? w / 2 : w) && (int)b.size.height == (hidpi ? h / 2 : h);
}

static void Spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }

// Display reconfigurations, so the display is only handed to Sunshine once
// macOS has finished rearranging (12-18: capture lost every display 6 s after
// the virtual one became main, and the client stayed black). Changes in the
// first minute are logged to catch what moves the displays.
static CFAbsoluteTime gLastReconfig = 0, gReadyAt = 0;
static void OnReconfig(CGDirectDisplayID d, CGDisplayChangeSummaryFlags flags, void *info) {
  if (flags & kCGDisplayBeginConfigurationFlag) return;
  gLastReconfig = CFAbsoluteTimeGetCurrent();
  if (gReadyAt > 0 && gLastReconfig - gReadyAt < 60)
    Log(@"display %u changed %.1f s after ready (flags 0x%x)", d, gLastReconfig - gReadyAt, flags);
}

// ---- hold: own the display until told to stop -----------------------------

static volatile sig_atomic_t gStop = 0;
static void OnSignal(int sig) { gStop = 1; }

static void ClearState(void) {
  [[NSFileManager defaultManager] removeItemAtPath:PidFile() error:nil];
  [[NSFileManager defaultManager] removeItemAtPath:[StateDir() stringByAppendingPathComponent:@"ready"] error:nil];
}

static CGVirtualDisplay *CreateDisplay(int w, int h, int fps, BOOL hidpi) {
  // macOS remembers a display's mode by vendor/product/serial and reapplies
  // it, and the in-process mode list can be too stale to change it back (a
  // 2796x1290 display came up at the 1600x1200 of the one before). So each
  // size and scale gets its own serial. Try the next one if a removed display
  // with the same serial hasn't gone away yet.
  unsigned base = ((unsigned)w << 17) ^ ((unsigned)h << 2) ^ (hidpi ? 1 : 0);
  for (unsigned serial = base; serial < base + 3; serial++) {
    CGVirtualDisplayDescriptor *desc = [CGVirtualDisplayDescriptor new];
    desc.queue = dispatch_get_main_queue();
    desc.name = @"Sunshine Virtual Display";
    desc.maxPixelsWide = (unsigned)w;
    desc.maxPixelsHigh = (unsigned)h;
    double ppi = hidpi ? 220 : 110;  // Retina-class for 2x, desktop-monitor-class for 1x
    desc.sizeInMillimeters = CGSizeMake(w * 25.4 / ppi, h * 25.4 / ppi);
    desc.vendorID = kVendor;
    desc.productID = kProduct;
    desc.serialNum = serial;
    desc.terminationHandler = ^(id a, id b) {
      Log(@"virtual display terminated by the system");
      gStop = 1;
    };
    CGVirtualDisplay *display = [[CGVirtualDisplay alloc] initWithDescriptor:desc];
    CGVirtualDisplaySettings *settings = [CGVirtualDisplaySettings new];
    settings.hiDPI = hidpi ? 1 : 0;
    NSMutableArray *modes = [NSMutableArray array];
    if (hidpi) [modes addObject:[[CGVirtualDisplayMode alloc] initWithWidth:w / 2 height:h / 2 refreshRate:fps]];
    [modes addObject:[[CGVirtualDisplayMode alloc] initWithWidth:w height:h refreshRate:fps]];
    settings.modes = modes;
    if (display && [display applySettings:settings] && display.displayID) return display;
    Log(@"could not create the virtual display with serial %#x", serial);
  }
  return nil;
}

static int Hold(int w, int h, int fps, pid_t sunshine) {
  signal(SIGTERM, OnSignal);
  signal(SIGINT, OnSignal);
  signal(SIGHUP, SIG_IGN);
  [[NSString stringWithFormat:@"%d", getpid()] writeToFile:PidFile() atomically:YES encoding:NSUTF8StringEncoding error:nil];

  WakeDisplays();
  NSArray *before = SnapshotLayout();

  // HiDPI (2x) for big phone/tablet resolutions, so text isn't tiny; the
  // full-resolution 1x mode is offered too. Judged by the longer side, so a
  // phone held vertically (1290x2796) gets 2x like it does sideways.
  BOOL hidpi = w % 2 == 0 && h % 2 == 0 && MAX(w, h) >= 2200;
  CGVirtualDisplay *display = CreateDisplay(w, h, fps, hidpi);
  if (!display) {
    ClearState();
    return 1;
  }
  CGDirectDisplayID vid = display.displayID;
  CGDisplayRegisterReconfigurationCallback(OnReconfig, NULL);

  // Exact resolution, then make it main. Retry both for ~5 s: waking monitors
  // re-enumerate (new IDs), and a configuration made during that fails
  // (12-08: the mode change failed 4 times in a row right after the monitors
  // came back, leaving the display at 800x600 points).
  for (int i = 0; i < 20; i++) {
    BOOL exact = HasExactMode(vid, w, h, hidpi), main = CGMainDisplayID() == vid && !AnyMirrored(vid);
    if (exact && main) break;
    if (!exact) SetExactMode(vid, w, h, fps, hidpi);
    if (!main) MakeMain(vid);
    Spin(0.25);
  }
  // Then wait until nothing has changed for 1.5 s (at most 3 s more).
  CFAbsoluteTime settleStart = CFAbsoluteTimeGetCurrent();
  if (gLastReconfig == 0) gLastReconfig = settleStart;
  while (CFAbsoluteTimeGetCurrent() - gLastReconfig < 1.5 && CFAbsoluteTimeGetCurrent() - settleStart < 3) {
    Spin(0.1);
    if (CGMainDisplayID() != vid) MakeMain(vid);
  }
  CGRect vb = CGDisplayBounds(vid);
  Log(@"display %u: %dx%d@%d hidpi=%d (%gx%g points) main=%d sunshine=%d", vid, w, h, fps, hidpi,
      vb.size.width, vb.size.height, CGMainDisplayID() == vid, sunshine);
  [[NSString stringWithFormat:@"%u", vid] writeToFile:[StateDir() stringByAppendingPathComponent:@"ready"]
                                           atomically:YES encoding:NSUTF8StringEncoding error:nil];
  gReadyAt = CFAbsoluteTimeGetCurrent();

  // Sunshine only runs the undo command when the client quits the app. After a
  // plain disconnect, keep the display for a while (an iPhone/iPad disconnects
  // whenever the app goes to the background) and then remove it.
  const char *idleEnv = getenv("SVD_IDLE_MINUTES");
  double idleLimit = (idleEnv && atof(idleEnv) > 0 ? atof(idleEnv) : 10) * 60;
  NSDate *idleSince = nil;
  BOOL seen = NO;
  while (!gStop) {
    Spin(0.5);
    if (sunshine <= 0) continue;
    if (kill(sunshine, 0) != 0) {
      Log(@"sunshine (pid %d) is gone; removing the display", sunshine);
      break;
    }
    if (SunshineCapturing(sunshine)) {
      if (idleSince) Log(@"stream resumed");
      seen = YES;
      idleSince = nil;
    } else if (seen && !idleSince) {
      Log(@"stream disconnected; removing the display in %g min unless it resumes", idleLimit / 60);
      idleSince = [NSDate date];
    } else if (idleSince && -idleSince.timeIntervalSinceNow > idleLimit) {
      Log(@"no stream for %g min; removing the display", idleLimit / 60);
      break;
    }
  }

  WakeDisplays();
  display = nil;  // releasing it removes the display
  for (int i = 0; i < 20 && CGDisplayIsOnline(vid); i++) Spin(0.1);
  BOOL restored = NO;
  for (int i = 0; i < 8 && !(restored = RestoreLayout(before)); i++) Spin(0.25);
  ClearState();
  Log(@"display %u removed, layout restored=%d", vid, restored);
  return 0;
}

// ---- start / stop -----------------------------------------------------------

// Physical monitors' IDs as a string ("" = none awake), for spotting changes.
static NSString *AwakeMonitors(void) {
  CGDirectDisplayID ids[32];
  uint32_t n = OnlineDisplays(ids);
  NSMutableArray *awake = [NSMutableArray array];
  for (uint32_t i = 0; i < n; i++) {
    if (IsOurs(ids[i])) continue;
    if (!CGDisplayIsActive(ids[i]) || CGDisplayIsAsleep(ids[i])) return @"";
    [awake addObject:@(ids[i])];
  }
  return [awake componentsJoinedByString:@","];
}

// Wakes the monitors and waits until every one is awake and their IDs have
// held still for 1.5 s. A virtual display added while monitors are still
// waking (they re-enumerate with new IDs) left WindowServer unable to capture
// the real monitors until logout: Screen Sharing showed black (12-10, a stream
// started with the Mac locked and its screens asleep). Gives up after limit s.
static BOOL WaitForMonitors(double limit) {
  NSDate *start = [NSDate date], *stableSince = nil;
  NSString *last = nil;
  while (-start.timeIntervalSinceNow < limit) {
    WakeDisplays();  // also spins the run loop 0.5 s, refreshing CoreGraphics' view
    NSString *now = AwakeMonitors();
    if (now.length == 0 || ![now isEqualToString:last]) {
      last = now;
      stableSince = now.length ? [NSDate date] : nil;
    } else if (-stableSince.timeIntervalSinceNow >= 1.5) {
      return YES;
    }
  }
  return NO;
}

static int Stop(void) {
  pid_t pid = ReadPid();
  if (!pid) return 0;
  kill(pid, SIGTERM);
  for (int i = 0; i < 100 && kill(pid, 0) == 0; i++) usleep(100000);
  if (kill(pid, 0) == 0) {
    Log(@"hold (pid %d) didn't exit; killing it", pid);
    kill(pid, SIGKILL);
  }
  return 0;
}

static int EnvInt(const char *name, int fallback) {
  const char *v = getenv(name);
  return (v && atoi(v) > 0) ? atoi(v) : fallback;
}

static int Start(int argc, const char *argv[]) {
  int w = argc > 2 ? atoi(argv[2]) : EnvInt("SUNSHINE_CLIENT_WIDTH", 0);
  int h = argc > 3 ? atoi(argv[3]) : EnvInt("SUNSHINE_CLIENT_HEIGHT", 0);
  int fps = argc > 4 ? atoi(argv[4]) : EnvInt("SUNSHINE_CLIENT_FPS", 60);
  if (w < 640 || h < 480 || w > 8192 || h > 8192 || fps < 1 || fps > 240) {
    Log(@"bad size %dx%d@%d; leaving the displays alone", w, h, fps);
    return 0;  // never block the stream
  }
  Stop();  // a leftover from a crashed stream
  [[NSFileManager defaultManager] removeItemAtPath:[StateDir() stringByAppendingPathComponent:@"ready"] error:nil];

  // Only add a display once the monitors are awake and settled. If they aren't
  // in time, stream the current main display at its own size instead: a wrong
  // size is better than breaking Screen Sharing.
  NSDate *waitStart = [NSDate date];
  if (!WaitForMonitors(EnvInt("SVD_WAKE_SECONDS", 6))) {
    Log(@"monitors not awake and settled in time; streaming the current main display without a virtual one");
    return 0;
  }
  double waited = -waitStart.timeIntervalSinceNow;
  if (waited > 2.5) Log(@"monitors settled after %.1f s", waited);

  char path[PATH_MAX];
  uint32_t size = sizeof(path);
  if (_NSGetExecutablePath(path, &size) != 0) return 0;
  NSString *ws = [NSString stringWithFormat:@"%d", w], *hs = [NSString stringWithFormat:@"%d", h],
           *fs = [NSString stringWithFormat:@"%d", fps], *ss = [NSString stringWithFormat:@"%d", FindSunshine()];
  char *args[] = {path, "hold", (char *)ws.UTF8String, (char *)hs.UTF8String, (char *)fs.UTF8String,
                  (char *)ss.UTF8String, NULL};

  // Detach fully (own session, stdio to /dev/null) so Sunshine doesn't wait on it.
  posix_spawn_file_actions_t fa;
  posix_spawn_file_actions_init(&fa);
  posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0);
  posix_spawn_file_actions_addopen(&fa, 1, "/dev/null", O_WRONLY, 0);
  posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
  posix_spawnattr_t attr;
  posix_spawnattr_init(&attr);
  posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT);
  pid_t child;
  int rc = posix_spawn(&child, path, &fa, &attr, args, environ);
  posix_spawn_file_actions_destroy(&fa);
  posix_spawnattr_destroy(&attr);
  if (rc != 0) {
    Log(@"spawn failed: %d", rc);
    return 0;
  }
  // Return once the display is up and settled (or after 10 s), so Sunshine captures it.
  NSString *ready = [StateDir() stringByAppendingPathComponent:@"ready"];
  for (int i = 0; i < 100; i++) {
    if ([[NSFileManager defaultManager] fileExistsAtPath:ready]) return 0;
    if (kill(child, 0) != 0) break;
    usleep(100000);
  }
  Log(@"display not ready in time; the stream will use the current main display");
  return 0;
}

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    NSString *cmd = argc > 1 ? @(argv[1]) : @"";
    if ([cmd isEqualToString:@"start"]) return Start(argc, argv);
    if ([cmd isEqualToString:@"stop"]) return Stop();
    if ([cmd isEqualToString:@"hold"] && argc > 5) return Hold(atoi(argv[2]), atoi(argv[3]), atoi(argv[4]), atoi(argv[5]));
    if ([cmd isEqualToString:@"status"]) {
      pid_t pid = ReadPid();
      printf(pid ? "active (pid %d)\n" : "inactive\n", pid);
      return 0;
    }
    fprintf(stderr, "usage: %s start [W H FPS] | stop | status\n", argv[0]);
    return 2;
  }
}
