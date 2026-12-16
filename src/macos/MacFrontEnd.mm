// FERPECT: native macOS user interface, see MacFrontEnd.hh.

#include "MacFrontEnd.hh"

#import <Cocoa/Cocoa.h>

#include <SDL3/SDL.h>

using openmsx::NativeMenuItem;

@interface FerpectMenuController : NSObject <NSMenuDelegate>
- (void)itemChosen:(id)sender;
@end

static std::function<std::vector<NativeMenuItem>()> menuBuilder;
static std::vector<NativeMenuItem> menuModel;
static CFAbsoluteTime menuModelTime = 0;
static FerpectMenuController* menuController = nil;

static NSString* toNS(const std::string& s)
{
	NSString* result = [NSString stringWithUTF8String:s.c_str()];
	return result ? result : @"";
}

// The description of the menus. Building it is cheap, but when macOS looks
// for a key equivalent it asks every menu in a row: reuse it for a moment.
static const std::vector<NativeMenuItem>& currentModel()
{
	CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
	if (menuModel.empty() || ((now - menuModelTime) > 0.2)) {
		if (menuBuilder) menuModel = menuBuilder();
		menuModelTime = now;
	}
	return menuModel;
}

static void fillMenu(NSMenu* menu, const std::vector<NativeMenuItem>& items);

static NSMenuItem* makeItem(const NativeMenuItem& it)
{
	using S = NativeMenuItem::Standard;
	if (it.standard == S::SEPARATOR) {
		return [NSMenuItem separatorItem];
	}

	SEL sel = nil;
	id target = nil;
	switch (it.standard) {
	case S::HIDE:        sel = @selector(hide:);                   target = NSApp; break;
	case S::HIDE_OTHERS: sel = @selector(hideOtherApplications:);  target = NSApp; break;
	case S::SHOW_ALL:    sel = @selector(unhideAllApplications:);  target = NSApp; break;
	case S::QUIT:        sel = @selector(terminate:);              target = NSApp; break;
	case S::BRING_ALL_TO_FRONT: sel = @selector(arrangeInFront:);  target = NSApp; break;
	case S::MINIMIZE:    sel = @selector(performMiniaturize:);     break; // to the key window
	case S::ZOOM:        sel = @selector(performZoom:);            break;
	case S::CLOSE:       sel = @selector(performClose:);           break;
	case S::SERVICES:    break;
	default:             sel = @selector(itemChosen:);             target = menuController; break;
	}

	NSMenuItem* item = [[NSMenuItem alloc] initWithTitle:toNS(it.title)
	                                              action:sel
	                                       keyEquivalent:toNS(it.key)];
	if (!it.key.empty()) {
		NSEventModifierFlags flags = 0;
		if (it.mods & NativeMenuItem::CMD)   flags |= NSEventModifierFlagCommand;
		if (it.mods & NativeMenuItem::SHIFT) flags |= NSEventModifierFlagShift;
		if (it.mods & NativeMenuItem::ALT)   flags |= NSEventModifierFlagOption;
		if (it.mods & NativeMenuItem::CTRL)  flags |= NSEventModifierFlagControl;
		item.keyEquivalentModifierMask = flags;
	}
	item.target = target;

	if (it.standard == S::SERVICES) {
		NSMenu* services = [[NSMenu alloc] initWithTitle:toNS(it.title)];
		item.submenu = services;
		NSApp.servicesMenu = services;
	} else if (!it.children.empty()) {
		NSMenu* sub = [[NSMenu alloc] initWithTitle:toNS(it.title)];
		sub.autoenablesItems = NO;
		fillMenu(sub, it.children);
		item.submenu = sub;
		item.action = nil;
		item.target = nil;
		item.enabled = it.enabled ? YES : NO;
	} else if (it.standard == S::NONE) {
		std::function<void()> action = it.action;
		item.representedObject = [^{ if (action) action(); } copy];
		item.enabled = (it.enabled && it.action) ? YES : NO;
		item.state = it.checked ? NSControlStateValueOn : NSControlStateValueOff;
	}
	return item;
}

static void fillMenu(NSMenu* menu, const std::vector<NativeMenuItem>& items)
{
	for (const auto& it : items) {
		[menu addItem:makeItem(it)];
	}
}

@implementation FerpectMenuController

- (void)itemChosen:(id)sender
{
	id object = [sender representedObject];
	if (object) {
		void (^block)(void) = object;
		block();
	}
}

// A top-level menu is about to be shown, or macOS looks for a key
// equivalent in it: fill it again from the current state.
- (void)menuNeedsUpdate:(NSMenu*)menu
{
	NSInteger index = [NSApp.mainMenu indexOfItemWithSubmenu:menu];
	const auto& model = currentModel();
	if ((index < 0) || (size_t(index) >= model.size())) return;
	[menu removeAllItems];
	fillMenu(menu, model[size_t(index)].children);
}

@end

namespace openmsx::mac {

void installMenuBar(std::function<std::vector<NativeMenuItem>()> builder)
{
	@autoreleasepool {
		menuBuilder = std::move(builder);
		menuModel.clear();
		if (!menuController) {
			menuController = [[FerpectMenuController alloc] init];
		}
		// no "Show Tab Bar" etc. in our menus
		NSWindow.allowsAutomaticWindowTabbing = NO;

		NSMenu* bar = [[NSMenu alloc] initWithTitle:@""];
		for (const auto& top : currentModel()) {
			NSMenuItem* topItem = [[NSMenuItem alloc] initWithTitle:toNS(top.title)
			                                                 action:nil
			                                          keyEquivalent:@""];
			NSMenu* menu = [[NSMenu alloc] initWithTitle:toNS(top.title)];
			menu.autoenablesItems = NO;
			fillMenu(menu, top.children);
			topItem.submenu = menu;
			[bar addItem:topItem];
			switch (top.role) {
			case NativeMenuItem::Role::WINDOW:
				// macOS itself adds the list of windows here
				NSApp.windowsMenu = menu;
				break;
			case NativeMenuItem::Role::HELP:
				NSApp.helpMenu = menu;
				break;
			case NativeMenuItem::Role::APP:
				break;
			default:
				menu.delegate = menuController;
				break;
			}
		}
		NSApp.mainMenu = bar;
	}
}

void configureMainWindow(SDL_Window* window)
{
	@autoreleasepool {
		if (!window) return;
		void* p = SDL_GetPointerProperty(SDL_GetWindowProperties(window),
		                                 SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, nullptr);
		if (!p) return;
		NSWindow* nsWindow = (__bridge NSWindow*)p;
		nsWindow.tabbingMode = NSWindowTabbingModeDisallowed;
		// the green button puts the window in full screen, in its own Space
		nsWindow.collectionBehavior |= NSWindowCollectionBehaviorFullScreenPrimary;
	}
}

static NSArray<NSString*>* toTypes(const std::vector<std::string>& extensions)
{
	NSMutableArray<NSString*>* result = [NSMutableArray array];
	for (const auto& e : extensions) {
		if (!e.empty()) [result addObject:toNS(e)];
	}
	return result;
}

std::optional<std::string> runOpenPanel(
	const std::string& title, const std::vector<std::string>& extensions,
	bool chooseDirectory, const std::string& startDir)
{
	@autoreleasepool {
		NSOpenPanel* panel = [NSOpenPanel openPanel];
		panel.message = toNS(title);
		panel.canChooseFiles = chooseDirectory ? NO : YES;
		panel.canChooseDirectories = chooseDirectory ? YES : NO;
		panel.allowsMultipleSelection = NO;
		panel.resolvesAliases = YES;
		if (!startDir.empty()) {
			panel.directoryURL = [NSURL fileURLWithPath:toNS(startDir) isDirectory:YES];
		}
		if (!chooseDirectory && !extensions.empty()) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			panel.allowedFileTypes = toTypes(extensions);
#pragma clang diagnostic pop
		}
		if ([panel runModal] != NSModalResponseOK) return {};
		NSURL* url = panel.URL;
		if (!url || !url.fileSystemRepresentation) return {};
		return std::string(url.fileSystemRepresentation);
	}
}

std::optional<std::string> runSavePanel(
	const std::string& title, const std::vector<std::string>& extensions,
	const std::string& startDir)
{
	@autoreleasepool {
		NSSavePanel* panel = [NSSavePanel savePanel];
		panel.message = toNS(title);
		panel.canCreateDirectories = YES;
		if (!startDir.empty()) {
			panel.directoryURL = [NSURL fileURLWithPath:toNS(startDir) isDirectory:YES];
		}
		if (!extensions.empty()) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
			panel.allowedFileTypes = toTypes(extensions);
#pragma clang diagnostic pop
			panel.allowsOtherFileTypes = YES;
		}
		if ([panel runModal] != NSModalResponseOK) return {};
		NSURL* url = panel.URL;
		if (!url || !url.fileSystemRepresentation) return {};
		return std::string(url.fileSystemRepresentation);
	}
}

void showAbout(const std::string& version)
{
	@autoreleasepool {
		NSDictionary* options = @{
			@"ApplicationName": @"openMSX FERPECT",
			@"ApplicationVersion": toNS(version),
			@"Version": @"",
		};
		[NSApp orderFrontStandardAboutPanelWithOptions:options];
		[NSApp activateIgnoringOtherApps:YES];
	}
}

void openURL(const std::string& url)
{
	@autoreleasepool {
		NSURL* nsUrl = [NSURL URLWithString:toNS(url)];
		if (!nsUrl) {
			nsUrl = [NSURL fileURLWithPath:toNS(url)];
		}
		if (nsUrl) [[NSWorkspace sharedWorkspace] openURL:nsUrl];
	}
}

static int trLanguage = 0;

void setLanguage(int language)
{
	trLanguage = language;
}

std::vector<std::pair<std::string, std::string>> translationTable()
{
	std::vector<std::pair<std::string, std::string>> result;
	@autoreleasepool {
		if (trLanguage == 1) return result; // English: the texts are the keys
		NSBundle* bundle = [NSBundle mainBundle];
		NSString* language = @"es";
		if (trLanguage != 2) {
			language = bundle.preferredLocalizations.firstObject;
			if (!language || [language hasPrefix:@"en"]) return result;
		}
		NSString* path = [bundle pathForResource:@"Localizable" ofType:@"strings"
		                             inDirectory:nil forLocalization:language];
		NSDictionary* table = path ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
		for (id key in table) {
			id value = table[key];
			if (![key isKindOfClass:[NSString class]] || ![value isKindOfClass:[NSString class]]) continue;
			const char* k = [(NSString*)key UTF8String];
			const char* v = [(NSString*)value UTF8String];
			if (k && v) result.emplace_back(k, v);
		}
	}
	return result;
}

bool isDarkAppearance()
{
	@autoreleasepool {
		if (@available(macOS 10.14, *)) {
			NSAppearanceName name = [NSApp.effectiveAppearance
				bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
			return [name isEqualToString:NSAppearanceNameDarkAqua];
		}
		return false;
	}
}

void setAppearance(int mode)
{
	@autoreleasepool {
		if (@available(macOS 10.14, *)) {
			NSAppearance* wanted =
				(mode == 1) ? [NSAppearance appearanceNamed:NSAppearanceNameAqua] :
				(mode == 2) ? [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua] :
				nil;
			if (NSApp.appearance != wanted) {
				NSApp.appearance = wanted;
			}
		}
	}
}

std::array<float, 3> accentColor()
{
	@autoreleasepool {
		if (@available(macOS 10.14, *)) {
			NSColor* color = [NSColor.controlAccentColor
				colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
			if (color) {
				return {float(color.redComponent), float(color.greenComponent),
				        float(color.blueComponent)};
			}
		}
		return {0.0f, 0.478f, 1.0f};
	}
}

int runAlert(const std::string& title, const std::string& text,
             const std::vector<std::string>& buttons, int cancelButton,
             AlertStyle style)
{
	@autoreleasepool {
		NSAlert* alert = [[NSAlert alloc] init];
		alert.messageText = toNS(title);
		alert.informativeText = toNS(text);
		alert.alertStyle = (style == AlertStyle::CRITICAL) ? NSAlertStyleCritical
		                 : (style == AlertStyle::WARNING)  ? NSAlertStyleWarning
		                                                   : NSAlertStyleInformational;
		int i = 0;
		for (const auto& b : buttons) {
			NSButton* button = [alert addButtonWithTitle:toNS(b)];
			if (i == cancelButton) button.keyEquivalent = @"\033";
			++i;
		}
		NSModalResponse response = [alert runModal];
		int index = int(response - NSAlertFirstButtonReturn);
		if ((index < 0) || (index >= int(buttons.size()))) {
			return (cancelButton >= 0) ? cancelButton : 0;
		}
		return index;
	}
}

std::optional<std::string> runTextInput(
	const std::string& title, const std::string& text,
	const std::string& initial, const std::string& okButton)
{
	@autoreleasepool {
		NSAlert* alert = [[NSAlert alloc] init];
		alert.messageText = toNS(title);
		alert.informativeText = toNS(text);
		alert.alertStyle = NSAlertStyleInformational;
		[alert addButtonWithTitle:toNS(okButton)];
		NSButton* cancel = [alert addButtonWithTitle:toNS(tr("Cancel"))];
		cancel.keyEquivalent = @"\033";
		NSTextField* field = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 280, 24)];
		field.stringValue = toNS(initial);
		alert.accessoryView = field;
		alert.window.initialFirstResponder = field;
		if ([alert runModal] != NSAlertFirstButtonReturn) return {};
		const char* utf8 = field.stringValue.UTF8String;
		return std::string(utf8 ? utf8 : "");
	}
}

std::string tr(std::string_view english, const char* language)
{
	if (!language) {
		if (trLanguage == 1) return std::string(english);
		if (trLanguage == 2) language = "es";
	}
	@autoreleasepool {
		NSBundle* bundle = [NSBundle mainBundle];
		if (language) {
			NSString* path = [bundle pathForResource:[NSString stringWithUTF8String:language]
			                                  ofType:@"lproj"];
			NSBundle* langBundle = path ? [NSBundle bundleWithPath:path] : nil;
			if (!langBundle) return std::string(english);
			bundle = langBundle;
		}
		NSString* key = [[NSString alloc] initWithBytes:english.data()
		                                         length:english.size()
		                                       encoding:NSUTF8StringEncoding];
		if (!key) return std::string(english);
		NSString* text = [bundle localizedStringForKey:key value:key table:nil];
		const char* utf8 = text ? text.UTF8String : nullptr;
		return utf8 ? std::string(utf8) : std::string(english);
	}
}

} // namespace openmsx::mac
