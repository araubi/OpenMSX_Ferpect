#ifndef OUTPUTSURFACE_HH
#define OUTPUTSURFACE_HH

#include "gl_vec.hh"

#include <cassert>
#include <cstdint>
#include <string>

namespace openmsx {

/** A frame buffer where pixels can be written to.
  * It could be an in-memory buffer or a video buffer visible to the user
  * (see *OffScreenSurface and *VisibleSurface classes).
  *
  * The OutputSurface class itself knows about its dimensions and pixel format.
  * But the actual pixel storage is left for the subclasses.
  */
class OutputSurface
{
public:
	using Pixel = uint32_t;

	OutputSurface(const OutputSurface&) = delete;
	OutputSurface(OutputSurface&&) = delete;
	OutputSurface& operator=(const OutputSurface&) = delete;
	OutputSurface& operator=(OutputSurface&&) = delete;
	virtual ~OutputSurface() = default;

	[[nodiscard]] int getLogicalWidth()  const { return m_logicalSize.x; }
	[[nodiscard]] int getLogicalHeight() const { return m_logicalSize.y; }
	[[nodiscard]] gl::ivec2 getLogicalSize()  const { return m_logicalSize; }
	[[nodiscard]] gl::ivec2 getPhysicalSize() const { return m_physSize; }

	[[nodiscard]] gl::ivec2 getViewOffset() const { return m_viewOffset; }
	[[nodiscard]] gl::ivec2 getViewSize()   const { return m_viewSize; }
	[[nodiscard]] gl::vec2  getViewScale()  const { return m_viewScale; }
	/** FERPECT: getViewOffset() counts from the bottom-left corner (as
	  * OpenGL does); this one from the top-left corner (as the mouse). */
	[[nodiscard]] gl::ivec2 getViewOffsetTop() const { return m_viewOffsetTop; }

	/** Save the content of this OutputSurface to a PNG file.
	  * @throws MSXException If creating the PNG file fails.
	  */
	virtual void saveScreenshot(const std::string& filename) = 0;

protected:
	OutputSurface() = default;

	// These two _must_ be called from (each) subclass constructor.
	// FERPECT: 'insetLT' and 'insetRB' are the parts of the physical size
	// (left/top and right/bottom) that are not available for the picture.
	void calculateViewPort(gl::ivec2 logSize, gl::ivec2 physSize,
	                       gl::ivec2 insetLT = {}, gl::ivec2 insetRB = {});

private:
	gl::ivec2 m_logicalSize;
	gl::ivec2 m_physSize;
	gl::ivec2 m_viewOffset;
	gl::ivec2 m_viewOffsetTop;
	gl::ivec2 m_viewSize;
	gl::vec2 m_viewScale{1.0f};
};

} // namespace openmsx

#endif
