/**
 * TouchScrollManager - Axis-locked touch scrolling with momentum for mobile devices
 *
 * Features:
 * - Locks scroll to single axis (horizontal OR vertical) to prevent diagonal drift
 * - Momentum scrolling for native-like feel
 * - Configurable speed and physics
 */
window.TouchScrollManager = function (containerSelector, options = {}) {
  // Skip initialization on non-touch devices for better performance
  const isTouchDevice =
    "ontouchstart" in window || navigator.maxTouchPoints > 0;
  if (!isTouchDevice) return;

  const FRAME_DURATION_MS = 16; // ~60fps normalization factor

  const settings = {
    lockThreshold: options.lockThreshold ?? 5,
    speedMultiplier: options.speedMultiplier ?? 1.5,
    friction: options.friction ?? 0.95,
    stopThreshold: options.stopThreshold ?? 0.5,
  };

  // Touch tracking state
  const touchStart = { x: 0, y: 0 };
  const touchPrevious = { x: 0, y: 0 };
  const velocity = { x: 0, y: 0 };

  let previousTimestamp = 0;
  let lockedAxis = null; // 'horizontal' | 'vertical' | null
  let scrollContainer = null;
  let momentumAnimationId = null;

  /**
   * Cancels any ongoing momentum animation
   */
  function cancelMomentumAnimation() {
    if (momentumAnimationId) {
      cancelAnimationFrame(momentumAnimationId);
      momentumAnimationId = null;
    }
  }

  /**
   * Applies momentum scrolling with gradual deceleration
   */
  function animateMomentumScroll() {
    if (!scrollContainer) return;

    const isHorizontal = lockedAxis === "horizontal";
    const currentVelocity = isHorizontal ? velocity.x : velocity.y;

    if (Math.abs(currentVelocity) <= settings.stopThreshold) return;

    if (isHorizontal) {
      scrollContainer.scrollLeft += velocity.x;
      velocity.x *= settings.friction;
    } else {
      scrollContainer.scrollTop += velocity.y;
      velocity.y *= settings.friction;
    }

    momentumAnimationId = requestAnimationFrame(animateMomentumScroll);
  }

  /**
   * Determines scroll axis based on dominant movement direction
   */
  function detectScrollAxis(currentX, currentY) {
    const distanceX = Math.abs(currentX - touchStart.x);
    const distanceY = Math.abs(currentY - touchStart.y);
    const hasExceededThreshold =
      distanceX > settings.lockThreshold || distanceY > settings.lockThreshold;

    if (hasExceededThreshold) {
      return distanceX > distanceY ? "horizontal" : "vertical";
    }
    return null;
  }

  /**
   * Calculates velocity normalized to 60fps
   */
  function calculateVelocity(scrollDelta, timeDelta) {
    return (scrollDelta / (timeDelta || 1)) * FRAME_DURATION_MS;
  }

  /**
   * Resets all touch tracking state
   */
  function resetTouchState(initialX, initialY) {
    touchStart.x = touchPrevious.x = initialX;
    touchStart.y = touchPrevious.y = initialY;
    velocity.x = velocity.y = 0;
    previousTimestamp = Date.now();
    lockedAxis = null;
  }

  /**
   * Clears scroll container reference and resets state
   */
  function clearScrollState() {
    scrollContainer = null;
    lockedAxis = null;
  }

  // Event Handlers
  function handleTouchStart(event) {
    const container = event.target.closest(containerSelector);

    // Clear previous state if touch is outside any target container
    if (!container) {
      clearScrollState();
      return;
    }

    cancelMomentumAnimation();
    scrollContainer = container;

    const touch = event.touches[0];
    resetTouchState(touch.clientX, touch.clientY);
  }

  function handleTouchMove(event) {
    // Only handle if we have an active scroll container from touchstart
    if (!scrollContainer) return;

    // Verify touch is still inside the scroll container
    const touch = event.touches[0];
    const elementAtTouch = document.elementFromPoint(
      touch.clientX,
      touch.clientY
    );
    if (!elementAtTouch || !scrollContainer.contains(elementAtTouch)) {
      clearScrollState();
      return;
    }

    const currentX = touch.clientX;
    const currentY = touch.clientY;
    const currentTimestamp = Date.now();
    const timeDelta = currentTimestamp - previousTimestamp;

    // Lock axis on first significant movement
    if (!lockedAxis) {
      lockedAxis = detectScrollAxis(currentX, currentY);
    }

    // Apply scroll based on locked axis
    if (lockedAxis === "horizontal") {
      const movementX = touchPrevious.x - currentX;
      const scrollAmount = movementX * settings.speedMultiplier;
      scrollContainer.scrollLeft += scrollAmount;
      velocity.x = calculateVelocity(scrollAmount, timeDelta);
    } else if (lockedAxis === "vertical") {
      const movementY = touchPrevious.y - currentY;
      const scrollAmount = movementY * settings.speedMultiplier;
      scrollContainer.scrollTop += scrollAmount;
      velocity.y = calculateVelocity(scrollAmount, timeDelta);
    }

    // Update tracking for next frame
    touchPrevious.x = currentX;
    touchPrevious.y = currentY;
    previousTimestamp = currentTimestamp;
  }

  function handleTouchEnd() {
    if (!scrollContainer) return;
    animateMomentumScroll();
    // Clear state after momentum starts (momentum will use its own reference)
  }

  // Register event listeners
  document.addEventListener("touchstart", handleTouchStart, { passive: true });
  document.addEventListener("touchmove", handleTouchMove, { passive: true });
  document.addEventListener("touchend", handleTouchEnd, { passive: true });
};

// Initialize for table-wrapper by default
window.TouchScrollManager(".table-wrapper");
