#include "OutputSurface.hh"

namespace openmsx {

void OutputSurface::calculateViewPort(gl::ivec2 logSize_, gl::ivec2 physSize_,
                                      gl::ivec2 insetLT_, gl::ivec2 insetRB_)
{
	m_logicalSize = logSize_;
	m_physSize = physSize_;

	gl::vec2 logSize(logSize_); // convert int->float
	gl::vec2 physSize(physSize_);
	gl::vec2 insetLT(insetLT_);
	gl::vec2 insetRB(insetRB_);

	// FERPECT: the picture is centered in the part that the insets leave
	gl::vec2 usable = physSize - insetLT - insetRB;
	if ((usable.x < 1.0f) || (usable.y < 1.0f)) {
		usable = physSize;
		insetLT = insetRB = gl::vec2();
	}

	float scale = min_component(usable / logSize);
	m_viewScale = gl::vec2(scale); // for now always same X and Y scale

	gl::vec2 viewSize = logSize * scale;
	m_viewSize = round(viewSize);

	gl::vec2 offsetTop = insetLT + (usable - viewSize) * 0.5f;
	m_viewOffsetTop = round(offsetTop);
	// OpenGL counts from the bottom
	m_viewOffset = gl::ivec2(m_viewOffsetTop.x,
	                         m_physSize.y - m_viewOffsetTop.y - m_viewSize.y);
}

} // namespace openmsx
