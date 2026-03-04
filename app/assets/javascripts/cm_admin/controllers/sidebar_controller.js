import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["mobileToggle", "desktopToggle"];
  static values = {
    storageKey: { type: String, default: "cm_sidebar_collapsed" },
  };
  static desktopBreakpoint = 992;

  connect() {
    this.restoreDesktopState();
    this.updateDesktopToggleMeta();
    this.handleDocumentClick = this.handleDocumentClick.bind(this);
    document.addEventListener("click", this.handleDocumentClick);
  }

  disconnect() {
    document.removeEventListener("click", this.handleDocumentClick);
    this.disposeCollapsedPopovers();
  }

  get sidebar() {
    return this.element;
  }

  get adminContainer() {
    return document.querySelector(".cm-admin");
  }

  // Mobile toggle - slide in/out
  toggleMobile() {
    if (!this.hasMobileToggleTarget) return;

    const sidebar = this?.sidebar;
    const toggleButton = this?.mobileToggleTarget;
    const barsIcon = toggleButton?.querySelector(".fa-bars");
    const timesIcon = toggleButton?.querySelector(".fa-times");

    const isOpen = sidebar.classList.contains("open");
    const leftPosition = isOpen ? "-212px" : "0";

    sidebar.style.transition = "left 0.3s cubic-bezier(0.075, 0.82, 0.165, 1)";
    sidebar.style.left = leftPosition;

    setTimeout(() => {
      sidebar.classList.toggle("open");
      if (sidebar.classList.contains("open")) {
        barsIcon?.classList.add("hidden");
        timesIcon?.classList.remove("hidden");
      } else {
        barsIcon?.classList.remove("hidden");
        timesIcon?.classList.add("hidden");
      }
    }, 300);
  }

  // Desktop toggle - collapse to icons only
  toggleDesktop() {
    this.sidebar.classList.toggle("collapsed");
    this.adminContainer?.classList.toggle("sidebar-collapsed");
    this.updateDesktopToggleMeta();
    this.hideCollapsedPopovers();
    localStorage.setItem(
      this.storageKeyValue,
      this.sidebar.classList.contains("collapsed"),
    );
  }

  toggleCollapsedPopover(event) {
    if (!this.isDesktopCollapsed()) return;

    const trigger = event.currentTarget;
    const popover = this.getPopover(trigger);
    if (!popover) return;

    event.preventDefault();

    const isOpen = Boolean(trigger.getAttribute("aria-describedby"));
    this.hideCollapsedPopovers();

    if (!isOpen) {
      popover.show();
    }
  }

  getPopover(trigger) {
    const bootstrap = window.bootstrap;
    if (!bootstrap?.Popover) return null;

    return bootstrap.Popover.getOrCreateInstance(trigger, {
      html: true,
      sanitize: false,
      trigger: "manual",
      placement: "right",
      customClass: "cm-sidebar-popover",
      content: trigger.dataset.sidebarPopoverContent || "",
    });
  }

  hideCollapsedPopovers() {
    const bootstrap = window.bootstrap;
    if (!bootstrap?.Popover) return;

    this.sidebar
      ?.querySelectorAll("[data-sidebar-has-children='true']")
      ?.forEach((trigger) => bootstrap.Popover.getInstance(trigger)?.hide());
  }

  disposeCollapsedPopovers() {
    const bootstrap = window.bootstrap;
    if (!bootstrap?.Popover) return;

    this.sidebar
      ?.querySelectorAll("[data-sidebar-has-children='true']")
      ?.forEach((trigger) => bootstrap.Popover.getInstance(trigger)?.dispose());
  }

  handleDocumentClick(event) {
    if (!this.isDesktopCollapsed()) return;
    if (this.sidebar?.contains(event.target)) return;

    this.hideCollapsedPopovers();
  }

  isDesktopCollapsed() {
    return (
      window.innerWidth >= this.constructor.desktopBreakpoint &&
      this.sidebar.classList.contains("collapsed")
    );
  }

  // Restore collapsed state from localStorage on page load
  restoreDesktopState() {
    if (window.innerWidth < this.constructor.desktopBreakpoint) return;

    const isCollapsed = localStorage.getItem(this.storageKeyValue) === "true";
    if (isCollapsed) {
      this.sidebar.classList.add("collapsed");
      this.adminContainer?.classList?.add("sidebar-collapsed");
    }
  }

  updateDesktopToggleMeta() {
    if (!this.hasDesktopToggleTarget) return;

    const label = this.sidebar.classList.contains("collapsed")
      ? "Open sidebar"
      : "Close sidebar";

    this.desktopToggleTarget.setAttribute("title", label);
    this.desktopToggleTarget.setAttribute("aria-label", label);
  }
}
