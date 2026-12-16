#ifndef MAC_FRONT_END_HH
#define MAC_FRONT_END_HH

// FERPECT: native macOS user interface (menu bar, file panels, ...).
//
// Only MacFrontEnd.mm (compiled on macOS) knows about Cocoa. On the other
// systems these functions do nothing, so the callers need no #ifdef.

#include "NativeMenu.hh"

#include <array>
#include <cstdlib>
#include <fstream>
#include <functional>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

struct SDL_Window;

namespace openmsx::mac {

/** How to run something from the openMSX main loop instead of from the
  * middle of drawing a frame (set by ImGuiManager). The native dialogs are
  * modal: they must not be shown while ImGui is drawing. */
inline std::function<void(std::function<void()>)> deferToMainLoop;

inline void defer(std::function<void()> action)
{
	if (deferToMainLoop) {
		deferToMainLoop(std::move(action));
	} else {
		action();
	}
}

enum class AlertStyle { INFO, WARNING, CRITICAL };

/** The title of an ImGui window without its "##id" part. */
[[nodiscard]] inline std::string plainTitle(std::string_view title)
{
	return std::string(title.substr(0, title.find("##")));
}

#ifdef __APPLE__

inline constexpr bool NATIVE_UI = true;

/** Replace the menu bar by the menus that 'builder' describes. The builder is
  * called again each time a menu is about to be shown (or a key equivalent
  * is searched), so the items always show the current state. */
void installMenuBar(std::function<std::vector<NativeMenuItem>()> builder);

/** Things that make the main (SDL) window behave like other Mac windows. */
void configureMainWindow(SDL_Window* window);

/** Standard open panel (modal). 'extensions' without the dot, empty = any. */
[[nodiscard]] std::optional<std::string> runOpenPanel(
	const std::string& title, const std::vector<std::string>& extensions,
	bool chooseDirectory, const std::string& startDir);

/** Standard save panel (modal). */
[[nodiscard]] std::optional<std::string> runSavePanel(
	const std::string& title, const std::vector<std::string>& extensions,
	const std::string& startDir);

/** Standard alert (modal). The first button is the default one (Return).
  * 'cancelButton' is the index of the button that Escape chooses, or -1.
  * Returns the index of the chosen button. */
int runAlert(const std::string& title, const std::string& text,
             const std::vector<std::string>& buttons, int cancelButton = -1,
             AlertStyle style = AlertStyle::INFO);

/** Alert with one line of text to edit (modal). Empty when cancelled. */
[[nodiscard]] std::optional<std::string> runTextInput(
	const std::string& title, const std::string& text,
	const std::string& initial, const std::string& okButton);

/** Language of the texts that tr() gives when it gets no language:
  * 0 = the one of the system, 1 = English, 2 = Spanish. */
void setLanguage(int language);

/** All the texts of the language that tr() uses now, as (English,
  * translation). Empty when that language is English. */
[[nodiscard]] std::vector<std::pair<std::string, std::string>> translationTable();

/** Does the system use the dark appearance? */
[[nodiscard]] bool isDarkAppearance();

/** Appearance of the windows and menus of the application:
  * 0 = as the system, 1 = light, 2 = dark. (Needs macOS 10.14.) */
void setAppearance(int mode);

/** Accent color of the system (red, green, blue: 0..1). */
[[nodiscard]] std::array<float, 3> accentColor();

/** Standard "About" panel. */
void showAbout(const std::string& version);

/** Open a file or URL with the application macOS has for it. */
void openURL(const std::string& url);

/** The text in the language of the user (es.lproj/Localizable.strings in
  * the application bundle), or the English text itself. With 'language'
  * (e.g. "es") the text in that language, whatever the one of the user. */
[[nodiscard]] std::string tr(std::string_view english, const char* language = nullptr);

#else

// FERPECT_TEST_NATIVE_UI: to try on another system the parts of the native
// interface that are plain ImGui code (look, tabs, titles of the windows).
#ifdef FERPECT_TEST_NATIVE_UI
inline constexpr bool NATIVE_UI = true;
#else
inline constexpr bool NATIVE_UI = false;
#endif

inline void installMenuBar(std::function<std::vector<NativeMenuItem>()> /*builder*/) {}
inline void configureMainWindow(SDL_Window* /*window*/) {}
[[nodiscard]] inline std::optional<std::string> runOpenPanel(
	const std::string& /*title*/, const std::vector<std::string>& /*extensions*/,
	bool /*chooseDirectory*/, const std::string& /*startDir*/) { return {}; }
[[nodiscard]] inline std::optional<std::string> runSavePanel(
	const std::string& /*title*/, const std::vector<std::string>& /*extensions*/,
	const std::string& /*startDir*/) { return {}; }
inline int runAlert(const std::string& /*title*/, const std::string& /*text*/,
                    const std::vector<std::string>& /*buttons*/, int /*cancelButton*/ = -1,
                    AlertStyle /*style*/ = AlertStyle::INFO) { return 0; }
[[nodiscard]] inline std::optional<std::string> runTextInput(
	const std::string& /*title*/, const std::string& /*text*/,
	const std::string& /*initial*/, const std::string& /*okButton*/) { return {}; }
inline void setLanguage(int /*language*/) {}
[[nodiscard]] inline bool isDarkAppearance() { return std::getenv("FERPECT_TEST_DARK") != nullptr; }
inline void setAppearance(int /*mode*/) {}
// test: FERPECT_TEST_STRINGS names a file with "English<TAB>translation" lines ("\n" for a new line)
[[nodiscard]] inline std::vector<std::pair<std::string, std::string>> translationTable()
{
	std::vector<std::pair<std::string, std::string>> result;
	const char* name = std::getenv("FERPECT_TEST_STRINGS");
	if (!name) return result;
	std::ifstream file(name);
	auto unescape = [](std::string s) {
		for (size_t pos = 0; (pos = s.find("\\n", pos)) != std::string::npos; ++pos) s.replace(pos, 2, "\n");
		return s;
	};
	for (std::string line; std::getline(file, line); ) {
		if (auto tab = line.find('\t'); tab != std::string::npos) {
			result.emplace_back(unescape(line.substr(0, tab)), unescape(line.substr(tab + 1)));
		}
	}
	return result;
}
[[nodiscard]] inline std::array<float, 3> accentColor() { return {0.0f, 0.478f, 1.0f}; }
inline void showAbout(const std::string& /*version*/) {}
inline void openURL(const std::string& /*url*/) {}
[[nodiscard]] inline std::string tr(std::string_view english, const char* /*language*/ = nullptr) { return std::string(english); }

#endif

/** Translate a text that has a name between single quotes: the table has it
  * with "%@" in the place of the name ("Overwrite replay with name '%@'?"). */
[[nodiscard]] inline std::string trQuoted(std::string_view text)
{
	auto b = text.find('\'');
	auto e = text.rfind('\'');
	if ((b == std::string_view::npos) || (e <= b)) return tr(text);
	auto key = std::string(text.substr(0, b + 1)) + "%@" + std::string(text.substr(e));
	auto result = tr(key);
	if (result == key) return std::string(text);
	if (auto pos = result.find("%@"); pos != std::string::npos) {
		result.replace(pos, 2, text.substr(b + 1, e - b - 1));
	}
	return result;
}

} // namespace openmsx::mac

#endif
