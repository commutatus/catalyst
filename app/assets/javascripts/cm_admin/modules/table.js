/**
 * TouchAxisLocker - Axis-locked scrolling for mobile touch devices
 *
 * Prevents diagonal scrolling by locking to one axis (horizontal or vertical)
 * once the scroll direction is determined.
 */
window.TouchAxisLocker = function (selector, options = {}) {
  // Skip on non-touch devices
  if (!("ontouchstart" in window) && navigator.maxTouchPoints <= 0) return;

  const config = {
    threshold: options.threshold ?? 8,
    multiplier: options.multiplier ?? 1.8,
    friction: options.friction ?? 0.94,
  };

  let el = null;
  let startX, startY, lastX, lastY, lastTime;
  let axis = null;
  let velocity = 0;
  let rafId = null;

  function momentum() {
    if (!el || Math.abs(velocity) < 0.5) {
      rafId = null;
      return;
    }

    if (axis === "x") {
      el.scrollLeft += velocity;
    } else {
      el.scrollTop += velocity;
    }

    velocity *= config.friction;
    rafId = requestAnimationFrame(momentum);
  }

  function onTouchStart(e) {
    const target = e.target.closest(selector);
    if (!target) {
      el = null;
      return;
    }

    if (rafId) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }

    el = target;
    axis = null;
    velocity = 0;

    const t = e.touches[0];
    startX = lastX = t.clientX;
    startY = lastY = t.clientY;
    lastTime = Date.now();
  }

  function onTouchMove(e) {
    if (!el) return;

    const t = e.touches[0];
    const now = Date.now();
    const dt = now - lastTime || 1;

    // Determine axis on first significant movement
    if (!axis) {
      const dx = Math.abs(t.clientX - startX);
      const dy = Math.abs(t.clientY - startY);

      if (dx > config.threshold || dy > config.threshold) {
        axis = dx > dy ? "x" : "y";
      } else {
        return;
      }
    }

    // Calculate movement and apply scroll
    const moveX = lastX - t.clientX;
    const moveY = lastY - t.clientY;

    if (axis === "x") {
      const delta = moveX * config.multiplier;
      el.scrollLeft += delta;
      velocity = (delta / dt) * 16;
    } else {
      const delta = moveY * config.multiplier;
      el.scrollTop += delta;
      velocity = (delta / dt) * 16;
    }

    lastX = t.clientX;
    lastY = t.clientY;
    lastTime = now;
  }

  function onTouchEnd() {
    if (!el) return;
    momentum();
  }

  document.addEventListener("touchstart", onTouchStart, { passive: true });
  document.addEventListener("touchmove", onTouchMove, { passive: true });
  document.addEventListener("touchend", onTouchEnd, { passive: true });
};

// Add selector to initialize for all scrollable table containers
window.TouchAxisLocker(".table-wrapper, .table-scroll");
